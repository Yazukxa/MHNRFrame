local PhysicsService = game:GetService("PhysicsService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local MonsterConfig = Framework.Common.MonsterConfig
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local MODEL_ATTRIBUTE = "IsMonsterModel"
local DEFAULT_GROUP = "Default"
local MONSTER_GROUP = "Monster"
local HELD_GROUP = "MonsterHeld"
local DRAGGED_GROUP = "MonsterDragged"

local MonsterService = {
	Client = {
		ActionRequested = Framework.RemoteSignal(),
	},
}

local bodies: { [Player]: Types.MonsterBody } = {}

local function getDirection(body: Types.MonsterBody, value: any): Vector3
	if typeof(value) == "Vector3" and value.Magnitude > 0.01 and value.Magnitude < 1000 then
		return value.Unit
	end
	return body.RootPart.CFrame.LookVector
end

local ACTIONS: { [string]: (body: Types.MonsterBody, value: any) -> () } = {
	Carry = function(body)
		body:Grab("Carry")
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
}

local function setCollisionGroup(character: Model, groupName: string)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = groupName
		end
	end
end

local function swapToMonsterModel(player: Player, character: Model, template: Instance)
	local model = template:Clone() :: Model
	model.Name = player.Name
	model:SetAttribute(MODEL_ATTRIBUTE, true)
	model:PivotTo(character:GetPivot())
	player.Character = model
	model.Parent = Workspace
	character:Destroy()
end

local function becomeMonster(player: Player, character: Model)
	local template = Framework.ServerAssets:FindFirstChild(MonsterConfig.ModelName)
	if template and not character:GetAttribute(MODEL_ATTRIBUTE) then
		-- The new character comes back through onCharacterAdded.
		swapToMonsterModel(player, character, template)
		return
	end
	if not template then
		character:ScaleTo(MonsterConfig.Scale)
	end
	character:RemoveTag(Tags.Victim)
	character:AddTag(Tags.Monster)
	setCollisionGroup(character, MONSTER_GROUP)
	bodies[player] = Framework.Modules.MonsterBody.new(character, player)
end

local function removeBody(player: Player, character: Model)
	local body = bodies[player]
	if body and body.Character == character then
		bodies[player] = nil
		body:Destroy()
	end
end

local function stopBeingMonster(player: Player, character: Model)
	removeBody(player, character)
	if character:GetAttribute(MODEL_ATTRIBUTE) then
		(player :: any):LoadCharacterAsync()
		return
	end
	character:ScaleTo(1)
	character:RemoveTag(Tags.Monster)
	character:AddTag(Tags.Victim)
	setCollisionGroup(character, DEFAULT_GROUP)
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
		character:AddTag(Tags.Victim)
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
		stopBeingMonster(player, character)
	end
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
