local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local FlashlightConfig = Framework.Common.FlashlightConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local ON_ATTRIBUTE = "IsFlashlightOn"
local FAILED_ATTRIBUTE = "FlashlightFailedUntil"
local CHECK_INTERVAL = 1

-- Whether each survivor's flashlight is on or has failed. FlashlightController draws the light.
local FlashlightService = {
	Client = {
		ToggleRequested = Framework.RemoteSignal(),
	},
}

local random = Random.new()
local lastPressTimes: { [Player]: number } = {}
local lastFailTimes: { [Player]: number } = {}

local function play(cueName: string, character: Model)
	if (SoundConfig.Cues :: { [string]: any })[cueName] then
		Framework.Services.SoundEffectService:Play(cueName, character)
	end
end

local function isFailed(character: Model): boolean
	return ((character:GetAttribute(FAILED_ATTRIBUTE) or 0) :: number) > Workspace:GetServerTimeNow()
end

local function getSurvivor(player: Player): Model?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 or not character:HasTag(Tags.Victim) then
		return nil
	end
	return character
end

local function onToggleRequested(player: Player)
	local character = getSurvivor(player)
	local now = os.clock()
	if not character or now - (lastPressTimes[player] or -math.huge) < FlashlightConfig.PressInterval then
		return
	end
	lastPressTimes[player] = now
	play("FlashlightClick", character)
	-- Shaking a dead one may bring it back.
	if character:GetAttribute(ON_ATTRIBUTE) and isFailed(character) then
		if random:NextNumber() < FlashlightConfig.RetryChance then
			character:SetAttribute(FAILED_ATTRIBUTE, nil)
		end
		return
	end
	character:SetAttribute(ON_ATTRIBUTE, if character:GetAttribute(ON_ATTRIBUTE) then nil else true)
end

-- A silent monster is left out, or the flashlight would tell on it.
local function isMonsterNear(position: Vector3): boolean
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		if
			monster:IsA("Model")
			and monster:IsDescendantOf(Workspace)
			and not monster:GetAttribute("IsSilent")
			and not monster:GetAttribute("IsCrouching")
			and (monster:GetPivot().Position - position).Magnitude < FlashlightConfig.FailDistance
		then
			return true
		end
	end
	return false
end

function FlashlightService:Fail(player: Player): boolean
	local character = getSurvivor(player)
	if not character or not character:GetAttribute(ON_ATTRIBUTE) or isFailed(character) then
		return false
	end
	lastFailTimes[player] = os.clock()
	local duration = random:NextNumber(FlashlightConfig.FailDuration.Min, FlashlightConfig.FailDuration.Max)
	character:SetAttribute(FAILED_ATTRIBUTE, Workspace:GetServerTimeNow() + duration)
	play("FlashlightFail", character)
	return true
end

function FlashlightService:Start()
	self.Client.ToggleRequested:Connect(onToggleRequested)
	Framework.OnPlayerRemoving(function(player: Player)
		lastPressTimes[player] = nil
		lastFailTimes[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			for _, player in Players:GetPlayers() do
				local character = getSurvivor(player)
				if
					character
					and os.clock() - (lastFailTimes[player] or -math.huge) > FlashlightConfig.FailCooldown
					and isMonsterNear(character:GetPivot().Position)
					and random:NextNumber() < FlashlightConfig.FailChance
				then
					self:Fail(player)
				end
			end
		end
	end)
end

return FlashlightService
