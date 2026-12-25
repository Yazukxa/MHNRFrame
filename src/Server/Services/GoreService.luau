local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GoreConfig = Framework.Common.GoreConfig
local Tags = Framework.Common.Tags

-- Parts from the joint outwards, for R15 and R6.
local LIMBS: { [string]: { string } } = {
	Head = { "Head" },
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "Left Arm" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "Left Leg" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot", "Right Leg" },
}

local DEATH_BLOOD_AMOUNT = 0.4
local BURST_ATTRIBUTE = "IsTorsoBurst"
local CRUSHED_ATTRIBUTE = "IsHeadCrushed"

local GoreService = {
	Client = {
		-- Clients draw the blood: the part it comes from, how much from 0 to 1, how long it keeps bleeding,
		-- and which way it is knocked, if any.
		Bled = Framework.RemoteSignal(),
	},
}

local function getLevel()
	return GoreConfig.Levels[GoreConfig.Level]
end

local function getLimbParts(character: Model, limbName: string): { BasePart }
	local parts = {}
	for _, partName in LIMBS[limbName] do
		local part = character:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	return parts
end

local function getConnectedParts(joint: Instance): (Instance?, Instance?)
	if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
		return joint.Part0, joint.Part1
	end
	if joint:IsA("Constraint") then
		return if joint.Attachment0 then joint.Attachment0.Parent else nil,
			if joint.Attachment1 then joint.Attachment1.Parent else nil
	end
	return nil, nil
end

-- Cuts everything holding the limb to the rest of the character. Returns the part it was attached to.
local function cutJoints(character: Model, limbParts: { BasePart }): BasePart?
	local stump: BasePart? = nil
	for _, descendant in character:GetDescendants() do
		local part0, part1 = getConnectedParts(descendant)
		if not part0 or not part1 or part0.Parent ~= character or part1.Parent ~= character then
			continue
		end
		local isFirstInLimb = table.find(limbParts, part0) ~= nil
		local isSecondInLimb = table.find(limbParts, part1) ~= nil
		if isFirstInLimb ~= isSecondInLimb then
			stump = (if isFirstInLimb then part1 else part0) :: BasePart
			descendant:Destroy()
		end
	end
	return stump
end

-- Moves the limb out of the character, along with anything worn on it, so it no longer moves with the body.
local function separateLimb(character: Model, limbParts: { BasePart }, limbName: string)
	local limb = Instance.new("Model")
	limb.Name = limbName
	for _, child in character:GetChildren() do
		local handle = if child:IsA("Accessory") then child:FindFirstChild("Handle") else nil
		local weld = if handle then handle:FindFirstChildWhichIsA("Weld") else nil
		local wornOn = if weld then weld.Part1 else nil
		if wornOn and table.find(limbParts, wornOn) then
			child.Parent = limb
		end
	end
	for _, part in limbParts do
		part.Parent = limb
	end
	Framework.Modules.Gibs.Add(limb)
end

local function onDied(character: Model)
	if character:HasTag(Tags.Corpse) then
		return
	end
	character:RemoveTag(Tags.Victim)
	character:AddTag(Tags.Corpse)
	Framework.Modules.Ragdoll.Enable(character)
	if not character:GetAttribute("HeldMode") then
		Framework.Modules.Ragdoll.SetOwner(character, nil)
	end
	GoreService:Bleed(character, DEATH_BLOOD_AMOUNT)
	Framework.Modules.Ragdoll.Twitch(character, Framework.Common.RagdollConfig.TwitchDuration)
end

local function watchCharacter(character: Instance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not character:IsA("Model") or character:GetAttribute("IsGoreWatched") then
		return
	end
	character:SetAttribute("IsGoreWatched", true)
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Died:Connect(function()
		onDied(character)
	end)
end

function GoreService:Bleed(character: Model, amount: number, direction: Vector3?, partName: string?)
	local part = (if partName then character:FindFirstChild(partName) else nil)
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")
	if part and getLevel().BloodAmount > 0 then
		self.Client.Bled:FireAll(part, amount, 0, direction)
	end
end

-- Throws loose chunks from a body part. Part names are Head and Torso.
function GoreService:Fling(character: Model, count: number, direction: Vector3, partName: string?)
	local part = character:FindFirstChild(partName or "Torso") or character:FindFirstChild("HumanoidRootPart")
	if part and part:IsA("BasePart") and getLevel().HasDismemberment then
		Framework.Modules.Gibs.Scatter(part.Position, direction, partName == "Head", count)
	end
end

-- Limb names are Head, LeftArm, RightArm, LeftLeg and RightLeg. The living keep their head.
-- Also returns the part of the limb nearest the body.
function GoreService:Dismember(character: Model, limbName: string, hasNoStump: boolean?): (boolean, BasePart?)
	if not LIMBS[limbName] then
		error(`"{limbName}" is not a limb`, 2)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not getLevel().HasDismemberment or (limbName == "Head" and humanoid and humanoid.Health > 0) then
		return false
	end
	local limbParts = getLimbParts(character, limbName)
	if #limbParts == 0 then
		return false
	end

	local stump = cutJoints(character, limbParts)
	if not stump then
		return false
	end
	separateLimb(character, limbParts, limbName)
	-- With no stump, it is part of something bigger that has its own sound.
	if not hasNoStump then
		Framework.Services.SoundEffectService:PlayWound(limbParts[1], if limbName == "Head" then "Head" else "Limb")
	end
	if limbName == "Head" then
		Framework.Modules.Gibs.RuinHead(limbParts[1])
	elseif #limbParts == 1 and not hasNoStump then
		Framework.Modules.Gibs.AddStump(limbName, limbParts[1], stump)
	end

	local direction = limbParts[1].Position - stump.Position
	local launchDirection = (if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis) + Vector3.yAxis
	for _, part in limbParts do
		part.CanCollide = true
		part.CollisionGroup = "Default"
		if part:IsDescendantOf(Workspace) and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(nil)
		end
		part.AssemblyLinearVelocity = launchDirection * GoreConfig.LimbLaunchSpeed
	end
	Framework.Modules.Gibs.Scatter(limbParts[1].Position, launchDirection, limbName == "Head")
	local outDirection = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
	self.Client.Bled:FireAll(limbParts[1], 0.5, GoreConfig.StumpBleedDuration / 2, -outDirection)
	self.Client.Bled:FireAll(stump, 1, GoreConfig.StumpBleedDuration, outDirection)
	return true, limbParts[1]
end

local function isDead(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health <= 0
end

local function ruinTorso(character: Model, isHalved: boolean): boolean
	local torso = character:FindFirstChild("Torso")
	if
		not getLevel().HasDismemberment
		or not isDead(character)
		or not torso
		or character:GetAttribute(BURST_ATTRIBUTE)
	then
		return false
	end
	character:SetAttribute(BURST_ATTRIBUTE, true)
	Framework.Modules.Gibs.BurstTorso(torso :: BasePart, isHalved)
	Framework.Modules.Gibs.Scatter((torso :: BasePart).Position, Vector3.yAxis, false)
	Framework.Services.SoundEffectService:PlayWound(torso :: BasePart, if isHalved then "Halve" else "Torso")
	return true
end

-- Tears the torso open. Only for the dead, and only R6 bodies, which is what the gib pack fits.
function GoreService:BurstTorso(character: Model): boolean
	return ruinTorso(character, false)
end

-- Takes the lower half away, legs and all. Dead R6 bodies only, as above.
function GoreService:Halve(character: Model): boolean
	if not ruinTorso(character, true) then
		return false
	end
	self:Dismember(character, "LeftLeg", true)
	self:Dismember(character, "RightLeg", true)
	return true
end

-- Ruins the head but leaves it on. Only for the dead.
function GoreService:CrushHead(character: Model): boolean
	local head = character:FindFirstChild("Head")
	if
		not getLevel().HasDismemberment
		or not isDead(character)
		or not head
		or character:GetAttribute(CRUSHED_ATTRIBUTE)
	then
		return false
	end
	character:SetAttribute(CRUSHED_ATTRIBUTE, true)
	Framework.Modules.Gibs.RuinHead(head :: BasePart)
	Framework.Modules.Gibs.Scatter((head :: BasePart).Position, Vector3.yAxis, true)
	Framework.Services.SoundEffectService:PlayWound(head :: BasePart, "CrushHead")
	self.Client.Bled:FireAll(head, 1, GoreConfig.StumpBleedDuration)
	return true
end

-- The limb with protectedPart in it is left on, and so is the head of anyone alive. Returns how many came off,
-- and a part of the last one.
function GoreService:DismemberRandom(character: Model, count: number, protectedPart: BasePart?): (number, BasePart?)
	local limbNames = {}
	for limbName, partNames in LIMBS do
		if limbName == "Head" and not isDead(character) then
			continue
		end
		if not protectedPart or not table.find(partNames, protectedPart.Name) then
			table.insert(limbNames, limbName)
		end
	end
	Random.new():Shuffle(limbNames)

	local severedCount = 0
	local lastPiece: BasePart? = nil
	for _, limbName in limbNames do
		if severedCount >= count then
			break
		end
		local isSevered, piece = self:Dismember(character, limbName)
		if isSevered then
			severedCount += 1
			lastPiece = piece
		end
	end
	return severedCount, lastPiece
end

function GoreService:Init()
	if not getLevel() then
		error(`GoreConfig.Level "{GoreConfig.Level}" is not one of GoreConfig.Levels`, 0)
	end
end

function GoreService:Start()
	Framework.Modules.Gibs.Load()
	for _, tagName in { Tags.Victim, Tags.Monster } do
		CollectionService:GetInstanceAddedSignal(tagName):Connect(watchCharacter)
		for _, character in CollectionService:GetTagged(tagName) do
			watchCharacter(character)
		end
	end
end

return GoreService
