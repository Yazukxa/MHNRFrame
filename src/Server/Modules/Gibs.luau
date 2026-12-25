local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GibConfig = Framework.Common.GibConfig

local Gibs = {}

local FOLDER_NAME = "Gibs"

local templates: { PVInstance }? = nil
local activeGibs: { PVInstance } = {}
local gibsFolder: Folder? = nil

local function collectTemplates(container: Instance, found: { PVInstance })
	for _, child in container:GetChildren() do
		if child:IsA("Folder") then
			collectTemplates(child, found)
		elseif child:IsA("BasePart") or (child:IsA("Model") and child:FindFirstChildWhichIsA("BasePart", true)) then
			table.insert(found, child)
		end
	end
end

-- The pack usually comes from outside the project, so none of its scripts get to run in a gib.
local function removeScripts(pack: Instance)
	for _, descendant in pack:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
end

local function getTemplates(): { PVInstance }
	if templates then
		return templates
	end
	local found: { PVInstance } = {}
	templates = found

	local pack = Framework.ServerAssets:FindFirstChild(GibConfig.PackName)
		or Workspace:FindFirstChild(GibConfig.PackName)
	if not pack then
		warn(`No gib pack named "{GibConfig.PackName}" in Server/Assets or Workspace, so limbs come off without gibs`)
		return found
	end
	removeScripts(pack)
	pack.Parent = Framework.ServerAssets
	collectTemplates(pack, found)
	if #found == 0 then
		warn(`The gib pack "{GibConfig.PackName}" has no parts or models in it`)
	end
	return found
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

local function weldTogether(parts: { BasePart })
	for index = 2, #parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parts[1]
		weld.Part1 = parts[index]
		weld.Parent = parts[index]
	end
end

-- Puts a gib in the world. It goes away after a while, or sooner when there are too many.
function Gibs.Add(gib: PVInstance)
	if not gibsFolder then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = Workspace
		gibsFolder = folder
	end
	gib.Parent = gibsFolder

	table.insert(activeGibs, gib)
	if #activeGibs > GibConfig.MaxGibs then
		local oldestGib = table.remove(activeGibs, 1) :: PVInstance
		oldestGib:Destroy()
	end
	Debris:AddItem(gib, GibConfig.Lifetime)
end

local function spawnGib(template: PVInstance, position: Vector3, velocity: Vector3)
	local gib = template:Clone()
	gib:PivotTo(CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6))
	local parts = getParts(gib)
	weldTogether(parts)
	for _, part in parts do
		part.Anchored = false
		part.CanCollide = true
	end
	Gibs.Add(gib)
	parts[1].AssemblyLinearVelocity = velocity
end

-- Takes the pack out of Workspace so it is not lying around in the map.
function Gibs.Load()
	getTemplates()
end

function Gibs.Scatter(position: Vector3, direction: Vector3)
	local gibTemplates = getTemplates()
	if #gibTemplates == 0 then
		return
	end
	for _ = 1, GibConfig.GibsPerLimb do
		local spread = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)
		spawnGib(
			gibTemplates[math.random(#gibTemplates)],
			position + spread,
			(direction + spread) * GibConfig.LaunchSpeed
		)
	end
end

return Gibs
