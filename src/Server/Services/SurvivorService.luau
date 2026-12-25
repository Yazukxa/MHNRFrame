local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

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
local SPEED_ATTRIBUTES = { RUNNING_ATTRIBUTE, STRETCHED_ATTRIBUTE, MULTIPLIER_ATTRIBUTE, PUSHING_ATTRIBUTE }

-- How fast everyone but the monster moves.
local SurvivorService = {
	Client = {
		RunRequested = Framework.RemoteSignal(), -- true when the key goes down, false when it comes up
	},
}

local wantsToRun: { [Player]: boolean } = {}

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
	humanoid.WalkSpeed = speed * ((character:GetAttribute(MULTIPLIER_ATTRIBUTE) or 1) :: number)
end

local function showRunning(player: Player, character: Model)
	character:SetAttribute(RUNNING_ATTRIBUTE, wantsToRun[player] or nil)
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
		showRunning(player, character)
	end
	updateSpeed(character, humanoid)
end

local function onRunRequested(player: Player, isRunning: any)
	wantsToRun[player] = isRunning == true
	local character = player.Character
	if character and character:HasTag(Tags.Victim) then
		showRunning(player, character)
	end
end

function SurvivorService:Start()
	self.Client.RunRequested:Connect(onRunRequested)
	CollectionService:GetInstanceAddedSignal(Tags.Victim):Connect(onSurvivorAdded)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		onSurvivorAdded(character)
	end
	Framework.OnPlayerRemoving(function(player: Player)
		wantsToRun[player] = nil
	end)
end

return SurvivorService
