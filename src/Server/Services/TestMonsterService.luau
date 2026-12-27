local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local FightConfig = Framework.Common.FightConfig
local HidingConfig = Framework.Common.HidingConfig
local MonsterConfig = Framework.Common.MonsterConfig

local NAME = "TestMonster"
local SKIN_COLOR = Color3.fromRGB(58, 44, 42)
local R6_LEG_HEIGHT = 2
local MIN_MOVING_SPEED = 1
local ARRIVE_DISTANCE = 3

-- A monster with nobody playing it, so one person can try fighting back alone. It never kills.
local TestMonsterService = {}

local current: Types.Trove? = nil

local function createModel(groundCFrame: CFrame): Model
	local description = Instance.new("HumanoidDescription")
	for _, propertyName in
		{ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }
	do
		(description :: any)[propertyName] = SKIN_COLOR
	end
	local model = (Players :: any):CreateHumanoidModelFromDescriptionAsync(
			description,
			Enum.HumanoidRigType.R6
		) :: Model
	model:ScaleTo(MonsterConfig.Scale)
	model.Name = NAME
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local rootPart = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.Parent = Workspace
	model:PivotTo(
		groundCFrame * CFrame.new(0, humanoid.HipHeight + rootPart.Size.Y / 2 + R6_LEG_HEIGHT * MonsterConfig.Scale, 0)
	)
	return model
end

-- The game plays a player's animations on their own machine, and nobody does it for this one.
local function animate(body: Types.MonsterBody, trove: Types.Trove)
	local AnimationHandler = Framework.Shared.AnimationHandler
	local PublishedAnimation = Framework.Shared.PublishedAnimation
	local model = body.Character
	local currentAnimation: Animation? = nil
	trove:Connect(RunService.Heartbeat, function()
		local speed = (body.RootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local animation = PublishedAnimation.Get(if speed > MIN_MOVING_SPEED then "MonsterWalk" else "MonsterIdle")
		if animation == currentAnimation then
			return
		end
		if currentAnimation then
			AnimationHandler.Stop(model, currentAnimation, 0.2)
		end
		currentAnimation = animation
		if animation then
			AnimationHandler.Play(model, animation, { Looped = true, Priority = Enum.AnimationPriority.Movement })
		end
	end)
	trove:Connect(body.Performed, function(moveName: string)
		Framework.Services.FightService:Animate(model, moveName)
	end)
end

local function findPrey(body: Types.MonsterBody, restTimes: { [Model]: number }): Model?
	local closestPrey, closestDistance = nil, FightConfig.TestMonster.SightDistance
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if
			not character
			or not Framework.Services.FightService:IsFree(character)
			or os.clock() < (restTimes[character] or 0)
		then
			continue
		end
		local distance = (character:GetPivot().Position - body.RootPart.Position).Magnitude
		if distance < closestDistance then
			closestPrey, closestDistance = character, distance
		end
	end
	return closestPrey
end

local function isBlind(monster: Model): boolean
	return monster:GetAttribute("IsFaceCovered") == true
		or ((monster:GetAttribute("BlindedUntil") or 0) :: number) > Workspace:GetServerTimeNow()
end

type Search = { Spot: Model?, StartedAt: number, InspectedAt: number?, InspectTime: number, RestUntil: number }

-- It saw them go in somewhere around here, but not where. It walks up, listens, and only sometimes looks inside.
local function lookForHiders(body: Types.MonsterBody, search: Search): boolean
	local settings = HidingConfig.TestMonster
	local HidingService = Framework.Services.HidingService
	local now = os.clock()
	local position = body.RootPart.Position
	if now < search.RestUntil then
		return false
	end
	local spot = HidingService:FindOccupied(position, settings.NoticeDistance)
	if not spot then
		search.Spot = nil
		return false
	end
	if spot ~= search.Spot then
		search.Spot = spot
		search.StartedAt = now
		search.InspectedAt = nil
	end
	local front = HidingService:GetFront(spot, settings.StopDistance)
	local distance = ((front - position) * Vector3.new(1, 0, 1)).Magnitude
	if not search.InspectedAt then
		if distance > ARRIVE_DISTANCE then
			body.Humanoid:MoveTo(front)
			-- Something is in the way, and it does not know a way round.
			if now - search.StartedAt > settings.GiveUpTime then
				search.RestUntil = now + settings.GiveUpTime
			end
			return true
		end
		search.InspectedAt = now
		search.InspectTime = Random.new():NextNumber(settings.InspectTime.Min, settings.InspectTime.Max)
	end
	body.Humanoid:MoveTo(position)
	if now - (search.InspectedAt or now) < search.InspectTime then
		return true
	end
	search.Spot = nil
	if math.random() < settings.SearchChance then
		HidingService:Search(spot, body)
	else
		search.RestUntil = now + settings.GiveUpTime
	end
	return true
end

local function think(body: Types.MonsterBody, hunts: boolean)
	local settings = FightConfig.TestMonster
	local monster, humanoid = body.Character, body.Humanoid
	local restTimes: { [Model]: number } = {}
	local lastHeld: Model? = nil
	local heldAt = 0
	local search: Search = { StartedAt = 0, InspectTime = 0, RestUntil = 0 }
	while humanoid.Health > 0 and monster:IsDescendantOf(Workspace) do
		task.wait(1 / settings.ShakesPerSecond)
		Framework.Services.ClimbService:Shake(body)

		local held = if body.Held then body.Held.Character else nil
		if held ~= lastHeld then
			-- Whether it let go or they got away, they get a moment before it comes for them again.
			if lastHeld then
				restTimes[lastHeld] = os.clock() + settings.RestDuration
			end
			lastHeld = held
			heldAt = os.clock()
		end
		if held then
			if os.clock() - heldAt > settings.HoldDuration then
				body:Release()
			end
			continue
		end
		local prey = if hunts and not body.IsStunned and not isBlind(monster) then findPrey(body, restTimes) else nil
		if not prey then
			local canLook = hunts and not body.IsStunned and not isBlind(monster)
			if not canLook or not lookForHiders(body, search) then
				humanoid:MoveTo(body.RootPart.Position)
			end
			continue
		end
		humanoid:MoveTo(prey:GetPivot().Position)
		if Framework.Services.BarricadeService:IsInTheWay(body, prey:GetPivot().Position) then
			body:Attack()
			continue
		end
		if (prey:GetPivot().Position - body.RootPart.Position).Magnitude < MonsterConfig.Reach * 0.7 then
			body:Grab("Carry")
		end
	end
end

-- There is one at a time. It stands still unless it hunts.
function TestMonsterService:Spawn(groundCFrame: CFrame, hunts: boolean): Model
	self:Clear()
	local trove = Framework.Trove.new()
	current = trove
	local model = trove:Add(createModel(groundCFrame))
	local body = Framework.Services.MonsterService:AddBody(model)
	trove:Add(function()
		Framework.Services.MonsterService:RemoveBody(model)
	end)
	body.RootPart:SetNetworkOwner(nil)
	animate(body, trove)
	trove:Add(task.spawn(think, body, hunts))
	return model
end

function TestMonsterService:Clear(): boolean
	local trove = current
	if not trove then
		return false
	end
	current = nil
	trove:Clean()
	return true
end

return TestMonsterService
