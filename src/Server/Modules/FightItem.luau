local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

-- Things survivors pick up: any part or model, from the map or made here.
local FightItem = {}

local GRIP_NAME = "Grip" -- an Attachment on the item, where the hand goes, with its Y axis along the item
local WEAPON_GRIP = 0.35 -- of its length from the middle
local CARRIED_GROUP = "MonsterHeld"
local WOOD_COLOR = Color3.fromRGB(94, 70, 47)
local STEEL_COLOR = Color3.fromRGB(74, 72, 70)
local FLARE_COLOR = Color3.fromRGB(170, 32, 26)

local function createPart(
	className: string,
	size: Vector3,
	offset: CFrame,
	material: Enum.Material,
	color: Color3
): BasePart
	local part = Instance.new(className :: any) :: BasePart
	part.Size = size
	part.CFrame = offset
	part.Material = material
	part.Color = color
	part.Anchored = true
	return part
end

local function createPlank(model: Model): BasePart
	local plank = createPart("Part", Vector3.new(0.5, 4, 0.2), CFrame.identity, Enum.Material.Wood, WOOD_COLOR)
	plank.Parent = model
	for index = -1, 1 do
		local nail = createPart(
			"Part",
			Vector3.new(0.06, 0.06, 0.6),
			CFrame.new(index * 0.14, 1.5 + index * 0.18, 0),
			Enum.Material.CorrodedMetal,
			STEEL_COLOR
		)
		nail.Parent = model
	end
	return plank
end

local function createFlare(model: Model): BasePart
	local stick =
		createPart("Part", Vector3.new(0.25, 1.2, 0.25), CFrame.identity, Enum.Material.SmoothPlastic, FLARE_COLOR)
	stick.Parent = model
	return stick
end

local function createTrap(model: Model): BasePart
	local base =
		createPart("Part", Vector3.new(2, 0.15, 2.4), CFrame.identity, Enum.Material.CorrodedMetal, STEEL_COLOR)
	base.Parent = model
	for side = -1, 1, 2 do
		for index = -2, 2 do
			local tooth = createPart(
				"WedgePart",
				Vector3.new(0.12, 0.55, 0.3),
				CFrame.new(side * 0.95, 0.3, index * 0.45) * CFrame.Angles(0, 0, math.rad(side * -25)),
				Enum.Material.CorrodedMetal,
				STEEL_COLOR
			)
			tooth.Parent = model
		end
	end
	return base
end

local BUILDERS: { [string]: (model: Model) -> BasePart } = {
	Weapon = createPlank,
	Flare = createFlare,
	BearTrap = createTrap,
}

function FightItem.Create(kind: string): PVInstance
	local template = Framework.ServerAssets:FindFirstChild(kind)
	if template and template:IsA("PVInstance") then
		return template:Clone()
	end
	local model = Instance.new("Model")
	model.Name = kind
	model.PrimaryPart = BUILDERS[kind](model)
	return model
end

function FightItem.GetParts(item: Instance): { BasePart }
	local parts: { BasePart } = {}
	if item:IsA("BasePart") then
		table.insert(parts, item)
	end
	for _, descendant in item:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

function FightItem.GetMainPart(item: Instance): BasePart?
	if item:IsA("BasePart") then
		return item
	end
	return if item:IsA("Model") and item.PrimaryPart
		then item.PrimaryPart
		else item:FindFirstChildWhichIsA("BasePart", true)
end

function FightItem.GetBounds(item: PVInstance): (CFrame, Vector3)
	if item:IsA("Model") then
		return item:GetBoundingBox()
	end
	local part = item :: BasePart
	return part.CFrame, part.Size
end

-- Joins it into one piece and lets it move.
function FightItem.Loosen(item: PVInstance, canCollide: boolean)
	local mainPart = FightItem.GetMainPart(item)
	for _, part in FightItem.GetParts(item) do
		if mainPart and part ~= mainPart and not part:FindFirstChild("ItemWeld") then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "ItemWeld"
			weld.Part0 = mainPart
			weld.Part1 = part
			weld.Parent = part
		end
		part.CanCollide = canCollide
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = not canCollide
		part.CollisionGroup = if canCollide then "Default" else CARRIED_GROUP
	end
	for _, part in FightItem.GetParts(item) do
		part.Anchored = false
	end
end

function FightItem.Anchor(item: PVInstance)
	for _, part in FightItem.GetParts(item) do
		part.Anchored = true
		part.CanCollide = false
	end
end

-- Where the hand holds it, seen from its main part. Without a Grip attachment, that is near one end of
-- its longest side for a weapon, and the middle for anything else.
local function getGrip(item: PVInstance, kind: string, mainPart: BasePart): CFrame
	local grip = item:FindFirstChild(GRIP_NAME, true)
	if grip and grip:IsA("Attachment") then
		return mainPart.CFrame:ToObjectSpace(grip.WorldCFrame)
	end
	local boundsCFrame, size = FightItem.GetBounds(item)
	local alongLength = CFrame.identity
	if size.X > size.Y and size.X >= size.Z then
		alongLength = CFrame.Angles(0, 0, math.rad(-90))
	elseif size.Z > size.Y then
		alongLength = CFrame.Angles(math.rad(90), 0, 0)
	end
	local length = math.max(size.X, size.Y, size.Z)
	local distance = if kind == "Weapon" then -length * WEAPON_GRIP else 0
	return mainPart.CFrame:ToObjectSpace(boundsCFrame * alongLength * CFrame.new(0, distance, 0))
end

-- Puts it in the right hand, pointing forwards.
function FightItem.Hold(item: PVInstance, kind: string, character: Model, trove: Types.Trove): boolean
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local mainPart = FightItem.GetMainPart(item)
	if not hand or not hand:IsA("BasePart") or not mainPart then
		return false
	end
	FightItem.Loosen(item, false)
	local handOffset = CFrame.new(0, -hand.Size.Y / 2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local gripOffset = getGrip(item, kind, mainPart)
	local mainCFrame = hand.CFrame * handOffset * gripOffset:Inverse()
	item:PivotTo(mainCFrame * mainPart.CFrame:ToObjectSpace(item:GetPivot()))
	local weld = trove:Add(Instance.new("Weld"))
	weld.Name = "HeldItemWeld"
	weld.Part0 = hand
	weld.Part1 = mainPart
	weld.C0 = handOffset
	weld.C1 = gripOffset
	weld.Parent = hand
	item.Parent = character
	return true
end

return FightItem
