local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local DoorConfig = Framework.Common.DoorConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local SETTINGS = DoorConfig.Furniture
local PUSHING_ATTRIBUTE = "IsPushing"
local PUSHED_ATTRIBUTE = "IsPushed"
local DAMAGE_ATTRIBUTE = "BarricadeHits"
local ITEM_TAGS = { Tags.Weapon, Tags.Flare, Tags.BearTrap }
local UPDATE_INTERVAL = 0.2
local TOP_GAP = 0.6 -- how far above a piece something can be and still be standing on it
local STILL_SPEED = 0.4
local MOVING_SPEED = 1.5
local SLIPPERY = PhysicalProperties.new(0.4, 0, 0, 100, 0)

type PartState = { Anchored: boolean, Massless: boolean, Physical: PhysicalProperties? }

type Push = {
	Piece: Model,
	Character: Model,
	MainPart: BasePart,
	Grip: Attachment, -- on the one pushing, where the middle of the piece belongs
	Hold: Attachment,
	NextSoundAt: number,
	Trove: Types.Trove,
}

-- The furniture survivors push around, and what is left of it when the monster is done.
local FurnitureService = {}

local pushes: { [Model]: Push } = {} -- by piece
local pushesByCharacter: { [Model]: Push } = {}
-- Copies from before anything was moved: the piece, and the lamps and such that stood on it.
type Template = { Copy: Model, Parent: Instance, Things: { [Model]: Model } }
local templates: { [Model]: Template } = {}
local mainParts: { [Model]: BasePart } = {}

local function play(cueName: string, part: BasePart)
	if (SoundConfig.Cues :: { [string]: any })[cueName] then
		Framework.Services.SoundEffectService:Play(cueName, part)
	end
end

local function getParts(models: { Model }): { BasePart }
	local parts: { BasePart } = {}
	for _, model in models do
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)
			end
		end
	end
	return parts
end

local function findMainPart(piece: Model): BasePart?
	local mainPart, biggestVolume = nil, 0
	for _, part in getParts({ piece }) do
		local volume = part.Size.X * part.Size.Y * part.Size.Z
		if part.CanCollide and volume > biggestVolume then
			mainPart, biggestVolume = part, volume
		end
	end
	return mainPart
end

local function isItem(model: Model): boolean
	for _, tagName in ITEM_TAGS do
		if model:HasTag(tagName) then
			return true
		end
	end
	return false
end

-- Lamps and the like, from the same folder, that stand on a piece and have to come along.
local function findThingsOnTop(piece: Model): { Model }
	local things: { Model } = {}
	local parent = piece.Parent
	if not parent then
		return things
	end
	local candidates: { Instance } = {}
	for _, sibling in parent:GetChildren() do
		if sibling:IsA("Model") and sibling ~= piece and not sibling:HasTag(Tags.Door) then
			table.insert(candidates, sibling)
		end
	end
	if #candidates == 0 then
		return things
	end
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = candidates
	local bounds, size = piece:GetBoundingBox()
	local top = bounds * CFrame.new(0, size.Y / 2 + TOP_GAP / 2, 0)
	for _, part in Workspace:GetPartBoundsInBox(top, Vector3.new(size.X * 0.9, TOP_GAP, size.Z * 0.9), overlapParams) do
		local thing = part:FindFirstAncestorOfClass("Model")
		-- Something tall next to it is not standing on it.
		if thing and not table.find(things, thing) then
			local thingBounds, thingSize = thing:GetBoundingBox()
			if thingBounds.Position.Y - thingSize.Y / 2 > bounds.Position.Y + size.Y / 2 - TOP_GAP then
				table.insert(things, thing)
			end
		end
	end
	return things
end

local function weldTogether(parts: { BasePart }, mainPart: BasePart, trove: Types.Trove)
	for _, part in parts do
		if part ~= mainPart then
			local weld = trove:Add(Instance.new("WeldConstraint"))
			weld.Part0 = mainPart
			weld.Part1 = part
			weld.Parent = mainPart
		end
	end
end

-- Leaves the pusher's own body out of it, or the piece would shove them around.
local function ignoreCollisions(parts: { BasePart }, character: Model, trove: Types.Trove)
	for _, limb in character:GetDescendants() do
		if not limb:IsA("BasePart") then
			continue
		end
		for _, part in parts do
			if part.CanCollide then
				local constraint = trove:Add(Instance.new("NoCollisionConstraint"))
				constraint.Part0 = limb
				constraint.Part1 = part
				constraint.Parent = part
			end
		end
	end
end

local function loosen(parts: { BasePart }, mainPart: BasePart): { [BasePart]: PartState }
	local states: { [BasePart]: PartState } = {}
	for _, part in parts do
		states[part] = {
			Anchored = part.Anchored,
			Massless = part.Massless,
			Physical = part.CustomPhysicalProperties,
		}
		part.CustomPhysicalProperties = SLIPPERY
		part.Massless = part ~= mainPart
	end
	for _, part in parts do
		part.Anchored = false
	end
	return states
end

local function fasten(states: { [BasePart]: PartState })
	for part in states do
		part.Anchored = true
	end
	for part, state in states do
		part.Massless = state.Massless
		part.CustomPhysicalProperties = state.Physical
		part.AssemblyLinearVelocity = Vector3.zero
	end
end

local function createAttachment(parent: BasePart, cframe: CFrame, trove: Types.Trove): Attachment
	local attachment = trove:Add(Instance.new("Attachment"))
	attachment.CFrame = cframe
	attachment.Parent = parent
	return attachment
end

local function addConstraints(hold: Attachment, grip: Attachment, trove: Types.Trove)
	local alignPosition = trove:Add(Instance.new("AlignPosition"))
	alignPosition.Attachment0 = hold
	alignPosition.Attachment1 = grip
	alignPosition.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	-- Not upwards, so that it stays on the floor and goes down steps.
	alignPosition.MaxAxesForce = Vector3.new(SETTINGS.Force, 0, SETTINGS.Force)
	alignPosition.ForceRelativeTo = Enum.ActuatorRelativeTo.World
	alignPosition.MaxVelocity = SETTINGS.PushSpeed * 1.5
	alignPosition.Responsiveness = 25
	alignPosition.Parent = hold.Parent

	local alignOrientation = trove:Add(Instance.new("AlignOrientation"))
	alignOrientation.Attachment0 = hold
	alignOrientation.Attachment1 = grip
	alignOrientation.MaxTorque = math.huge
	alignOrientation.MaxAngularVelocity = SETTINGS.TurnSpeed
	alignOrientation.Responsiveness = 25
	alignOrientation.Parent = hold.Parent
end

function FurnitureService:GetPiece(character: Model): Model?
	local push = pushesByCharacter[character]
	return if push then push.Piece else nil
end

function FurnitureService:LetGo(character: Model)
	local push = pushesByCharacter[character]
	if push then
		push.Trove:Clean()
	end
end

-- Takes hold of a piece, which then stays in front of them until they let go.
function FurnitureService:Push(piece: Model, character: Model): boolean
	local player = Players:GetPlayerFromCharacter(character)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local mainPart = mainParts[piece]
	if
		pushes[piece]
		or pushesByCharacter[character]
		or piece:GetAttribute(PUSHED_ATTRIBUTE)
		or not mainPart
		or not mainPart:IsDescendantOf(Workspace)
		or not rootPart
		or not rootPart:IsA("BasePart")
		or Framework.Services.HidingService:IsOccupied(piece)
		or not Framework.Services.FightService:IsFree(character)
	then
		return false
	end
	local models = findThingsOnTop(piece)
	table.insert(models, piece)
	local parts = getParts(models)

	local trove = Framework.Trove.new()
	local physics = Framework.Trove.new() -- outlives the grip, until the piece has come to rest
	weldTogether(parts, mainPart, physics)
	ignoreCollisions(parts, character, trove)
	local upright = CFrame.new(mainPart.Position) * CFrame.fromOrientation(0, select(2, rootPart.CFrame:ToOrientation()), 0)
	local hold = createAttachment(mainPart, mainPart.CFrame:ToObjectSpace(upright), physics)
	local grip = createAttachment(rootPart, rootPart.CFrame:ToObjectSpace(upright), trove)
	addConstraints(hold, grip, trove)

	local push: Push = {
		Piece = piece,
		Character = character,
		MainPart = mainPart,
		Grip = grip,
		Hold = hold,
		NextSoundAt = 0,
		Trove = trove,
	}
	pushes[piece] = push
	pushesByCharacter[character] = push
	piece:SetAttribute(PUSHED_ATTRIBUTE, true)
	character:SetAttribute(PUSHING_ATTRIBUTE, true)
	local states = loosen(parts, mainPart)
	mainPart:SetNetworkOwner(player)

	trove:Add(function()
		pushes[piece] = nil
		pushesByCharacter[character] = nil
		character:SetAttribute(PUSHING_ATTRIBUTE, nil)
		task.spawn(function()
			local deadline = os.clock() + SETTINGS.SettleTime
			if mainPart:IsDescendantOf(Workspace) then
				mainPart:SetNetworkOwner(nil)
			end
			repeat
				task.wait(0.1)
			until not mainPart:IsDescendantOf(Workspace)
				or os.clock() > deadline
				or mainPart.AssemblyLinearVelocity.Magnitude < STILL_SPEED
			-- Smashed in the meantime, and its parts are flying.
			if not piece:GetAttribute("IsBroken") then
				fasten(states)
			end
			physics:Clean()
			piece:SetAttribute(PUSHED_ATTRIBUTE, nil)
		end)
	end)
	return true
end

-- One blow. True once it gives way, and then it is gone until it comes back in its old place.
function FurnitureService:Hit(piece: Model, hits: number, direction: Vector3): boolean
	local mainPart = mainParts[piece]
	if not mainPart or piece:GetAttribute("IsBroken") then
		return false
	end
	local damage = ((piece:GetAttribute(DAMAGE_ATTRIBUTE) or 0) :: number) + hits
	piece:SetAttribute(DAMAGE_ATTRIBUTE, damage)
	if damage < DoorConfig.Monster.HitsToBreak then
		play("DoorPound", mainPart)
		return false
	end
	play("DoorSmash", mainPart)
	self:Break(piece, direction)
	return true
end

function FurnitureService:Break(piece: Model, direction: Vector3)
	piece:SetAttribute("IsBroken", true)
	piece:RemoveTag(Tags.Pushable)
	local push = pushes[piece]
	if push then
		push.Trove:Clean()
	end
	for _, descendant in piece:GetDescendants() do
		if descendant:IsA("Constraint") or descendant:IsA("WeldConstraint") or descendant:IsA("ProximityPrompt") then
			descendant:Destroy()
		end
	end
	-- What stands on it falls apart with it, except for things survivors can use, which just drop.
	local template = templates[piece]
	local debris: { Model } = { piece }
	local lostCopies: { Model } = {}
	for _, thing in findThingsOnTop(piece) do
		if isItem(thing) then
			Framework.Modules.FightItem.Loosen(thing, true)
		elseif not thing:HasTag(Tags.Pushable) then
			table.insert(debris, thing)
			local copy = if template then template.Things[thing] else nil
			if copy then
				table.insert(lostCopies, copy)
			end
		end
	end
	for _, part in getParts(debris) do
		part.CanCollide = false -- it would block the doorway all over again
		part.Massless = false
		part.Anchored = false
		local spread = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.2, math.random() - 0.5)
		part.AssemblyLinearVelocity = (direction + spread) * SETTINGS.DebrisSpeed
		part.AssemblyAngularVelocity = spread * 12
	end

	templates[piece] = nil
	mainParts[piece] = nil
	for _, model in debris do
		task.delay(SETTINGS.DebrisLifetime, model.Destroy, model)
	end
	if template then
		task.delay(SETTINGS.RespawnTime, function()
			if template.Parent:IsDescendantOf(Workspace) then
				-- Before the piece, which looks for what stands on it as soon as it is back.
				for _, copy in lostCopies do
					copy.Parent = template.Parent
				end
				template.Copy.Parent = template.Parent
			end
		end)
	end
end

local function onTriggered(piece: Model, player: Player)
	local character = player.Character
	if not character or Framework.Services.MonsterService:IsMonster(player) then
		return
	end
	if pushesByCharacter[character] then
		FurnitureService:LetGo(character)
	else
		FurnitureService:Push(piece, character)
	end
end

local function addPiece(piece: Instance)
	if not piece:IsA("Model") or not piece:IsDescendantOf(Workspace) or mainParts[piece] then
		return
	end
	local mainPart = findMainPart(piece)
	if not mainPart then
		return
	end
	mainParts[piece] = mainPart
	local things: { [Model]: Model } = {}
	for _, thing in findThingsOnTop(piece) do
		if not isItem(thing) and not thing:HasTag(Tags.Pushable) then
			things[thing] = thing:Clone()
		end
	end
	templates[piece] = { Copy = piece:Clone(), Parent = piece.Parent :: Instance, Things = things }

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PushPrompt"
	prompt.ObjectText = piece.Name:gsub("(%l)(%u)", "%1 %2")
	prompt.ActionText = "Push"
	prompt.MaxActivationDistance = SETTINGS.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player: Player)
		onTriggered(piece, player)
	end)
	piece:GetAttributeChangedSignal(PUSHED_ATTRIBUTE):Connect(function()
		prompt.ActionText = if piece:GetAttribute(PUSHED_ATTRIBUTE) then "Let go" else "Push"
	end)
	prompt.Parent = mainPart
	prompt:AddTag(Tags.PushPrompt)
end

-- Anyone caught, hurt or left behind loses their grip.
local function update()
	for _, push in table.clone(pushes) do
		local offset = push.Hold.WorldPosition - push.Grip.WorldPosition
		if
			not push.MainPart:IsDescendantOf(Workspace)
			or not Framework.Services.FightService:IsFree(push.Character)
			or offset.Magnitude > SETTINGS.LoseDistance
		then
			push.Trove:Clean()
		elseif push.MainPart.AssemblyLinearVelocity.Magnitude > MOVING_SPEED and os.clock() >= push.NextSoundAt then
			push.NextSoundAt = os.clock() + SETTINGS.DragSoundInterval
			play("FurnitureDrag", push.MainPart)
		end
	end
end

function FurnitureService:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Pushable):Connect(addPiece)
	for _, piece in CollectionService:GetTagged(Tags.Pushable) do
		addPiece(piece)
	end
	task.spawn(function()
		while true do
			task.wait(UPDATE_INTERVAL)
			update()
		end
	end)
end

return FurnitureService
