local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local FightConfig = Framework.Common.FightConfig
local SurvivorConfig = Framework.Common.SurvivorConfig

local CLIMBING_ATTRIBUTE = "IsClimbing"
local GRIP_ATTRIBUTE = "ClimbGrip"
local POSE_ATTRIBUTE = "ClimbPose"
local RIDER_COUNT_ATTRIBUTE = "RiderCount"
local FACE_COVERED_ATTRIBUTE = "IsFaceCovered"
local SLOW_NAME = "Riders"
local CARRIED_GROUP = "MonsterHeld"
local UPDATE_INTERVAL = 0.1
local SHAKE_ANIMATION_GAP = 0.6

type Slot = { Name: string, Pose: string, Offset: CFrame }

-- Where riders hang on, in studs from the middle of a monster's torso at SLOT_SCALE, filled in this order.
-- The Cling animations are made to fit these.
local SLOT_SCALE = 1.35
local SLOTS: { Slot } = {
	{ Name = "Eyes", Pose = "ClingEyes", Offset = CFrame.new(0, 2, 1.1) },
	{ Name = "Back", Pose = "Cling", Offset = CFrame.new(0, 0, 1.1) },
	{ Name = "LeftSide", Pose = "Cling", Offset = CFrame.new(-1.775, -1.75, 0) * CFrame.Angles(0, math.rad(-90), 0) },
	{ Name = "RightSide", Pose = "Cling", Offset = CFrame.new(1.775, -1.75, 0) * CFrame.Angles(0, math.rad(90), 0) },
}

type Rider = {
	Character: Model,
	Body: Types.MonsterBody,
	Slot: Slot,
	Grip: number,
	Trove: Types.Trove,
}

-- Survivors hanging on to the monster.
local ClimbService = {
	Client = {
		HopRequested = Framework.RemoteSignal(), -- hops on, or off again
	},
}

local riders: { [Model]: Rider } = {}
local readyTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local toppleTimes: { [Model]: number } = {}
local lastShakeTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function getRiders(monster: Model): { Rider }
	local found = {}
	for _, rider in riders do
		if rider.Body.Character == monster then
			table.insert(found, rider)
		end
	end
	return found
end

local function isActive(body: Types.MonsterBody): boolean
	return Framework.Services.MonsterService:GetBodyOf(body.Character) == body
end

local function refreshMonster(body: Types.MonsterBody)
	local monster = body.Character
	local monsterRiders = getRiders(monster)
	local isFaceCovered = false
	for _, rider in monsterRiders do
		isFaceCovered = isFaceCovered or rider.Slot.Name == "Eyes"
	end
	monster:SetAttribute(RIDER_COUNT_ATTRIBUTE, if #monsterRiders > 0 then #monsterRiders else nil)
	monster:SetAttribute(FACE_COVERED_ATTRIBUTE, isFaceCovered or nil)
	if isActive(body) then
		body:SetSlow(SLOW_NAME, if #monsterRiders > 0 then FightConfig.Climb.SlowMultiplier ^ #monsterRiders else nil)
	end
end

local function findSlot(monster: Model): Slot?
	local isTaken: { [string]: boolean } = {}
	for _, rider in getRiders(monster) do
		isTaken[rider.Slot.Name] = true
	end
	for _, slot in SLOTS do
		if not isTaken[slot.Name] then
			return slot
		end
	end
	return nil
end

local function playPose(character: Model, poseName: string, trove: Types.Trove)
	character:SetAttribute(POSE_ATTRIBUTE, poseName)
	trove:Add(function()
		character:SetAttribute(POSE_ATTRIBUTE, nil)
	end)
	-- A player's own machine plays theirs from the attribute.
	local animation = Framework.Shared.PublishedAnimation.Get(poseName)
	if not animation or Players:GetPlayerFromCharacter(character) then
		return
	end
	local AnimationHandler = Framework.Shared.AnimationHandler
	AnimationHandler.Play(character, animation, { Looped = true, Priority = Enum.AnimationPriority.Action })
	trove:Add(function()
		AnimationHandler.Stop(character, animation, 0.1)
	end)
end

local function attach(rider: Rider, torso: BasePart, rootPart: BasePart)
	local character, body, trove = rider.Character, rider.Body, rider.Trove
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	Framework.Modules.CarriedPhysics.Apply(character, CARRIED_GROUP, trove)

	local slotOffset = rider.Slot.Offset
	local offset = CFrame.new(slotOffset.Position * body.Character:GetScale() / SLOT_SCALE) * slotOffset.Rotation
	character:PivotTo(torso.CFrame * offset * rootPart.CFrame:ToObjectSpace(character:GetPivot()))
	local weld = trove:Add(Instance.new("Weld"))
	weld.Name = "RiderWeld"
	weld.Part0 = torso
	weld.Part1 = rootPart
	weld.C0 = offset
	weld.Parent = rootPart
	Framework.Modules.Ragdoll.SetOwner(character, body.Owner)
end

local function shakeLoose(rider: Rider, amount: number)
	rider.Grip = math.clamp(rider.Grip - amount, 0, 1)
	rider.Character:SetAttribute(GRIP_ATTRIBUTE, rider.Grip)
	if rider.Grip <= 0 then
		ClimbService:ThrowOff(rider.Character)
	end
end

function ClimbService:CountRiders(monster: Model): number
	return #getRiders(monster)
end

function ClimbService:GetMount(character: Model): Types.MonsterBody?
	local rider = riders[character]
	return if rider then rider.Body else nil
end

-- Whoever is about to fall off, so the monster can take them in its hand.
function ClimbService:GetLoosestRider(monster: Model): Model?
	local loosest: Rider? = nil
	for _, rider in getRiders(monster) do
		if rider.Grip <= FightConfig.Climb.LooseGrip and (not loosest or rider.Grip < loosest.Grip) then
			loosest = rider
		end
	end
	return if loosest then loosest.Character else nil
end

-- Takes the closest monster in reach unless one is given.
function ClimbService:HopOn(character: Model, wantedBody: Types.MonsterBody?): boolean
	local FightService = Framework.Services.FightService
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if
		riders[character]
		or not rootPart
		or not FightService:IsFree(character)
		or Workspace:GetServerTimeNow() < (readyTimes[character] or 0)
	then
		return false
	end
	local body = wantedBody
		or FightService:FindMonster(rootPart.Position, FightConfig.Climb.Reach, function(torso: BasePart)
			return FightService:HasClearPath(rootPart.Position, torso.Position)
		end)
	local torso = if body then (body.Character:FindFirstChild("Torso") or body.RootPart) else nil
	local slot = if body then findSlot(body.Character) else nil
	if not body or not torso or not slot or body.Humanoid.Health <= 0 then
		return false
	end
	if not Framework.Services.SurvivorService:Spend(character, SurvivorConfig.Stamina.HopCost) then
		return false
	end

	local trove = Framework.Trove.new()
	local rider: Rider = { Character = character, Body = body, Slot = slot, Grip = 1, Trove = trove }
	riders[character] = rider
	character:SetAttribute(CLIMBING_ATTRIBUTE, true)
	character:SetAttribute(GRIP_ATTRIBUTE, 1)
	trove:Add(function()
		character:SetAttribute(CLIMBING_ATTRIBUTE, nil)
		character:SetAttribute(GRIP_ATTRIBUTE, nil)
	end)
	attach(rider, torso, rootPart)
	playPose(character, slot.Pose, trove)

	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	trove:Connect(humanoid.Died, function()
		self:LetGo(character)
	end)
	trove:Connect(body.Humanoid.Died, function()
		self:LetGo(character)
	end)
	-- The ragdoll has taken over their body by then.
	trove:Connect(character:GetAttributeChangedSignal("IsRagdolled"), function()
		self:LetGo(character)
	end)
	trove:Connect(body.Shook, function()
		shakeLoose(rider, FightConfig.Climb.ViolentLoss)
	end)

	refreshMonster(body)
	Framework.Services.SoundEffectService:Play("ClimbOn", character)
	return true
end

function ClimbService:LetGo(character: Model): boolean
	local rider = riders[character]
	if not rider then
		return false
	end
	riders[character] = nil
	rider.Trove:Clean()
	refreshMonster(rider.Body)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and not Framework.Modules.Ragdoll.IsActive(character) then
		humanoid.PlatformStand = false
		humanoid.AutoRotate = true
	end
	Framework.Modules.Ragdoll.SetOwner(character, Players:GetPlayerFromCharacter(character))
	return true
end

-- Sends them flying off the side they were on.
function ClimbService:ThrowOff(character: Model): boolean
	local rider = riders[character]
	if not rider then
		return false
	end
	local offset = character:GetPivot().Position - rider.Body.RootPart.Position
	local flatOffset = offset * Vector3.new(1, 0, 1)
	local direction = if flatOffset.Magnitude > 0.1 then flatOffset.Unit else -rider.Body.RootPart.CFrame.LookVector
	self:LetGo(character)
	readyTimes[character] = Workspace:GetServerTimeNow() + FightConfig.Climb.Cooldown
	Framework.Modules.Ragdoll.Launch(
		character,
		(direction + Vector3.yAxis * 0.6) * FightConfig.Climb.ThrowOffSpeed,
		FightConfig.Climb.ThrowOffDuration
	)
	return true
end

-- One press of the monster's.
function ClimbService:Shake(body: Types.MonsterBody)
	local monster = body.Character
	local monsterRiders = getRiders(monster)
	if #monsterRiders == 0 or not body:CanAct() then
		return
	end
	local now = Workspace:GetServerTimeNow()
	if now - (lastShakeTimes[monster] or 0) > SHAKE_ANIMATION_GAP then
		lastShakeTimes[monster] = now
		body.Performed:Fire("ShakeOff")
	end
	for _, rider in monsterRiders do
		shakeLoose(rider, FightConfig.Climb.ShakeLoss / math.sqrt(#monsterRiders))
	end
end

-- One press of the rider's.
function ClimbService:HoldOn(character: Model)
	local rider = riders[character]
	if rider then
		shakeLoose(rider, -FightConfig.Climb.HoldOnGain)
	end
end

local function updateTopple(body: Types.MonsterBody)
	local climb = FightConfig.Climb
	local monster = body.Character
	if #getRiders(monster) < climb.RidersToTopple or body.IsStunned then
		toppleTimes[monster] = nil
		return
	end
	toppleTimes[monster] = (toppleTimes[monster] or 0) + UPDATE_INTERVAL
	if toppleTimes[monster] >= climb.ToppleTime then
		toppleTimes[monster] = nil
		Framework.Services.FightService:Stun(body, climb.ToppleDuration, "Toppled")
	end
end

local function update()
	local bodies: { [Types.MonsterBody]: boolean } = {}
	for character, rider in table.clone(riders) do
		if not isActive(rider.Body) or not character:IsDescendantOf(Workspace) then
			ClimbService:LetGo(character)
			continue
		end
		bodies[rider.Body] = true
		shakeLoose(rider, UPDATE_INTERVAL / FightConfig.Climb.GripDuration)
	end
	for body in bodies do
		updateTopple(body)
	end
	for monster in toppleTimes do
		if #getRiders(monster) == 0 then
			toppleTimes[monster] = nil
		end
	end
end

local function onHopRequested(player: Player)
	local character = player.Character
	if not character then
		return
	end
	if riders[character] then
		ClimbService:LetGo(character)
	else
		ClimbService:HopOn(character)
	end
end

function ClimbService:Start()
	self.Client.HopRequested:Connect(onHopRequested)
	local elapsedTime = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsedTime += deltaTime
		if elapsedTime >= UPDATE_INTERVAL then
			elapsedTime = 0
			update()
		end
	end)
end

return ClimbService
