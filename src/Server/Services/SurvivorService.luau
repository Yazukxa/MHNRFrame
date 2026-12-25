local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local DoorConfig = Framework.Common.DoorConfig
local StretchConfig = Framework.Common.StretchConfig
local SurvivorConfig = Framework.Common.SurvivorConfig
local Tags = Framework.Common.Tags

local RUNNING_ATTRIBUTE = "IsRunning"
local STRETCHED_ATTRIBUTE = "IsStretched"
-- Anything that slows someone down for a while sets this, instead of WalkSpeed.
local MULTIPLIER_ATTRIBUTE = "SpeedMultiplier"
local PUSHING_ATTRIBUTE = "IsPushing"
local ITEM_ATTRIBUTE = "FightItem"
local STAMINA_ATTRIBUTE = "Stamina" -- from 0 to 1
local EXHAUSTED_ATTRIBUTE = "IsExhausted"
local HURT_ATTRIBUTE = "HurtLevel"
local HIDING_ATTRIBUTE = "IsHiding"
local SPEED_ATTRIBUTES = {
	RUNNING_ATTRIBUTE,
	STRETCHED_ATTRIBUTE,
	MULTIPLIER_ATTRIBUTE,
	PUSHING_ATTRIBUTE,
	ITEM_ATTRIBUTE,
	EXHAUSTED_ATTRIBUTE,
	HURT_ATTRIBUTE,
}
local STAMINA = SurvivorConfig.Stamina
local UPDATE_INTERVAL = 0.1
local MIN_RUNNING_SPEED = 4 -- holding the key while standing still costs nothing

-- How fast everyone but the monster moves.
local SurvivorService = {
	Client = {
		RunRequested = Framework.RemoteSignal(), -- true when the key goes down, false when it comes up
	},
}

local wantsToRun: { [Player]: boolean } = {}
local recoverTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function updateSpeed(character: Model, humanoid: Humanoid)
	local speed = if character:GetAttribute(RUNNING_ATTRIBUTE)
		then SurvivorConfig.RunSpeed
		else SurvivorConfig.WalkSpeed
	if character:GetAttribute(STRETCHED_ATTRIBUTE) then
		speed *= StretchConfig.WalkSpeedMultiplier
	end
	if character:GetAttribute(PUSHING_ATTRIBUTE) then
		speed = math.min(speed, DoorConfig.Furniture.PushSpeed)
	end
	if character:GetAttribute(EXHAUSTED_ATTRIBUTE) then
		speed *= STAMINA.ExhaustedMultiplier
	end
	local hurtLevel = character:GetAttribute(HURT_ATTRIBUTE) :: number?
	if hurtLevel then
		speed *= SurvivorConfig.Hurt[#SurvivorConfig.Hurt + 1 - hurtLevel].SpeedMultiplier
	end
	speed *= SurvivorConfig.CarryMultipliers[character:GetAttribute(ITEM_ATTRIBUTE) :: any] or 1
	humanoid.WalkSpeed = speed * ((character:GetAttribute(MULTIPLIER_ATTRIBUTE) or 1) :: number)
end

local function showRunning(player: Player, character: Model)
	local canRun = wantsToRun[player]
		and not character:GetAttribute(EXHAUSTED_ATTRIBUTE)
		and not character:GetAttribute(HIDING_ATTRIBUTE)
	character:SetAttribute(RUNNING_ATTRIBUTE, canRun or nil)
end

local function updateHurt(character: Model, humanoid: Humanoid)
	local health = humanoid.Health / humanoid.MaxHealth
	local hurtLevel: number? = nil
	for index, stage in SurvivorConfig.Hurt do
		if health < stage.Health then
			hurtLevel = #SurvivorConfig.Hurt + 1 - index
			break
		end
	end
	character:SetAttribute(HURT_ATTRIBUTE, hurtLevel)
end

local function setStamina(player: Player, character: Model, stamina: number)
	character:SetAttribute(STAMINA_ATTRIBUTE, math.clamp(stamina, 0, 1))
	local isExhausted = character:GetAttribute(EXHAUSTED_ATTRIBUTE) == true
	if stamina <= 0 and not isExhausted then
		character:SetAttribute(EXHAUSTED_ATTRIBUTE, true)
		showRunning(player, character)
	elseif isExhausted and stamina >= STAMINA.ExhaustedUntil then
		character:SetAttribute(EXHAUSTED_ATTRIBUTE, nil)
		showRunning(player, character)
	end
end

local function updateStamina(deltaTime: number)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local stamina = if character then character:GetAttribute(STAMINA_ATTRIBUTE) :: number? else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not character or not stamina or not rootPart then
			continue
		end
		local velocity = rootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local isOnFoot = not character:GetAttribute("IsRagdolled") and not character:GetAttribute("IsClimbing")
		if character:GetAttribute(RUNNING_ATTRIBUTE) and isOnFoot and velocity.Magnitude > MIN_RUNNING_SPEED then
			recoverTimes[character] = now + STAMINA.RecoverDelay
			setStamina(player, character, stamina - deltaTime / STAMINA.RunDuration)
		elseif stamina < 1 and now >= (recoverTimes[character] or 0) then
			setStamina(player, character, stamina + deltaTime / STAMINA.RecoverDuration)
		end
	end
end

local function onSurvivorAdded(character: Instance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not character:IsA("Model") or not humanoid then
		return
	end
	for _, attributeName in SPEED_ATTRIBUTES do
		character:GetAttributeChangedSignal(attributeName):Connect(function()
			updateSpeed(character, humanoid)
		end)
	end
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		-- Shift would lock the mouse as well.
		player.DevEnableMouseLock = false
		character:SetAttribute(STAMINA_ATTRIBUTE, 1)
		character:GetAttributeChangedSignal(HIDING_ATTRIBUTE):Connect(function()
			showRunning(player, character)
		end)
		showRunning(player, character)
	end
	humanoid.HealthChanged:Connect(function()
		updateHurt(character, humanoid)
	end)
	updateHurt(character, humanoid)
	updateSpeed(character, humanoid)
end

local function onRunRequested(player: Player, isRunning: any)
	wantsToRun[player] = isRunning == true
	local character = player.Character
	if character and character:HasTag(Tags.Victim) then
		showRunning(player, character)
	end
end

-- Takes the effort something costs. False, and nothing taken, when they are too tired for it.
function SurvivorService:Spend(character: Model, amount: number): boolean
	local player = Players:GetPlayerFromCharacter(character)
	local stamina = character:GetAttribute(STAMINA_ATTRIBUTE) :: number?
	if not player or not stamina then
		return true
	end
	if character:GetAttribute(EXHAUSTED_ATTRIBUTE) or stamina < amount then
		return false
	end
	recoverTimes[character] = os.clock() + STAMINA.RecoverDelay
	setStamina(player, character, stamina - amount)
	return true
end

function SurvivorService:Start()
	self.Client.RunRequested:Connect(onRunRequested)
	CollectionService:GetInstanceAddedSignal(Tags.Victim):Connect(onSurvivorAdded)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		onSurvivorAdded(character)
	end
	local elapsedTime = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsedTime += deltaTime
		if elapsedTime >= UPDATE_INTERVAL then
			updateStamina(elapsedTime)
			elapsedTime = 0
		end
	end)
	Framework.OnPlayerRemoving(function(player: Player)
		wantsToRun[player] = nil
	end)
end

return SurvivorService
