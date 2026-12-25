local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local PinConfig = Framework.Common.PinConfig
local Tags = Framework.Common.Tags

local PINNED_ATTRIBUTE = "IsPinned"
local ENDS_AT_ATTRIBUTE = "PinEndsAt"
local SHOT_GROUP = "MonsterHeld" -- goes through everything
local BLOOD_AMOUNT = 0.6
-- How much of the spike sticks out of the chest, in studs.
local VISIBLE_SPIKE = 1
-- Surfaces flatter than this are a floor or a ceiling.
local FLAT_NORMAL = 0.7

-- Nails characters to walls, floors and ceilings until another player pulls them off.
local PinService = {}

local pins: { [Model]: Types.Trove } = {}

local function getTorso(character: Model): BasePart?
	return (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: any
end

-- Back to the surface. On a floor or a ceiling the head points the way they were going.
local function getPinnedCFrame(torso: BasePart, position: Vector3, normal: Vector3, direction: Vector3): CFrame
	local up = if math.abs(normal.Y) > FLAT_NORMAL then direction * Vector3.new(1, 0, 1) else Vector3.yAxis
	if up.Magnitude < 0.01 then
		up = Vector3.zAxis
	end
	local center = position + normal * torso.Size.Z / 2
	return CFrame.lookAt(center, center + normal, up)
end

local function addSpike(torso: BasePart, normal: Vector3, trove: Types.Trove)
	local spike = trove:Add(Framework.Modules.HandSpike.Create())
	local top = torso.Position + normal * (torso.Size.Z / 2 + VISIBLE_SPIKE)
	-- It points down its own -Y.
	spike.CFrame = CFrame.lookAt(top - normal * spike.Size.Y / 2, top, torso.CFrame.UpVector)
		* CFrame.Angles(math.rad(-90), 0, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = spike
	weld.Parent = spike
	spike.Parent = torso
end

local function onRescueTriggered(character: Model, player: Player)
	local helper = player.Character
	if
		helper
		and helper ~= character
		and helper:HasTag(Tags.Victim)
		and not helper:GetAttribute("HeldMode")
		and not Framework.Modules.Ragdoll.IsActive(helper)
	then
		Framework.Services.SoundEffectService:PlayHit(character, "PullFree")
		PinService:Free(character)
	end
end

local function addRescuePrompt(character: Model, torso: BasePart, trove: Types.Trove)
	local prompt = trove:Add(Instance.new("ProximityPrompt"))
	prompt.ActionText = "Pull them free"
	prompt.HoldDuration = PinConfig.RescueHoldDuration
	prompt.MaxActivationDistance = PinConfig.RescueDistance
	prompt.RequiresLineOfSight = false
	trove:Connect(prompt.Triggered, function(player: Player)
		onRescueTriggered(character, player)
	end)
	prompt.Parent = torso
	prompt:AddTag(Tags.RescuePrompt)
end

function PinService:IsPinned(character: Model): boolean
	return pins[character] ~= nil
end

-- position and normal are the point on the surface, and direction is the way they were going.
function PinService:Pin(
	character: Model,
	surface: BasePart,
	position: Vector3,
	normal: Vector3,
	direction: Vector3
): boolean
	local torso = getTorso(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not torso or not humanoid or pins[character] then
		return false
	end
	local trove = Framework.Trove.new()
	pins[character] = trove

	Framework.Modules.Ragdoll.Enable(character)
	Framework.Modules.Ragdoll.SetOwner(character, nil)
	local pinnedCFrame = getPinnedCFrame(torso, position, normal, direction)
	character:PivotTo(pinnedCFrame * torso.CFrame:ToObjectSpace(character:GetPivot()))
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.AssemblyLinearVelocity = Vector3.zero
		end
	end
	local weld = trove:Add(Instance.new("WeldConstraint"))
	weld.Part0 = surface
	weld.Part1 = torso
	weld.Parent = torso
	addSpike(torso, normal, trove)

	character:SetAttribute(PINNED_ATTRIBUTE, true)
	trove:Add(function()
		character:SetAttribute(PINNED_ATTRIBUTE, nil)
		character:SetAttribute(ENDS_AT_ATTRIBUTE, nil)
	end)
	Framework.Services.GoreService:Bleed(character, 1, normal)
	Framework.Services.SoundEffectService:PlayHit(character, "Pin")

	local function free()
		self:Free(character)
	end
	trove:Connect(surface.Destroying, free)
	trove:Connect(character.AncestryChanged, function()
		if not character:IsDescendantOf(Workspace) then
			free()
		end
	end)
	if humanoid.Health <= 0 then
		return true
	end

	-- The dead stay up there, but nobody can save them.
	local rescueTrove = trove:Extend()
	trove:Connect(humanoid.Died, function()
		rescueTrove:Clean()
	end)
	addRescuePrompt(character, torso, rescueTrove)
	-- Deferred, because freeing them cancels this.
	rescueTrove:Add(task.delay(PinConfig.Duration, task.defer, free))
	character:SetAttribute(ENDS_AT_ATTRIBUTE, Workspace:GetServerTimeNow() + PinConfig.Duration)
	Framework.Services.BleedOutService:Wound(character, PinConfig.BleedRate, PinConfig.Duration)
	return true
end

-- They fly straight until something that does not move is in the way, and it pins them there. origin is where
-- to look from first, in case they start out inside a wall.
function PinService:Shoot(character: Model, origin: Vector3, direction: Vector3)
	local torso = getTorso(character)
	if not torso then
		return
	end
	local trove = Framework.Trove.new()
	Framework.Modules.Ragdoll.Launch(
		character,
		direction * PinConfig.ShotSpeed,
		PinConfig.MaxShotTime + PinConfig.StunDuration
	)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			local previousGroup = descendant.CollisionGroup
			descendant.CollisionGroup = SHOT_GROUP
			trove:Add(function()
				descendant.CollisionGroup = previousGroup
			end)
		end
	end
	local attachment = trove:Add(Instance.new("Attachment"))
	attachment.Parent = torso
	local flight = trove:Add(Instance.new("LinearVelocity"))
	flight.Attachment0 = attachment
	flight.MaxForce = math.huge
	flight.VectorVelocity = direction * PinConfig.ShotSpeed
	flight.Parent = torso

	local ignoredInstances: { Instance } = { character }
	for _, tagName in { Tags.Victim, Tags.Corpse, Tags.Monster } do
		for _, otherCharacter in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, otherCharacter)
		end
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.RespectCanCollide = true

	local previousPosition = origin
	local endsAt = os.clock() + PinConfig.MaxShotTime
	trove:Connect(RunService.Heartbeat, function(deltaTime: number)
		if os.clock() > endsAt or not character:IsDescendantOf(Workspace) or character:GetAttribute("HeldMode") then
			trove:Clean()
			return
		end
		raycastParams.FilterDescendantsInstances = ignoredInstances
		local reach = torso.Position - previousPosition + direction * PinConfig.ShotSpeed * deltaTime
		local hit = Workspace:Raycast(previousPosition, reach, raycastParams)
		previousPosition = torso.Position
		if not hit then
			return
		end
		local surface = hit.Instance :: BasePart
		if surface.Anchored then
			trove:Clean()
			self:Pin(character, surface, hit.Position, hit.Normal, direction)
		else
			table.insert(ignoredInstances, surface)
		end
	end)
end

function PinService:Free(character: Model): boolean
	local trove = pins[character]
	if not trove then
		return false
	end
	pins[character] = nil
	trove:Clean()
	if character:IsDescendantOf(Workspace) then
		Framework.Services.GoreService:Bleed(character, BLOOD_AMOUNT)
		Framework.Services.BleedOutService:Wound(character, 0, 0)
		Framework.Modules.Ragdoll.EnableFor(character, PinConfig.StunDuration)
	end
	return true
end

return PinService
