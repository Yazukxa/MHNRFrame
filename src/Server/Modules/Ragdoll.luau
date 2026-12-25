local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local RagdollConfig = Framework.Common.RagdollConfig

local Ragdoll = {}

local RAGDOLL_ATTRIBUTE = "IsRagdolled"
local WAKE_ATTRIBUTE = "RagdollWakeId"
local RAGDOLL_TAG_ATTRIBUTE = "RagdollPart"
local ROOT_PART_NAME = "HumanoidRootPart"

local function isRootJoint(joint: Motor6D): boolean
	return joint.Part0 ~= nil and joint.Part0.Name == ROOT_PART_NAME
end

local function createAttachment(part: BasePart, offset: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "RagdollAttachment"
	attachment.CFrame = offset
	attachment:SetAttribute(RAGDOLL_TAG_ATTRIBUTE, true)
	attachment.Parent = part
	return attachment
end

local function loosenJoint(joint: Motor6D)
	local part0, part1 = joint.Part0, joint.Part1
	if not part0 or not part1 then
		return
	end

	local socket = Instance.new("BallSocketConstraint")
	socket.Name = "RagdollSocket"
	socket.Attachment0 = createAttachment(part0, joint.C0)
	socket.Attachment1 = createAttachment(part1, joint.C1)
	socket.LimitsEnabled = true
	local isNeck = part1.Name == "Head"
	socket.UpperAngle = if isNeck then RagdollConfig.NeckAngle else RagdollConfig.LimbAngle
	socket.TwistLimitsEnabled = isNeck
	socket.TwistLowerAngle = -RagdollConfig.NeckAngle
	socket.TwistUpperAngle = RagdollConfig.NeckAngle
	socket:SetAttribute(RAGDOLL_TAG_ATTRIBUTE, true)
	socket.Parent = part1
	joint.Enabled = false
end

function Ragdoll.IsActive(character: Model): boolean
	return character:GetAttribute(RAGDOLL_ATTRIBUTE) == true
end

-- Whoever owns the parts simulates them. nil is the server.
function Ragdoll.SetOwner(character: Model, owner: Player?)
	-- Asking about ownership of a part outside Workspace is an error.
	if not character:IsDescendantOf(Workspace) then
		return
	end
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:CanSetNetworkOwnership() then
			descendant:SetNetworkOwner(owner)
		end
	end
end

function Ragdoll.Enable(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or Ragdoll.IsActive(character) then
		return
	end
	character:SetAttribute(RAGDOLL_ATTRIBUTE, true)
	humanoid.RequiresNeck = false
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true

	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") and not isRootJoint(descendant) then
			loosenJoint(descendant)
		elseif descendant:IsA("AnimationConstraint") then
			descendant.Enabled = false
		elseif descendant:IsA("BasePart") and descendant.Parent == character then
			descendant.CanCollide = descendant.Name ~= ROOT_PART_NAME
		end
	end
end

function Ragdoll.Disable(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not Ragdoll.IsActive(character) then
		return
	end
	character:SetAttribute(RAGDOLL_ATTRIBUTE, nil)

	for _, descendant in character:GetDescendants() do
		if descendant:GetAttribute(RAGDOLL_TAG_ATTRIBUTE) then
			descendant:Destroy()
		elseif descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			descendant.Enabled = true
		end
	end
	humanoid.AutoRotate = true
	humanoid.PlatformStand = false
end

-- Goes limp, then gets back up. The newest call decides when, and nobody gets up while they are held,
-- pinned, downed or dead.
function Ragdoll.EnableFor(character: Model, duration: number)
	local wakeId = ((character:GetAttribute(WAKE_ATTRIBUTE) or 0) :: number) + 1
	character:SetAttribute(WAKE_ATTRIBUTE, wakeId)
	Ragdoll.Enable(character)
	task.delay(duration, function()
		if
			character:GetAttribute(WAKE_ATTRIBUTE) ~= wakeId
			or character:GetAttribute("HeldMode")
			or character:GetAttribute("IsBleedingOut")
			or character:GetAttribute("IsPinned")
		then
			return
		end
		Ragdoll.Disable(character)
		if not Ragdoll.IsActive(character) then
			Ragdoll.SetOwner(character, Players:GetPlayerFromCharacter(character))
		end
	end)
end

-- Sends a character flying, limp and tumbling for the duration.
function Ragdoll.Launch(character: Model, velocity: Vector3, duration: number)
	Ragdoll.EnableFor(character, duration)
	Ragdoll.SetOwner(character, nil)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.AssemblyLinearVelocity = velocity
			descendant.AssemblyAngularVelocity = Random.new():NextUnitVector() * RagdollConfig.TumbleSpeed
		end
	end
end

-- Nerves firing in a body that is already limp, weaker and further apart until they stop.
function Ragdoll.Twitch(character: Model, duration: number)
	local startTime = os.clock()
	task.spawn(function()
		while true do
			local progress = (os.clock() - startTime) / duration
			if progress >= 1 or not character:IsDescendantOf(Workspace) then
				return
			end
			-- Whoever is holding them simulates them instead.
			if not character:GetAttribute("HeldMode") then
				local limbs: { BasePart } = {}
				for _, child in character:GetChildren() do
					if child:IsA("BasePart") and child.Name ~= ROOT_PART_NAME then
						table.insert(limbs, child)
					end
				end
				if #limbs > 0 then
					local limb = limbs[math.random(#limbs)]
					limb.AssemblyAngularVelocity += Random.new():NextUnitVector() * RagdollConfig.TwitchSpeed * (1 - progress)
				end
			end
			task.wait(0.08 + math.random() * 0.5 * (0.3 + progress))
		end
	end)
end

return Ragdoll
