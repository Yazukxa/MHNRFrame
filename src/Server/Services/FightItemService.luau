local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local FightConfig = Framework.Common.FightConfig
local SurvivorConfig = Framework.Common.SurvivorConfig
local Tags = Framework.Common.Tags

local ITEMS = FightConfig.Items
local KINDS = { "Weapon", "Flare", "BearTrap" }
local PROMPT_NAMES = { Weapon = "Weapon", Flare = "Flare", BearTrap = "Bear trap" }
local ITEM_ATTRIBUTE = "FightItem"
local DROPPED_ATTRIBUTE = "IsDropped"
local FLARE_SLOW = "Flare"
local UPDATE_INTERVAL = 0.15
local GROUND_DISTANCE = 8
local TRAP_HEIGHT = 7 -- the monster's root is this far above the ground at most
local TRAPPED_FOOT_OFFSET = CFrame.new(-0.7, 0, -0.6)
local FLARE_LIGHT_COLOR = Color3.fromRGB(255, 72, 48)
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

type HeldItem = {
	Kind: string,
	Item: PVInstance,
	Uses: number,
	ReadyAt: number,
	IsBusy: boolean,
	Trove: Types.Trove,
}

type Trap = { Item: PVInstance, Position: Vector3, ArmedAt: number }

-- The things survivors find, carry one at a time, and use on the monster.
local FightItemService = {
	Client = {
		UseRequested = Framework.RemoteSignal(), -- which way the camera looks
		DropRequested = Framework.RemoteSignal(),
	},
}

local heldItems: { [Model]: HeldItem } = {}
local traps: { Trap } = {}
local flares: { [PVInstance]: number } = {} -- when each one goes out
local prompts: { [Instance]: ProximityPrompt } = {}

local function playSound(cueName: string, target: Model | BasePart)
	Framework.Services.SoundEffectService:Play(cueName, target)
end

local function forget(character: Model): HeldItem?
	local heldItem = heldItems[character]
	if not heldItem then
		return nil
	end
	heldItems[character] = nil
	heldItem.Trove:Clean()
	character:SetAttribute(ITEM_ATTRIBUTE, nil)
	return heldItem
end

local function discard(character: Model)
	local heldItem = forget(character)
	if heldItem then
		heldItem.Item:Destroy()
	end
end

local function untag(item: Instance)
	for _, kind in KINDS do
		item:RemoveTag(kind)
	end
end

-- Leaves the map's own copy to come back later, and returns one to carry.
local function takeFromMap(item: PVInstance): PVInstance
	if item:GetAttribute(DROPPED_ATTRIBUTE) then
		untag(item)
		return item
	end
	local copy = item:Clone()
	untag(copy)
	local prompt = copy:FindFirstChild("PickUpPrompt", true)
	if prompt then
		prompt:Destroy()
	end
	local parent = item.Parent
	item.Parent = nil
	task.delay(ITEMS.RespawnTime, function()
		if parent and parent:IsDescendantOf(Workspace) or parent == Workspace then
			item.Parent = parent
		else
			item:Destroy()
		end
	end)
	return copy
end

local function onPickUp(item: PVInstance, kind: string, player: Player)
	local character = player.Character
	if character and item:IsDescendantOf(Workspace) then
		FightItemService:Give(character, kind, item)
	end
end

local function watchItem(item: Instance, kind: string)
	if not item:IsA("PVInstance") or not item:IsDescendantOf(Workspace) or prompts[item] then
		return
	end
	local mainPart = Framework.Modules.FightItem.GetMainPart(item)
	if not mainPart then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickUpPrompt"
	prompt.ObjectText = PROMPT_NAMES[kind]
	prompt.ActionText = "Pick up"
	prompt.MaxActivationDistance = ITEMS.PickupDistance
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player: Player)
		onPickUp(item, kind, player)
	end)
	prompt.Parent = mainPart
	prompt:AddTag(Tags.ItemPrompt)
	prompts[item] = prompt
end

local function unwatchItem(item: Instance)
	local prompt = prompts[item]
	if prompt then
		prompts[item] = nil
		prompt:Destroy()
	end
end

-- Hands someone an item, off the map if one is given. They carry one at a time.
function FightItemService:Give(character: Model, kind: string, mapItem: PVInstance?): boolean
	if heldItems[character] or not Framework.Services.FightService:IsFree(character) then
		return false
	end
	local FightItem = Framework.Modules.FightItem
	local item = if mapItem then takeFromMap(mapItem) else FightItem.Create(kind)
	local trove = Framework.Trove.new()
	if not FightItem.Hold(item, kind, character, trove) then
		item:Destroy()
		return false
	end
	heldItems[character] = {
		Kind = kind,
		Item = item,
		Uses = if kind == "Weapon" then ITEMS.Weapon.Uses else 1,
		ReadyAt = 0,
		IsBusy = false,
		Trove = trove,
	}
	character:SetAttribute(ITEM_ATTRIBUTE, kind)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	trove:Connect(humanoid.Died, function()
		self:Drop(character)
	end)
	trove:Connect(character:GetAttributeChangedSignal("IsBleedingOut"), function()
		self:Drop(character)
	end)
	trove:Connect(character.AncestryChanged, function()
		if not character:IsDescendantOf(Workspace) then
			discard(character)
		end
	end)
	return true
end

-- Puts an item on the map for anyone to pick up.
function FightItemService:Place(item: PVInstance, kind: string, cframe: CFrame)
	Framework.Modules.FightItem.Loosen(item, true)
	item:PivotTo(cframe)
	item.Parent = Workspace
	item:SetAttribute(DROPPED_ATTRIBUTE, true)
	item:AddTag(kind)
	task.delay(ITEMS.DroppedLifetime, function()
		if item:HasTag(kind) then
			item:Destroy()
		end
	end)
end

function FightItemService:Drop(character: Model): boolean
	local heldItem = heldItems[character]
	if not heldItem or heldItem.IsBusy and heldItem.Kind ~= "Weapon" then
		return false
	end
	local cframe = character:GetPivot()
	forget(character)
	-- A used weapon is not worth picking up again as if it were new.
	if heldItem.Kind == "Weapon" and heldItem.Uses < ITEMS.Weapon.Uses then
		heldItem.Item:Destroy()
	else
		self:Place(heldItem.Item, heldItem.Kind, cframe)
	end
	return true
end

-- The monster they are up against already: the one they ride, or the one that holds them.
local function getEngagedBody(character: Model): Types.MonsterBody?
	return Framework.Services.ClimbService:GetMount(character) or Framework.Services.MonsterService:GetHolder(character)
end

local function findSwingTarget(character: Model, direction: Vector3): Types.MonsterBody?
	local engagedBody = getEngagedBody(character)
	if engagedBody then
		return engagedBody
	end
	local FightService = Framework.Services.FightService
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart
	-- Where they aim, not where they face: someone backing away can still hit it.
	local flatAim = direction * Vector3.new(1, 0, 1)
	local look = (if flatAim.Magnitude > 0.1 then flatAim else rootPart.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	return FightService:FindMonster(rootPart.Position, ITEMS.Weapon.Reach, function(torso: BasePart)
		local offset = (torso.Position - rootPart.Position) * Vector3.new(1, 0, 1)
		return (offset.Magnitude < 1 or look:Dot(offset.Unit) >= math.cos(math.rad(ITEMS.Weapon.ReachAngle)))
			and FightService:HasClearPath(rootPart.Position, torso.Position)
	end)
end

local function swing(character: Model, heldItem: HeldItem, direction: Vector3): boolean
	-- Someone fighting for their life finds the strength.
	local hasStrength = Framework.Services.SurvivorService:Spend(character, SurvivorConfig.Stamina.SwingCost)
	if not hasStrength and not getEngagedBody(character) then
		return false
	end
	heldItem.ReadyAt = Workspace:GetServerTimeNow() + ITEMS.Weapon.Cooldown
	Framework.Services.FightService:Animate(character, "WeaponSwing")
	playSound("Swing", character)
	task.delay(ITEMS.Weapon.HitDelay, function()
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if
			heldItems[character] ~= heldItem
			or not rootPart
			or not Framework.Services.FightService:IsAbleBodied(character)
		then
			return
		end
		local body = findSwingTarget(character, direction)
		if not body then
			return
		end
		heldItem.Uses -= 1
		playSound("WeaponHit", body.Character)
		Framework.Services.FightService:Strike(body, rootPart.CFrame.LookVector)
		if heldItem.Uses <= 0 then
			playSound("WeaponBreak", character)
			discard(character)
		end
	end)
	return true
end

local function createEmitter(texture: string, part: BasePart): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Parent = part
	return emitter
end

local function light(item: PVInstance)
	local mainPart = Framework.Modules.FightItem.GetMainPart(item)
	if not mainPart then
		return
	end
	local glow = Instance.new("PointLight")
	glow.Color = FLARE_LIGHT_COLOR
	glow.Brightness = 6
	glow.Range = 34
	glow.Shadows = true
	glow.Parent = mainPart

	local fire = createEmitter(FIRE_TEXTURE, mainPart)
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 190, 150), FLARE_LIGHT_COLOR)
	fire.LightEmission = 1
	fire.Size = NumberSequence.new(0.7, 0)
	fire.Lifetime = NumberRange.new(0.2, 0.4)
	fire.Speed = NumberRange.new(4, 9)
	fire.SpreadAngle = Vector2.new(35, 35)
	fire.Rate = 70

	local smoke = createEmitter(SMOKE_TEXTURE, mainPart)
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 80, 75))
	smoke.Transparency = NumberSequence.new(0.6, 1)
	smoke.Size = NumberSequence.new(0.6, 4)
	smoke.Lifetime = NumberRange.new(1.5, 3)
	smoke.Speed = NumberRange.new(1, 3)
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Rate = 14
	playSound("FlareLight", mainPart)
	playSound("FlareBurn", mainPart)
	flares[item] = Workspace:GetServerTimeNow() + ITEMS.Flare.BurnDuration
end

local function throwFlare(character: Model, heldItem: HeldItem, direction: Vector3)
	heldItem.IsBusy = true
	local FightService = Framework.Services.FightService
	FightService:Animate(character, "ItemThrow")
	task.delay(ITEMS.Flare.ThrowDelay, function()
		if heldItems[character] ~= heldItem then
			return
		end
		local engagedBody = getEngagedBody(character)
		forget(character)
		local item = heldItem.Item
		local mainPart = Framework.Modules.FightItem.GetMainPart(item)
		if not mainPart then
			item:Destroy()
			return
		end
		Framework.Modules.FightItem.Loosen(item, true)
		item.Parent = Workspace
		light(item)
		if engagedBody then
			-- Its hand comes open, and it sees nothing but light.
			FightService:Blind(engagedBody, ITEMS.Flare.FaceStunDuration * 2)
			FightService:Stun(engagedBody, ITEMS.Flare.FaceStunDuration, "Stunned")
			return
		end
		mainPart:SetNetworkOwner(nil)
		mainPart.AssemblyLinearVelocity = direction * ITEMS.Flare.ThrowSpeed + Vector3.yAxis * ITEMS.Flare.ThrowLift
		mainPart.AssemblyAngularVelocity = Random.new():NextUnitVector() * 12
	end)
end

local function setTrap(character: Model, heldItem: HeldItem): boolean
	local FightService = Framework.Services.FightService
	if not FightService:IsFree(character) then
		return false
	end
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local raycastParams = RaycastParams.new()
	local ignoredInstances: { Instance } = { character }
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, other in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, other)
		end
	end
	raycastParams.FilterDescendantsInstances = ignoredInstances
	raycastParams.RespectCanCollide = true
	local origin = (rootPart.CFrame * CFrame.new(0, 0, -ITEMS.BearTrap.PlaceDistance)).Position
	local ground = Workspace:Raycast(origin, Vector3.new(0, -GROUND_DISTANCE, 0), raycastParams)
	if not ground or not FightService:HasClearPath(rootPart.Position, origin, character) then
		return false
	end

	forget(character)
	FightService:Animate(character, "TrapPlace")
	local item = heldItem.Item
	local FightItem = Framework.Modules.FightItem
	FightItem.Loosen(item, false)
	FightItem.Anchor(item)
	item.Parent = Workspace
	-- Models and parts can have their pivot anywhere, so it is stood on the floor by its bounds.
	local _, yaw = rootPart.CFrame:ToOrientation()
	item:PivotTo(CFrame.new(ground.Position) * CFrame.Angles(0, yaw, 0))
	local boundsCFrame, size = FightItem.GetBounds(item)
	local extents = boundsCFrame:VectorToObjectSpace(Vector3.yAxis)
	local height = math.abs(extents.X) * size.X + math.abs(extents.Y) * size.Y + math.abs(extents.Z) * size.Z
	local lift = ground.Position + Vector3.new(0, height / 2, 0) - boundsCFrame.Position
	item:PivotTo(item:GetPivot() + lift)

	table.insert(traps, {
		Item = item,
		Position = ground.Position,
		ArmedAt = Workspace:GetServerTimeNow() + ITEMS.BearTrap.ArmTime,
	})
	if #traps > ITEMS.BearTrap.MaxPlaced then
		traps[1].Item:Destroy()
		table.remove(traps, 1)
	end
	local mainPart = FightItem.GetMainPart(item)
	if mainPart then
		playSound("TrapSet", mainPart)
	end
	return true
end

-- Swings, throws or sets down whatever they carry.
function FightItemService:Use(character: Model, direction: Vector3): boolean
	local heldItem = heldItems[character]
	if
		not heldItem
		or heldItem.IsBusy
		or Workspace:GetServerTimeNow() < heldItem.ReadyAt
		or not Framework.Services.FightService:IsAbleBodied(character)
		-- Knocked over, they can do nothing, but in the monster's hand they still can.
		or (character:GetAttribute("IsRagdolled") and not character:GetAttribute("HeldMode"))
	then
		return false
	end
	if heldItem.Kind == "Weapon" then
		return swing(character, heldItem, direction)
	elseif heldItem.Kind == "Flare" then
		throwFlare(character, heldItem, direction)
	else
		return setTrap(character, heldItem)
	end
	return true
end

-- Snaps shut on the first monster to step in it. One that has only just been stunned walks over it unharmed.
local function updateTraps(now: number)
	local FightService = Framework.Services.FightService
	for index = #traps, 1, -1 do
		local trap = traps[index]
		if not trap.Item:IsDescendantOf(Workspace) then
			table.remove(traps, index)
			continue
		end
		if now < trap.ArmedAt then
			continue
		end
		local body = FightService:FindMonster(
			trap.Position,
			TRAP_HEIGHT + ITEMS.BearTrap.TriggerDistance,
			function(torso)
				local offset = torso.Position - trap.Position
				return offset.Y > 0
					and offset.Y < TRAP_HEIGHT
					and (offset * Vector3.new(1, 0, 1)).Magnitude < ITEMS.BearTrap.TriggerDistance
			end
		)
		if not body or not FightService:Stun(body, ITEMS.BearTrap.StunDuration, "Trapped") then
			continue
		end
		table.remove(traps, index)
		body.RootPart.AssemblyLinearVelocity = Vector3.zero
		-- The Trapped animation has the left foot in it.
		local foot = body.RootPart.CFrame * TRAPPED_FOOT_OFFSET
		trap.Item:PivotTo(trap.Item:GetPivot() + Vector3.new(foot.X - trap.Position.X, 0, foot.Z - trap.Position.Z))
		playSound("TrapSnap", body.Character)
		Framework.Services.GoreService:Bleed(body.Character, 0.6, Vector3.yAxis, "Left Leg")
		task.delay(ITEMS.BearTrap.StunDuration, function()
			if Framework.Services.MonsterService:GetBodyOf(body.Character) == body then
				FightService:Stagger(body, ITEMS.BearTrap.LimpMultiplier, ITEMS.BearTrap.LimpDuration)
			end
			trap.Item:Destroy()
		end)
	end
end

local function updateFlares(now: number)
	local FightService = Framework.Services.FightService
	local flarePositions: { Vector3 } = {}
	for item, endsAt in flares do
		local mainPart = Framework.Modules.FightItem.GetMainPart(item)
		if now >= endsAt or not mainPart or not item:IsDescendantOf(Workspace) then
			flares[item] = nil
			item:Destroy()
		else
			table.insert(flarePositions, mainPart.Position)
		end
	end

	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local body = Framework.Services.MonsterService:GetBodyOf(monster)
		local head = monster:FindFirstChild("Head")
		if not body or not head then
			continue
		end
		local isNear = false
		for _, position in flarePositions do
			local offset = position - head.Position
			if
				offset.Magnitude > ITEMS.Flare.BlindDistance or not FightService:HasClearPath(head.Position, position)
			then
				continue
			end
			isNear = isNear or offset.Magnitude <= ITEMS.Flare.SlowDistance
			local isFacing = offset.Magnitude > 0.1
				and body.RootPart.CFrame.LookVector:Dot(offset.Unit) >= math.cos(math.rad(ITEMS.Flare.BlindAngle))
			if isFacing then
				FightService:Blind(body, ITEMS.Flare.BlindDuration)
			end
		end
		local slow = if isNear then ITEMS.Flare.SlowMultiplier else nil
		if slow ~= monster:GetAttribute("FlareSlow") then
			monster:SetAttribute("FlareSlow", slow)
			body:SetSlow(FLARE_SLOW, slow)
		end
	end
end

local function onUseRequested(player: Player, direction: any)
	local character = player.Character
	if not character then
		return
	end
	local isValid = typeof(direction) == "Vector3" and direction.Magnitude > 0.01 and direction.Magnitude < 1000
	FightItemService:Use(character, if isValid then direction.Unit else character:GetPivot().LookVector)
end

function FightItemService:Start()
	for _, kind in KINDS do
		CollectionService:GetInstanceAddedSignal(kind):Connect(function(item: Instance)
			watchItem(item, kind)
		end)
		CollectionService:GetInstanceRemovedSignal(kind):Connect(unwatchItem)
		for _, item in CollectionService:GetTagged(kind) do
			watchItem(item, kind)
		end
	end
	self.Client.UseRequested:Connect(onUseRequested)
	self.Client.DropRequested:Connect(function(player: Player)
		if player.Character then
			self:Drop(player.Character)
		end
	end)

	local elapsedTime = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsedTime += deltaTime
		if elapsedTime < UPDATE_INTERVAL then
			return
		end
		elapsedTime = 0
		local now = Workspace:GetServerTimeNow()
		updateTraps(now)
		updateFlares(now)
	end)
end

return FightItemService
