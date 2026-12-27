local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local SensesConfig = Framework.Common.SensesConfig
local Tags = Framework.Common.Tags

local FIND_INTERVAL = 0.5
local KEPT_CLASSES = { "BasePart", "DataModelMesh", "Decal", "Accoutrement", "Model" }

type Ghost = { Model: Model, Pairs: { [BasePart]: BasePart } } -- each part of the ghost, and the one it copies

-- A second, see-through copy of everyone close by, drifting beside them. Roblox cannot double the whole picture.
local DoubleVision = {}

local ghosts: { [Model]: Ghost } = {}
local nextFindTime = 0

local function isKept(instance: Instance): boolean
	for _, className in KEPT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function collectParts(character: Model): { BasePart }
	local parts: { BasePart } = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function createGhost(character: Model): Ghost
	local model = Instance.new("Model")
	model.Name = "DoubleVision"
	local pairsByGhost: { [BasePart]: BasePart } = {}
	for _, part in collectParts(character) do
		local ghost = part:Clone()
		-- Without this the game would take a copy for whatever its tags say it is.
		for _, tagName in ghost:GetTags() do
			ghost:RemoveTag(tagName)
		end
		for _, descendant in ghost:GetDescendants() do
			if not isKept(descendant) then
				descendant:Destroy()
			end
		end
		ghost.Anchored = true
		ghost.CanCollide = false
		ghost.CanTouch = false
		ghost.CanQuery = false
		ghost.CastShadow = false
		ghost.Parent = model
		pairsByGhost[ghost] = part
	end
	model.Parent = Workspace
	return { Model = model, Pairs = pairsByGhost }
end

local function find(position: Vector3): { [Model]: boolean }
	local nearby: { { Character: Model, Distance: number } } = {}
	for _, tagName in { Tags.Victim, Tags.Monster } do
		for _, character in CollectionService:GetTagged(tagName) do
			if
				not character:IsA("Model")
				or character == Players.LocalPlayer.Character
				or not character:IsDescendantOf(Workspace)
				or character:GetAttribute("IsHiding")
			then
				continue
			end
			local distance = (character:GetPivot().Position - position).Magnitude
			if distance < SensesConfig.Brain.DoubleDistance then
				table.insert(nearby, { Character = character, Distance = distance })
			end
		end
	end
	table.sort(nearby, function(first, second)
		return first.Distance < second.Distance
	end)
	local found: { [Model]: boolean } = {}
	for index = 1, math.min(#nearby, SensesConfig.Brain.DoubleCount) do
		found[nearby[index].Character] = true
	end
	return found
end

local function remove(character: Model)
	local ghost = ghosts[character]
	if ghost then
		ghosts[character] = nil
		ghost.Model:Destroy()
	end
end

-- From 0, which shows nothing, to 1. Call it every frame.
function DoubleVision.Show(level: number)
	local camera = Workspace.CurrentCamera
	if level < 0.03 or not camera then
		for character in table.clone(ghosts) do
			remove(character)
		end
		return
	end
	local now = os.clock()
	if now >= nextFindTime then
		nextFindTime = now + FIND_INTERVAL
		local found = find(camera.CFrame.Position)
		for character in table.clone(ghosts) do
			if not found[character] then
				remove(character)
			end
		end
		for character in found do
			if not ghosts[character] then
				ghosts[character] = createGhost(character)
			end
		end
	end

	local settings = SensesConfig.Brain
	local drift = math.sin(now * settings.DoubleSpeed)
	local offset = camera.CFrame.RightVector * drift * settings.DoubleOffset * level
		+ camera.CFrame.UpVector * math.sin(now * settings.DoubleSpeed * 0.6) * settings.DoubleOffset * 0.2 * level
	for _, ghost in ghosts do
		for copy, original in ghost.Pairs do
			-- A limb can come off, or the whole body go, between two looks around.
			local isThere = original:IsDescendantOf(Workspace)
			copy.LocalTransparencyModifier = if isThere then 1 - settings.DoubleStrength * level else 1
			if isThere then
				copy.CFrame = original.CFrame + offset
			end
		end
	end
end

return DoubleVision
