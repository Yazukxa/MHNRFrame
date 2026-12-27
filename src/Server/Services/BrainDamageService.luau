local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local BrainDamageConfig = Framework.Common.BrainDamageConfig
local Tags = Framework.Common.Tags

local ATTRIBUTE = "BrainDamage"
local DOWNED_ATTRIBUTE = "IsBleedingOut"
local UPDATE_INTERVAL = 1

-- Hits a survivor lives through leave them concussed. How badly, from 0 to 1, is the character's
-- BrainDamage attribute, which the voice and the hurt player's screen follow. It wears off.
local BrainDamageService = {}

type Injury = {
	Severity: number,
	RecoversAt: number,
}

local injuries: { [Model]: Injury } = {}

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and character:IsDescendantOf(Workspace)
end

local function show(character: Model, severity: number)
	local rounded = math.round(severity * 100) / 100
	character:SetAttribute(ATTRIBUTE, if rounded > 0 then rounded else nil)
end

local function update()
	local now = Workspace:GetServerTimeNow()
	for character, injury in table.clone(injuries) do
		if not isAlive(character) then
			BrainDamageService:Set(character, 0)
		elseif now >= injury.RecoversAt and not character:GetAttribute(DOWNED_ATTRIBUTE) then
			BrainDamageService:Set(character, injury.Severity - UPDATE_INTERVAL / BrainDamageConfig.RecoveryDuration)
		end
	end
end

function BrainDamageService:Get(character: Model): number
	local injury = injuries[character]
	return if injury then injury.Severity else 0
end

-- 0 cures it.
function BrainDamageService:Set(character: Model, severity: number)
	local clampedSeverity = math.clamp(severity, 0, BrainDamageConfig.MaxSeverity)
	if clampedSeverity <= 0 then
		injuries[character] = nil
	elseif injuries[character] then
		injuries[character].Severity = clampedSeverity
	else
		injuries[character] = { Severity = clampedSeverity, RecoversAt = 0 }
	end
	show(character, clampedSeverity)
end

function BrainDamageService:Hurt(character: Model, damage: number)
	if damage < BrainDamageConfig.MinDamage or not character:HasTag(Tags.Victim) or not isAlive(character) then
		return
	end
	self:Set(character, self:Get(character) + damage * BrainDamageConfig.SeverityPerDamage)
	injuries[character].RecoversAt = Workspace:GetServerTimeNow() + BrainDamageConfig.RecoveryDelay
end

function BrainDamageService:Start()
	Framework.Services.BleedOutService.Damaged:Connect(function(character: Model, amount: number)
		self:Hurt(character, amount)
	end)
	while true do
		task.wait(UPDATE_INTERVAL)
		update()
	end
end

return BrainDamageService
