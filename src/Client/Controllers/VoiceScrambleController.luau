local RunService = game:GetService("RunService")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local VoiceConfig = Framework.Common.VoiceConfig

local SCRAMBLE_ATTRIBUTE = "Scramble"
local SILENT_LEVEL = -80

type Scramble = {
	Input: Instance,
	Slur: any,
	Stutter: any,
	Dropout: any,
	Seed: number,
	StutterEndsAt: number,
	DropoutEndsAt: number,
}

-- Breaks up the voices of players with head trauma. It never stops changing, so each client does it to
-- what it hears rather than the server sending every change.
local VoiceScrambleController = {}

local scrambles: { [Instance]: Scramble } = {}

local function stop(scramble: Scramble)
	scrambles[scramble.Input] = nil
	scramble.Slur.Bypass = true
	scramble.Stutter.Bypass = true
	scramble.Dropout.Volume = 1
end

local function start(scramble: Scramble)
	scrambles[scramble.Input] = scramble
	scramble.Slur.Bypass = false
	scramble.Stutter.DelayTime = VoiceConfig.Scramble.StutterInterval
	scramble.Stutter.Feedback = VoiceConfig.Scramble.StutterFeedback
	scramble.Stutter.WetLevel = SILENT_LEVEL
	scramble.Stutter.Bypass = false
end

-- When a burst that comes this often on average is over, if one starts now.
local function rollBurst(endsAt: number, now: number, perSecond: number, length: NumberRange, deltaTime: number): number
	if now < endsAt or math.random() >= perSecond * deltaTime then
		return endsAt
	end
	return now + length.Min + math.random() * (length.Max - length.Min)
end

local function update(scramble: Scramble, now: number, deltaTime: number)
	local config = VoiceConfig.Scramble
	local severity = math.clamp((scramble.Input:GetAttribute(SCRAMBLE_ATTRIBUTE) or 0) :: number, 0, 1)
	local wobble = math.clamp(math.noise(now * config.WobbleSpeed, scramble.Seed) * 2, -1, 1)
	scramble.Slur.Pitch = 1 - severity * config.PitchDrop + wobble * severity * config.PitchWobble

	scramble.StutterEndsAt =
		rollBurst(scramble.StutterEndsAt, now, severity * config.StuttersPerSecond, config.StutterLength, deltaTime)
	scramble.Stutter.WetLevel = if now < scramble.StutterEndsAt then 0 else SILENT_LEVEL

	scramble.DropoutEndsAt =
		rollBurst(scramble.DropoutEndsAt, now, severity * config.DropoutsPerSecond, config.DropoutLength, deltaTime)
	scramble.Dropout.Volume = if now < scramble.DropoutEndsAt then 0 else 1
end

local function onPlayerAdded(player: Player, trove: Types.Trove)
	local input = player:WaitForChild("Voice", math.huge) :: Instance
	local scramble: Scramble = {
		Input = input,
		Slur = input:WaitForChild("SlurPitchShifter", math.huge),
		Stutter = input:WaitForChild("StutterEcho", math.huge),
		Dropout = input:WaitForChild("DropoutFader", math.huge),
		Seed = math.random() * 1000,
		StutterEndsAt = 0,
		DropoutEndsAt = 0,
	}
	local function refresh()
		local isScrambled = input:GetAttribute(SCRAMBLE_ATTRIBUTE) ~= nil
		if isScrambled and not scrambles[input] then
			start(scramble)
		elseif not isScrambled and scrambles[input] then
			stop(scramble)
		end
	end
	trove:Connect(input:GetAttributeChangedSignal(SCRAMBLE_ATTRIBUTE), refresh)
	trove:Add(function()
		scrambles[input] = nil
	end)
	refresh()
end

function VoiceScrambleController:Start()
	Framework.OnPlayerAdded(onPlayerAdded)
	RunService.Heartbeat:Connect(function(deltaTime: number)
		local now = os.clock()
		for _, scramble in scrambles do
			update(scramble, now, deltaTime)
		end
	end)
end

return VoiceScrambleController
