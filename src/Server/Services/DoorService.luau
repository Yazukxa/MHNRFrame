local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local DoorConfig = Framework.Common.DoorConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local LEAF_NAME = "Leaf"
local OPEN_ATTRIBUTE = "IsOpen"
local UPDATE_INTERVAL = 0.1
local PINNED_DISTANCE = 1.5 -- from the leaf to the torso of someone nailed to it
local BLOCKED_HEIGHT = 0.8 -- of the leaf, from its top; leaves out rugs and doorsteps

type Door = {
	Model: Model,
	Leaf: BasePart,
	Shut: CFrame, -- the hinge, with the door shut
	Doorway: CFrame, -- the middle of the leaf, with the door shut
	OpenAngle: number,
	IsOpen: boolean,
	ReadyAt: number,
	SwingId: number,
}

-- Every hinged door. The server decides, clients swing the door themselves so that it looks smooth, and the
-- server's own copy follows once the swing is over.
local DoorService = {
	Client = {
		Swung = Framework.RemoteSignal(), -- door, its new pivot, seconds
	},
}

local doors: { [Model]: Door } = {}

local function play(cueName: string, part: BasePart)
	if (SoundConfig.Cues :: { [string]: any })[cueName] then
		Framework.Services.SoundEffectService:Play(cueName, part)
	end
end

local function getPivot(door: Door): CFrame
	return door.Shut * CFrame.Angles(0, if door.IsOpen then math.rad(door.OpenAngle) else 0, 0)
end

local function isIntact(door: Door): boolean
	return door.Model:IsDescendantOf(Workspace) and door.Leaf:IsDescendantOf(door.Model)
end

-- Someone nailed to a door cannot stay hanging where it was.
local function freePinned(door: Door)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
		if not character:IsA("Model") or not torso or not character:GetAttribute("IsPinned") then
			continue
		end
		local offset = door.Leaf.CFrame:PointToObjectSpace((torso :: BasePart).Position)
		local reach = door.Leaf.Size / 2 + Vector3.one * PINNED_DISTANCE
		if math.abs(offset.X) < reach.X and math.abs(offset.Y) < reach.Y and math.abs(offset.Z) < reach.Z then
			Framework.Services.PinService:Free(character)
		end
	end
end

local function swing(door: Door, isOpen: boolean, duration: number)
	door.IsOpen = isOpen
	door.ReadyAt = os.clock() + duration + DoorConfig.Cooldown
	door.SwingId += 1
	local swingId = door.SwingId
	freePinned(door)
	local pivot = getPivot(door)
	door.Model:SetAttribute(OPEN_ATTRIBUTE, isOpen)
	-- Nobody gets shoved or stuck by a door that is still moving.
	door.Leaf.CanCollide = false
	DoorService.Client.Swung:FireAll(door.Model, pivot, duration)
	task.delay(duration, function()
		if door.SwingId == swingId and isIntact(door) then
			door.Model:PivotTo(pivot)
			door.Leaf.CanCollide = true
		end
	end)
end

function DoorService:GetDoor(model: Model): Door?
	return doors[model]
end

-- The furniture standing in the doorway, if there is any.
function DoorService:GetBlockers(model: Model): { Model }
	local door = doors[model]
	local blockers: { Model } = {}
	if not door then
		return blockers
	end
	local pieces = CollectionService:GetTagged(Tags.Pushable)
	if #pieces == 0 then
		return blockers
	end
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = pieces
	local size = door.Leaf.Size
	local height = size.Y * BLOCKED_HEIGHT
	local center = door.Doorway * CFrame.new(0, (size.Y - height) / 2, 0)
	-- The leaf's thin side faces through the doorway.
	local boxSize = if size.X < size.Z
		then Vector3.new(DoorConfig.BlockDepth, height, size.Z * 0.85)
		else Vector3.new(size.X * 0.85, height, DoorConfig.BlockDepth)
	local found: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInBox(center, boxSize, overlapParams) do
		for _, piece in pieces do
			if piece:IsA("Model") and not found[piece] and part:IsDescendantOf(piece) then
				found[piece] = true
				table.insert(blockers, piece)
			end
		end
	end
	return blockers
end

function DoorService:IsBlocked(model: Model): boolean
	return #self:GetBlockers(model) > 0
end

-- Opens or shuts a door. False when it is still moving, or something is in front of it.
function DoorService:Use(model: Model, character: Model?): boolean
	local door = doors[model]
	if not door or not isIntact(door) or os.clock() < door.ReadyAt then
		return false
	end
	if self:IsBlocked(model) then
		door.ReadyAt = os.clock() + DoorConfig.RattleTime
		play("DoorRattle", door.Leaf)
		return false
	end
	swing(door, not door.IsOpen, DoorConfig.SwingDuration)
	if not (character and character:GetAttribute("IsSilent")) then
		play(if door.IsOpen then "DoorOpen" else "DoorClose", door.Leaf)
	end
	return true
end

-- Moves a door by itself, with a sound of its own. Something in front of it keeps it still.
function DoorService:Haunt(model: Model, duration: number, cueName: string): boolean
	local door = doors[model]
	if not door or not isIntact(door) or os.clock() < door.ReadyAt or self:IsBlocked(model) then
		return false
	end
	swing(door, not door.IsOpen, duration)
	play(cueName, door.Leaf)
	return true
end

-- Throws a shut door open, whatever is in front of it. Quiet when something else already made the noise.
function DoorService:Burst(model: Model, isQuiet: boolean?): boolean
	local door = doors[model]
	if not door or not isIntact(door) or door.IsOpen then
		return false
	end
	swing(door, true, DoorConfig.BurstDuration)
	if not isQuiet then
		play("DoorSmash", door.Leaf)
	end
	return true
end

-- Shut doors a character could reach, closest first.
function DoorService:GetShutDoors(position: Vector3, reach: number): { Door }
	local found: { Door } = {}
	for _, door in doors do
		if not door.IsOpen and isIntact(door) and (door.Doorway.Position - position).Magnitude <= reach then
			table.insert(found, door)
		end
	end
	table.sort(found, function(first: Door, second: Door)
		return (first.Doorway.Position - position).Magnitude < (second.Doorway.Position - position).Magnitude
	end)
	return found
end

local function onTriggered(model: Model, player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local body = Framework.Services.MonsterService:GetBody(player)
	if body then
		if not body.IsStunned then
			DoorService:Use(model, character)
		end
	elseif Framework.Services.FightService:IsFree(character) then
		DoorService:Use(model, character)
	end
end

local function addDoor(model: Instance)
	if not model:IsA("Model") or not model:IsDescendantOf(Workspace) or doors[model] then
		return
	end
	local leaf = model:FindFirstChild(LEAF_NAME)
	if not leaf or not leaf:IsA("BasePart") then
		warn(`{model:GetFullName()} is tagged {Tags.Door} but has no part named {LEAF_NAME}`)
		return
	end
	local door: Door = {
		Model = model,
		Leaf = leaf,
		Shut = model:GetPivot(),
		Doorway = leaf.CFrame,
		OpenAngle = (model:GetAttribute("OpenAngle") or DoorConfig.DefaultOpenAngle) :: number,
		IsOpen = model:GetAttribute("StartsOpen") == true,
		ReadyAt = 0,
		SwingId = 0,
	}
	doors[model] = door
	leaf.CanCollide = true
	model:PivotTo(getPivot(door))
	model:SetAttribute(OPEN_ATTRIBUTE, door.IsOpen)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorPrompt"
	prompt.ObjectText = "Door"
	prompt.ActionText = if door.IsOpen then "Close" else "Open"
	prompt.MaxActivationDistance = DoorConfig.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player: Player)
		onTriggered(model, player)
	end)
	model:GetAttributeChangedSignal(OPEN_ATTRIBUTE):Connect(function()
		prompt.ActionText = if door.IsOpen then "Close" else "Open"
	end)
	prompt.Parent = leaf
	prompt:AddTag(Tags.DoorPrompt)
end

local function removeDoor(model: Instance)
	local door = doors[model :: Model]
	if door then
		doors[model :: Model] = nil
		local prompt = door.Leaf:FindFirstChild("DoorPrompt")
		if prompt then
			prompt:Destroy()
		end
	end
end

-- A monster with its hands full, or at full speed, does not stop for a door.
local function burstThrough()
	local settings = DoorConfig.Monster
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local body = Framework.Services.MonsterService:GetBodyOf(monster)
		if not body or body.IsStunned or not (body.IsRushing or body.Held) then
			continue
		end
		for _, door in DoorService:GetShutDoors(body.RootPart.Position, settings.BurstReach) do
			if not DoorService:IsBlocked(door.Model) then
				DoorService:Burst(door.Model)
			end
		end
	end
end

function DoorService:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Door):Connect(addDoor)
	CollectionService:GetInstanceRemovedSignal(Tags.Door):Connect(removeDoor)
	for _, model in CollectionService:GetTagged(Tags.Door) do
		addDoor(model)
	end
	task.spawn(function()
		while true do
			task.wait(UPDATE_INTERVAL)
			burstThrough()
		end
	end)
end

return DoorService
