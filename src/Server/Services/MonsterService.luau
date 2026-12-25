local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local MonsterConfig = Framework.Common.MonsterConfig
local SurvivorConfig = Framework.Common.SurvivorConfig
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local MODEL_ATTRIBUTE = "IsMonsterModel"
local APPEARANCE_TIMEOUT = 10
local MONSTER_GROUP = "Monster"
local HELD_GROUP = "MonsterHeld"
local DRAGGED_GROUP = "MonsterDragged"

local MonsterService = {
	Client = {
		ActionRequested = Framework.RemoteSignal(),
		ActionPerformed = Framework.RemoteSignal(),
	},
}

local bodies: { [Player]: Types.MonsterBody } = {}
local bodiesByCharacter: { [Model]: Types.MonsterBody } = {}

local function getDirection(body: Types.MonsterBody, value: any): Vector3
	if typeof(value) == "Vector3" and value.Magnitude > 0.01 and value.Magnitude < 1000 then
		return value.Unit
	end
	return body.RootPart.CFrame.LookVector
end

local ACTIONS: { [string]: (body: Types.MonsterBody, value: any) -> () } = {
	Carry = function(body)
		if body.Spike then
			body:Skewer()
		else
			body:Grab("Carry")
		end
	end,
	Grapple = function(body, value)
		body:Grapple(getDirection(body, value))
	end,
	Slam = function(body)
		body:Slam()
	end,
	Silent = function(body)
		body:SetSilent(not body.IsSilent)
	end,
	Drag = function(body)
		body:Grab("Drag")
	end,
	Release = function(body)
		body:Release()
	end,
	Throw = function(body, value)
		body:Throw(getDirection(body, value))
	end,
	Rip = function(body)
		body:Rip()
	end,
	Attack = function(body)
		body:Attack()
	end,
	Rush = function(body)
		body:Rush()
	end,
	Spike = function(body)
		body:ToggleSpike()
	end,
	Kill = function(body)
		body:Kill()
	end,
	Crouch = function(body)
		body:SetCrouching(not body.IsCrouching)
	end,
}

local function setCollisionGroup(character: Model, groupName: string)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = groupName
		end
	end
end

-- The animations are R6, so an avatar of any other kind is rebuilt as one.
local function createMonsterModel(humanoid: Humanoid): Model
	local template = Framework.ServerAssets:FindFirstChild(MonsterConfig.ModelName)
	if template then
		return template:Clone() :: Model
	end
	local model = (Players :: any):CreateHumanoidModelFromDescriptionAsync(
		humanoid:GetAppliedDescription(),
		Enum.HumanoidRigType.R6
	) :: Model
	model:ScaleTo(MonsterConfig.Scale)
	return model
end

local function swapToMonsterModel(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local wasCreated, result = pcall(createMonsterModel, humanoid)
	if not wasCreated then
		warn(`Could not make {player.Name}'s monster body: {result}`)
		return
	end
	-- Building it takes a moment, and the player may have died, left or been turned back since.
	local model = result :: Model
	if player.Character ~= character or humanoid.Health <= 0 or not MonsterService:IsMonster(player) then
		model:Destroy()
		return
	end

	-- Roblox's own animations would play over the monster's.
	local defaultAnimate = model:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end
	model.Name = player.Name
	model:SetAttribute(MODEL_ATTRIBUTE, true)
	model:PivotTo(character:GetPivot())
	player.Character = model
	model.Parent = Workspace
	character:Destroy()
end

local function becomeMonster(player: Player, character: Model)
	if not character:GetAttribute(MODEL_ATTRIBUTE) then
		-- The new character comes back through onCharacterAdded.
		swapToMonsterModel(player, character)
		return
	end
	local body = MonsterService:AddBody(character, player)
	bodies[player] = body
	body.Performed:Connect(function(moveName: string)
		MonsterService.Client.ActionPerformed:Fire(player, moveName)
	end)
end

local function removeBody(player: Player, character: Model)
	local body = bodies[player]
	if body and body.Character == character then
		bodies[player] = nil
		MonsterService:RemoveBody(character)
	end
end

local function makeSurvivor(player: Player, character: Model)
	character:AddTag(Tags.Victim)
	-- Clothes and hair that arrive after the change would keep their full size.
	local deadline = os.clock() + APPEARANCE_TIMEOUT
	while not player:HasAppearanceLoaded() and os.clock() < deadline do
		task.wait()
	end
	if character.Parent and not character:HasTag(Tags.Monster) then
		character:ScaleTo(SurvivorConfig.Scale)
	end
end

local function onCharacterAdded(character: Model, player: Player, trove: Types.Trove)
	character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")
	if player.Character ~= character then
		return
	end
	trove:Add(function()
		removeBody(player, character)
	end)
	if not MonsterService:IsMonster(player) then
		makeSurvivor(player, character)
	elseif not bodies[player] then
		becomeMonster(player, character)
	end
end

local function onActionRequested(player: Player, actionName: any, value: any)
	local body = bodies[player]
	local action = if typeof(actionName) == "string" then ACTIONS[actionName] else nil
	if body and action then
		action(body, value)
	end
end

function MonsterService:IsMonster(player: Player): boolean
	return player:GetAttribute(MONSTER_ATTRIBUTE) == true
end

-- Lasts through respawns until it is turned off again.
function MonsterService:SetMonster(player: Player, isMonster: boolean)
	if self:IsMonster(player) == isMonster then
		return
	end
	player:SetAttribute(MONSTER_ATTRIBUTE, isMonster)

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if isMonster then
		becomeMonster(player, character)
	else
		removeBody(player, character)
		if character:GetAttribute(MODEL_ATTRIBUTE) then
			(player :: any):LoadCharacterAsync()
		end
	end
end

-- Gives a character the monster's abilities. Without an owner, something other than a player drives it.
function MonsterService:AddBody(character: Model, owner: Player?): Types.MonsterBody
	setCollisionGroup(character, MONSTER_GROUP)
	local body = Framework.Modules.MonsterBody.new(character, owner)
	bodiesByCharacter[character] = body
	body.Performed:Connect(function(moveName: string)
		Framework.Services.SoundEffectService:PlayMove(character, moveName)
	end)
	body.Connected:Connect(function(moveName: string, target: Model)
		Framework.Services.SoundEffectService:PlayHit(target, moveName)
	end)
	character:AddTag(Tags.Monster)
	return body
end

function MonsterService:RemoveBody(character: Model)
	local body = bodiesByCharacter[character]
	if body then
		bodiesByCharacter[character] = nil
		body:Destroy()
	end
end

function MonsterService:GetBodyOf(character: Model): Types.MonsterBody?
	return bodiesByCharacter[character]
end

-- Whichever monster has hold of this character.
function MonsterService:GetHolder(character: Model): Types.MonsterBody?
	for _, body in bodiesByCharacter do
		if body.Held and body.Held.Character == character then
			return body
		end
	end
	return nil
end

function MonsterService:GetBody(player: Player): Types.MonsterBody?
	return bodies[player]
end

function MonsterService:Init()
	for _, groupName in { MONSTER_GROUP, HELD_GROUP, DRAGGED_GROUP } do
		PhysicsService:RegisterCollisionGroup(groupName)
	end
	PhysicsService:CollisionGroupSetCollidable(DRAGGED_GROUP, MONSTER_GROUP, false)
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(HELD_GROUP, group.name, false)
	end
end

function MonsterService:Start()
	Framework.OnCharacterAdded(onCharacterAdded)
	self.Client.ActionRequested:Connect(onActionRequested)
end

return MonsterService
