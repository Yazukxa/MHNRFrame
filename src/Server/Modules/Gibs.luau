local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GibConfig = Framework.Common.GibConfig

local Gibs = {}

local FOLDER_NAME = "LooseGibs"
local ALIGNMENT_PART_NAME = "Middle"
local HEAD_SKIN_NAME = "skin"
local WOUND_ATTACHMENT_NAME = "SUDDENWOUND"
local BLEED_ATTACHMENT_NAME = "MIDDLE"
-- The part of a gib that shows the character's own colour.
local SKIN_NAMES = { Limb = true, skin = true, Skin = true }

local pack: Instance? = nil
local looseGibs: { PVInstance } = {}
local looseGibsFolder: Folder? = nil

local function findBloodAppearance(torsos: Instance, torsoName: string): (Instance?, Instance?)
	local torso = torsos:FindFirstChild(torsoName)
	local blood = if torso then torso:FindFirstChild("Blood") else nil
	return blood, if blood then blood:FindFirstChildWhichIsA("SurfaceAppearance") else nil
end

local function findBloodDecal(torsos: Instance, torsoName: string): Decal?
	local torso = torsos:FindFirstChild(torsoName)
	local limb = if torso then torso:FindFirstChild("Limb") else nil
	return if limb then limb:FindFirstChild("Blood") :: Decal? else nil
end

-- A SurfaceAppearance's texture cannot be changed in game, so the whole thing is swapped.
local function replaceBrokenBlood(gibPack: Instance)
	local torsos = gibPack:FindFirstChild("Torso")
	if not torsos then
		return
	end
	local _, workingAppearance = findBloodAppearance(torsos, GibConfig.BloodSourceTorso)
	if not workingAppearance then
		return
	end
	local workingDecal = findBloodDecal(torsos, GibConfig.BloodSourceTorso)
	for _, torsoName in GibConfig.BrokenBloodTorsos do
		local blood, brokenAppearance = findBloodAppearance(torsos, torsoName)
		if blood and brokenAppearance then
			brokenAppearance:Destroy()
			workingAppearance:Clone().Parent = blood
		end
		local brokenDecal = findBloodDecal(torsos, torsoName)
		if workingDecal and brokenDecal then
			brokenDecal.Texture = workingDecal.Texture
		end
	end
end

-- Moves the pack out of Workspace so it is not standing in the map. It usually comes from outside
-- the project, so none of its scripts get to run.
function Gibs.Load()
	local foundPack = Framework.ServerAssets:FindFirstChild(GibConfig.PackName)
		or Workspace:FindFirstChild(GibConfig.PackName)
	if not foundPack then
		warn(`No gib pack named "{GibConfig.PackName}" in Server/Assets or Workspace, so limbs come off without gibs`)
		return
	end
	for _, descendant in foundPack:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	replaceBrokenBlood(foundPack)
	foundPack.Parent = Framework.ServerAssets
	pack = foundPack
end

local function getTemplates(folderNames: { string }, namePrefix: string?): { PVInstance }
	local folder = pack
	for _, folderName in folderNames do
		folder = if folder then folder:FindFirstChild(folderName) else nil
	end
	local templates: { PVInstance } = {}
	if not folder then
		return templates
	end
	for _, child in folder:GetChildren() do
		local isMatch = not namePrefix or string.sub(child.Name, 1, #namePrefix) == namePrefix
		if isMatch and (child:IsA("BasePart") or child:IsA("Model")) then
			table.insert(templates, child)
		end
	end
	return templates
end

local function getParts(gib: PVInstance): { BasePart }
	local parts: { BasePart } = {}
	if gib:IsA("BasePart") then
		table.insert(parts, gib)
	end
	for _, descendant in gib:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function setEmittersEnabled(gib: Instance, attachmentName: string, isEnabled: boolean)
	for _, descendant in gib:GetDescendants() do
		if descendant:IsA("ParticleEmitter") and descendant.Parent and descendant.Parent.Name == attachmentName then
			descendant.Enabled = isEnabled
		end
	end
end

local function bleed(gib: Instance)
	setEmittersEnabled(gib, WOUND_ATTACHMENT_NAME, true)
	setEmittersEnabled(gib, BLEED_ATTACHMENT_NAME, true)
	task.delay(GibConfig.WoundDuration, setEmittersEnabled, gib, WOUND_ATTACHMENT_NAME, false)
	task.delay(GibConfig.BleedDuration, setEmittersEnabled, gib, BLEED_ATTACHMENT_NAME, false)
end

local function weld(part0: BasePart, part1: BasePart)
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = part0
	weldConstraint.Part1 = part1
	weldConstraint.Parent = part1
end

-- Fits a gib over a body part, in that part's colour, and fixes it to another one or the same one.
local function fit(template: PVInstance, bodyPart: BasePart, attachTo: BasePart, scale: number, alignmentName: string)
	local gib = template:Clone()
	local alignmentPart = gib:FindFirstChild(alignmentName)
	if not gib:IsA("Model") or not alignmentPart or not alignmentPart:IsA("BasePart") then
		gib:Destroy()
		return
	end
	gib:ScaleTo(scale)
	gib:PivotTo(bodyPart.CFrame * alignmentPart.CFrame:ToObjectSpace(gib:GetPivot()))
	for _, part in getParts(gib) do
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		if SKIN_NAMES[part.Name] then
			part.Color = bodyPart.Color
		end
	end
	weld(attachTo, alignmentPart)
	gib.Parent = attachTo
	bleed(gib)
end

local function hide(bodyPart: BasePart)
	bodyPart.Transparency = 1
	for _, child in bodyPart:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
end

local function getRandom(templates: { PVInstance }): PVInstance?
	return if #templates > 0 then templates[math.random(#templates)] else nil
end

-- Puts something loose in the world. It goes away after a while, or sooner when there are too many.
function Gibs.Add(gib: PVInstance)
	if not looseGibsFolder then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = Workspace
		looseGibsFolder = folder
	end
	gib.Parent = looseGibsFolder

	table.insert(looseGibs, gib)
	if #looseGibs > GibConfig.MaxGibs then
		local oldestGib = table.remove(looseGibs, 1) :: PVInstance
		oldestGib:Destroy()
	end
	Debris:AddItem(gib, GibConfig.Lifetime)
end

-- Leaves a stump on the torso where a limb was. The pack is R6, so only R6 limbs get one.
function Gibs.AddStump(limbName: string, limbPart: BasePart, torso: BasePart)
	local template = getRandom(getTemplates({ "Limbs" }, limbName .. "Burst"))
	if template then
		fit(template, limbPart, torso, limbPart.Size.Y / 2, ALIGNMENT_PART_NAME)
	end
end

-- Swaps a head for a torn up one. Hair and hats stay on it.
function Gibs.RuinHead(head: BasePart)
	local template = getRandom(getTemplates({ "Head" }))
	if template and head.Transparency < 1 then
		fit(template, head, head, head.Size.Y, HEAD_SKIN_NAME)
		hide(head)
	end
end

-- Swaps an R6 torso for one that is torn open, or that has lost its lower half.
function Gibs.BurstTorso(torso: BasePart, isHalved: boolean)
	local templates: { PVInstance } = {}
	for _, template in getTemplates({ "Torso" }) do
		if (template.Name == GibConfig.HalvedTorsoName) == isHalved then
			table.insert(templates, template)
		end
	end
	local template = getRandom(templates)
	if template then
		fit(template, torso, torso, torso.Size.Y / 2, ALIGNMENT_PART_NAME)
		hide(torso)
	end
end

local function launchChunk(template: PVInstance, position: Vector3, velocity: Vector3)
	local chunk = template:Clone()
	chunk:PivotTo(CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6))
	local parts = getParts(chunk)
	for index, part in parts do
		part.Anchored = false
		part.CanCollide = index == 1
		if index > 1 then
			weld(parts[1], part)
		end
	end
	Gibs.Add(chunk)
	if parts[1] then
		parts[1].AssemblyLinearVelocity = velocity
	end
end

function Gibs.Scatter(position: Vector3, direction: Vector3, isHead: boolean, count: number?)
	local templates = getTemplates({ "GFX" })
	if isHead then
		templates = getTemplates({ "GFX", "Head" })
	end
	for _ = 1, count or GibConfig.ChunksPerLimb do
		local template = getRandom(templates)
		if not template then
			return
		end
		local spread = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)
		launchChunk(template, position + spread, (direction + spread) * GibConfig.LaunchSpeed)
	end
end

return Gibs
