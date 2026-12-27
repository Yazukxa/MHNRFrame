local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterConfig = Framework.Common.MonsterConfig
local ScareConfig = Framework.Common.ScareConfig
local Tags = Framework.Common.Tags

local NAME = "Apparition"
local KEPT_CLASSES = { "BasePart", "DataModelMesh", "JointInstance", "WeldConstraint", "Attachment", "Accoutrement", "Model" }
local THIRD_PERSON_ANGLE = 20 -- degrees

-- A dark figure only this player sees. It has the monster's shape, so that nobody can tell it from the real one.
local Apparition = {}

local function getSource(): Model?
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		if monster:IsA("Model") and monster:FindFirstChild("Head") and monster:FindFirstChild("HumanoidRootPart") then
			return monster
		end
	end
	return Players.LocalPlayer.Character
end

local function isKept(instance: Instance): boolean
	for _, className in KEPT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function clean(instance: Instance)
	for _, tagName in instance:GetTags() do
		instance:RemoveTag(tagName)
	end
	for attributeName in instance:GetAttributes() do
		-- Roblox keeps names that start like this for itself, and changing one is an error.
		if string.sub(attributeName, 1, 3) ~= "RBX" then
			instance:SetAttribute(attributeName, nil)
		end
	end
end

local function darken(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Color = part.Color:Lerp(Color3.new(), ScareConfig.FigureDarkness)
	part.Material = Enum.Material.SmoothPlastic
	part.LocalTransparencyModifier = 0
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
end

-- Not in the world yet. Set its feet with Place.
function Apparition.new(): Model?
	local source = getSource()
	if not source then
		return nil
	end
	local wasArchivable = source.Archivable
	source.Archivable = true
	local figure = source:Clone()
	source.Archivable = wasArchivable

	-- The tags have to go before it enters the world, or the game would take it for a real monster.
	clean(figure)
	for _, descendant in figure:GetDescendants() do
		if not isKept(descendant) then
			descendant:Destroy()
			continue
		end
		clean(descendant)
		if descendant:IsA("BasePart") then
			darken(descendant)
		elseif descendant:IsA("SpecialMesh") then
			descendant.TextureId = ""
		end
	end
	local rootPart = figure:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		rootPart.Transparency = 1
		figure.PrimaryPart = rootPart
	end
	figure.Name = NAME
	figure:ScaleTo(MonsterConfig.Scale)
	local head = figure:FindFirstChild("Head")
	if Framework.Common.MonsterLookConfig.IsEnabled and head and head:IsA("BasePart") then
		Framework.Modules.MonsterEyes.Create(head, figure)
	end
	return figure
end

-- Stands it on the ground at a position, facing another.
function Apparition.Place(figure: Model, ground: Vector3, target: Vector3)
	local flatTarget = Vector3.new(target.X, ground.Y, target.Z)
	local upright = if (flatTarget - ground).Magnitude > 0.1
		then CFrame.lookAt(ground, flatTarget)
		else CFrame.new(ground)
	figure:PivotTo(upright)
	local lowest = math.huge
	for _, descendant in figure:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			lowest = math.min(lowest, descendant.Position.Y - descendant.Size.Y / 2)
		end
	end
	if lowest < math.huge then
		figure:PivotTo(upright + Vector3.yAxis * (ground.Y - lowest))
	end
	figure.Parent = Workspace
end

-- Which way to put a figure from a survivor, for it to be right in their view. In third person that is a little to
-- one side, or their own back would cover it.
function Apparition.GetDirection(camera: Camera): Vector3
	local look = (camera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	if Framework.Common.CameraConfig.IsSurvivorFirstPerson then
		return look
	end
	local side = if math.random() < 0.5 then -1 else 1
	return CFrame.Angles(0, math.rad(THIRD_PERSON_ANGLE) * side, 0):VectorToWorldSpace(look)
end

return Apparition
