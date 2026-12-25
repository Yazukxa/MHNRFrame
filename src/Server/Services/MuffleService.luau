local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local MuffleConfig = Framework.Common.MuffleConfig
local Tags = Framework.Common.Tags

local MUFFLED_ATTRIBUTE = "IsMuffled"
local MUFFLING_ATTRIBUTE = "IsMuffling"
local RAGDOLL_ATTRIBUTE = "IsRagdolled"
local HELD_ATTRIBUTE = "HeldMode"
local CLIMBING_ATTRIBUTE = "IsClimbing"
local SPEED_ATTRIBUTE = "SpeedMultiplier"
-- The parts of a standing character that bump into things, for R15 and R6.
local SOLID_PARTS = { "HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "Torso" }
local TURN_RESPONSIVENESS = 50

type Muffle = {
	Holder: Model,
	Victim: Model,
	Trove: Types.Trove,
	StruggleCount: number,
	LastStruggleAt: number,
}

local MuffleService = {
	Client = {
		HoldRequested = Framework.RemoteSignal(), -- true when the key goes down, false when it comes up
		Struggled = Framework.RemoteSignal(),
		AnimationChanged = Framework.RemoteSignal(), -- character, animation name, whether it is playing
	},
}

local muffles: { [Player]: Muffle } = {}
local readyTimes: { [Player]: number } = {}

local function getRootPart(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and character:IsDescendantOf(Workspace)
end

local function isFree(character: Model): boolean
	return not character:GetAttribute(RAGDOLL_ATTRIBUTE)
		and not character:GetAttribute(HELD_ATTRIBUTE)
		and not character:GetAttribute(MUFFLED_ATTRIBUTE)
		and not character:GetAttribute(MUFFLING_ATTRIBUTE)
		and not character:GetAttribute(CLIMBING_ATTRIBUTE)
end

local function getDistance(holder: Model, victim: Model): number
	local holderRoot, victimRoot = getRootPart(holder), getRootPart(victim)
	return if holderRoot and victimRoot then (holderRoot.Position - victimRoot.Position).Magnitude else math.huge
end

local function hasClearPath(holder: Model, victim: Model): boolean
	local origin = (getRootPart(holder) :: BasePart).Position
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { holder, victim }
	raycastParams.RespectCanCollide = true
	return Workspace:Raycast(origin, (getRootPart(victim) :: BasePart).Position - origin, raycastParams) == nil
end

local function findVictim(holder: Model): Model?
	local closestVictim, closestDistance = nil, MuffleConfig.Reach
	for _, candidate in CollectionService:GetTagged(Tags.Victim) do
		if
			candidate == holder
			or not isAlive(candidate)
			or candidate:GetAttribute(HELD_ATTRIBUTE)
			or candidate:GetAttribute(MUFFLED_ATTRIBUTE)
			or candidate:GetAttribute(MUFFLING_ATTRIBUTE)
			or candidate:GetAttribute(CLIMBING_ATTRIBUTE)
			or candidate:GetAttribute("IsHiding")
		then
			continue
		end
		local distance = getDistance(holder, candidate)
		if distance <= closestDistance and hasClearPath(holder, candidate) then
			closestVictim, closestDistance = candidate, distance
		end
	end
	return closestVictim
end

-- Puts the old value back afterwards, unless something else has changed it since.
local function setForNow(humanoid: any, propertyName: string, value: any, trove: Types.Trove)
	local previousValue = humanoid[propertyName]
	humanoid[propertyName] = value
	local appliedValue = humanoid[propertyName]
	trove:Add(function()
		if humanoid[propertyName] == appliedValue then
			humanoid[propertyName] = previousValue
		end
	end)
end

local function setAttributeForNow(character: Model, attributeName: string, value: any, trove: Types.Trove)
	character:SetAttribute(attributeName, value)
	trove:Add(function()
		character:SetAttribute(attributeName, nil)
	end)
end

local function stopColliding(holder: Model, victim: Model, trove: Types.Trove)
	for _, holderPartName in SOLID_PARTS do
		for _, victimPartName in SOLID_PARTS do
			local holderPart, victimPart = holder:FindFirstChild(holderPartName), victim:FindFirstChild(victimPartName)
			if holderPart and victimPart then
				local constraint = trove:Add(Instance.new("NoCollisionConstraint"))
				constraint.Part0 = holderPart :: BasePart
				constraint.Part1 = victimPart :: BasePart
				constraint.Parent = holderPart
			end
		end
	end
end

-- Keeps the holder standing right behind the victim. The victim leads.
local function standBehind(holder: Model, victim: Model, trove: Types.Trove)
	local holderRoot, victimRoot = getRootPart(holder) :: BasePart, getRootPart(victim) :: BasePart
	local holderAttachment = trove:Add(Instance.new("Attachment"))
	holderAttachment.Parent = holderRoot
	local victimAttachment = trove:Add(Instance.new("Attachment"))
	victimAttachment.CFrame = CFrame.new(0, 0, MuffleConfig.HoldDistance)
	victimAttachment.Parent = victimRoot

	-- Not up and down: gravity and the floor do that, whatever the two characters' heights are.
	local position = trove:Add(Instance.new("AlignPosition"))
	position.Attachment0 = holderAttachment
	position.Attachment1 = victimAttachment
	position.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	position.ForceRelativeTo = Enum.ActuatorRelativeTo.World
	position.MaxAxesForce = Vector3.new(math.huge, 0, math.huge)
	position.Responsiveness = TURN_RESPONSIVENESS
	position.Parent = holderRoot

	local orientation = trove:Add(Instance.new("AlignOrientation"))
	orientation.Attachment0 = holderAttachment
	orientation.Attachment1 = victimAttachment
	orientation.MaxTorque = math.huge
	orientation.Responsiveness = TURN_RESPONSIVENESS
	orientation.Parent = holderRoot

	stopColliding(holder, victim, trove)

	local holderHumanoid = holder:FindFirstChildOfClass("Humanoid") :: Humanoid
	local victimHumanoid = victim:FindFirstChildOfClass("Humanoid") :: Humanoid
	setAttributeForNow(holder, SPEED_ATTRIBUTE, 0, trove)
	setAttributeForNow(victim, SPEED_ATTRIBUTE, MuffleConfig.VictimSpeedMultiplier, trove)
	for _, humanoid in { holderHumanoid, victimHumanoid } do
		setForNow(humanoid, "JumpHeight", 0, trove)
		setForNow(humanoid, "JumpPower", 0, trove)
	end
	holderHumanoid.AutoRotate = false
	trove:Add(function()
		-- A ragdoll turns this back on itself when it stands up.
		if not holder:GetAttribute(RAGDOLL_ATTRIBUTE) then
			holderHumanoid.AutoRotate = true
		end
	end)
end

local function playAnimation(character: Model, animationName: string, trove: Types.Trove)
	local AnimationChanged = MuffleService.Client.AnimationChanged
	AnimationChanged:FireAll(character, animationName, true)
	trove:Add(function()
		AnimationChanged:FireAll(character, animationName, false)
	end)
end

-- The monster covers the mouth of whoever it already has hold of. Everyone else takes the closest
-- person in reach.
function MuffleService:Muffle(player: Player): boolean
	local holder = player.Character
	if not holder or muffles[player] or not isAlive(holder) or not isFree(holder) then
		return false
	end
	if Workspace:GetServerTimeNow() < (readyTimes[player] or 0) then
		return false
	end

	local MonsterService = Framework.Services.MonsterService
	local victim: Model? = nil
	if MonsterService:IsMonster(player) then
		local body = MonsterService:GetBody(player)
		victim = if body and body.Held then body.Held.Character else nil
	else
		victim = findVictim(holder)
	end
	if not victim or not isAlive(victim) then
		return false
	end

	local trove = Framework.Trove.new()
	muffles[player] = { Holder = holder, Victim = victim, Trove = trove, StruggleCount = 0, LastStruggleAt = 0 }
	setAttributeForNow(holder, MUFFLING_ATTRIBUTE, true, trove)
	setAttributeForNow(victim, MUFFLED_ATTRIBUTE, true, trove)
	-- Someone lying on the floor or in the monster's hand is not standing to be held from behind.
	if not victim:GetAttribute(RAGDOLL_ATTRIBUTE) then
		standBehind(holder, victim, trove)
		playAnimation(holder, "MuffleHold", trove)
		playAnimation(victim, "Muffled", trove)
	end

	local function stop()
		self:Stop(player)
	end
	for _, character in { holder, victim } do
		trove:Connect(character:GetAttributeChangedSignal(RAGDOLL_ATTRIBUTE), stop)
		trove:Connect(character:GetAttributeChangedSignal(HELD_ATTRIBUTE), stop)
	end
	trove:Connect(RunService.Heartbeat, function()
		if not isAlive(holder) or not isAlive(victim) or getDistance(holder, victim) > MuffleConfig.BreakDistance then
			stop()
		end
	end)
	return true
end

function MuffleService:Stop(player: Player): boolean
	local muffle = muffles[player]
	if not muffle then
		return false
	end
	muffles[player] = nil
	muffle.Trove:Clean()
	return true
end

local function onHoldRequested(player: Player, isHolding: any)
	if isHolding == true then
		MuffleService:Muffle(player)
	else
		MuffleService:Stop(player)
	end
end

local function onStruggled(victimPlayer: Player)
	local character = victimPlayer.Character
	for holderPlayer, muffle in muffles do
		if muffle.Victim ~= character then
			continue
		end
		local now = Workspace:GetServerTimeNow()
		if now - muffle.LastStruggleAt < MuffleConfig.StruggleInterval then
			return
		end
		muffle.LastStruggleAt = now
		muffle.StruggleCount += 1
		if muffle.StruggleCount >= MuffleConfig.StrugglesToEscape then
			readyTimes[holderPlayer] = now + MuffleConfig.EscapeCooldown
			MuffleService:Stop(holderPlayer)
		end
		return
	end
end

function MuffleService:Start()
	self.Client.HoldRequested:Connect(onHoldRequested)
	self.Client.Struggled:Connect(onStruggled)
	Framework.OnPlayerRemoving(function(player: Player)
		self:Stop(player)
		readyTimes[player] = nil
	end)
end

return MuffleService
