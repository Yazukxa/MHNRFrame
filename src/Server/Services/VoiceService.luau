local VoiceChatService = game:GetService("VoiceChatService")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local VoiceConfig = Framework.Common.VoiceConfig

local DEAD_ATTRIBUTE = "IsDead"
local HEARS_SELF_ATTRIBUTE = "HearsOwnVoice"
local HEAD_TIMEOUT = 5
-- A voice goes through these in order on its way from the microphone to the speaker's head.
local NODE_CLASSES = {
	"AudioPitchShifter",
	"AudioDistortion",
	"AudioEqualizer",
	"AudioTremolo",
	"AudioReverb",
	"AudioFader",
}

type Voice = {
	Input: Instance,
	Nodes: { [string]: any },
	Emitter: any,
	Character: Model?,
	EffectsOn: { [string]: boolean },
}

-- Gives every player a voice the game can change, in place of Roblox's default one.
local VoiceService = {}

local voices: { [Player]: Voice } = {}

local function wireUp(source: Instance, target: Instance, name: string)
	local wire = Instance.new("Wire")
	wire.Name = name
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end

local function getSettings(voice: Voice): { [string]: any }
	local settings: { [string]: any } = {}
	for _, effect in VoiceConfig.Effects :: { { [string]: any } } do
		local hasAttribute = voice.Character ~= nil
			and effect.Attribute ~= nil
			and voice.Character:GetAttribute(effect.Attribute)
		if hasAttribute or voice.EffectsOn[effect.Name] then
			for key, value in effect do
				settings[key] = value
			end
		end
	end
	return settings
end

local function refresh(voice: Voice)
	local settings = getSettings(voice)
	local nodes = voice.Nodes

	nodes.AudioPitchShifter.Bypass = settings.Pitch == nil
	nodes.AudioPitchShifter.Pitch = settings.Pitch or 1

	nodes.AudioDistortion.Bypass = settings.Distortion == nil
	nodes.AudioDistortion.Level = settings.Distortion or 0

	nodes.AudioEqualizer.Bypass = not (settings.LowGain or settings.MidGain or settings.HighGain)
	nodes.AudioEqualizer.LowGain = settings.LowGain or 0
	nodes.AudioEqualizer.MidGain = settings.MidGain or 0
	nodes.AudioEqualizer.HighGain = settings.HighGain or 0

	nodes.AudioTremolo.Bypass = settings.TremoloDepth == nil
	nodes.AudioTremolo.Depth = settings.TremoloDepth or 0
	nodes.AudioTremolo.Frequency = settings.TremoloFrequency or 5

	nodes.AudioReverb.Bypass = settings.ReverbLevel == nil
	nodes.AudioReverb.WetLevel = settings.ReverbLevel or -80
	nodes.AudioReverb.DecayTime = settings.ReverbTime or 1.5

	nodes.AudioFader.Volume = settings.Volume or 1

	if voice.Emitter then
		voice.Emitter.DistanceAttenuationBounds =
			NumberRange.new(VoiceConfig.FullVolumeDistance, settings.Range or VoiceConfig.Range)
	end
end

local function onPlayerAdded(player: Player, trove: Types.Trove)
	local input = trove:Add(Instance.new("AudioDeviceInput"))
	input.Name = "Voice"
	input.Player = player

	local nodes: { [string]: any } = {}
	local previousNode: Instance = input
	for _, className in NODE_CLASSES do
		local node = Instance.new(className :: any) :: Instance
		node.Parent = input
		-- The player's own client unplugs MicrophoneWire, so they do not hear themselves.
		wireUp(previousNode, node, if previousNode == input then "MicrophoneWire" else "Wire")
		nodes[className] = node
		previousNode = node
	end
	nodes.AudioEqualizer.MidRange = VoiceConfig.MidRange

	local voice: Voice = { Input = input, Nodes = nodes, Emitter = nil, Character = nil, EffectsOn = {} }
	voices[player] = voice
	trove:Add(function()
		voices[player] = nil
	end)
	refresh(voice)
	input.Parent = player
end

local function onCharacterAdded(character: Model, player: Player, trove: Types.Trove)
	local head = character:WaitForChild("Head", HEAD_TIMEOUT)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local voice = voices[player]
	if not head or not voice or player.Character ~= character then
		return
	end

	local emitter = trove:Add(Instance.new("AudioEmitter")) :: any
	emitter.Name = "VoiceEmitter"
	emitter.DistanceAttenuationMode = (Enum :: any).DistanceAttenuationMode.InverseTapered
	wireUp(voice.Nodes.AudioFader, emitter, "Wire")
	voice.Emitter = emitter
	voice.Character = character
	trove:Add(function()
		if voice.Character == character then
			voice.Emitter = nil
			voice.Character = nil
		end
	end)

	trove:Connect(character.AttributeChanged, function()
		if voice.Character == character then
			refresh(voice)
		end
	end)
	if humanoid then
		trove:Connect(humanoid.Died, function()
			character:SetAttribute(DEAD_ATTRIBUTE, true)
		end)
	end
	refresh(voice)
	emitter.Parent = head
end

-- Turns on an effect from VoiceConfig, whatever the character is doing. Lasts through respawns until turned off.
function VoiceService:SetEffect(player: Player, effectName: string, isOn: boolean)
	if not self:HasEffect(effectName) then
		error(`"{effectName}" is not one of VoiceConfig.Effects`, 2)
	end
	local voice = voices[player]
	if voice then
		voice.EffectsOn[effectName] = isOn or nil
		refresh(voice)
	end
end

function VoiceService:HasEffect(effectName: string): boolean
	for _, effect in VoiceConfig.Effects do
		if effect.Name == effectName then
			return true
		end
	end
	return false
end

-- For testing effects alone.
function VoiceService:SetHearsSelf(player: Player, hearsSelf: boolean)
	player:SetAttribute(HEARS_SELF_ATTRIBUTE, hearsSelf or nil)
end

-- Game scripts are not allowed to change these, so they are set in the place, by Rojo or by hand.
local function checkSetting(settingName: string, expectedValue: any, problem: string)
	local wasRead, value = pcall(function()
		return (VoiceChatService :: any)[settingName]
	end)
	if wasRead and value ~= expectedValue then
		warn(`{problem}. Set VoiceChatService.{settingName} to {expectedValue} in Studio's Properties window`)
	end
end

function VoiceService:Start()
	checkSetting("UseAudioApi", (Enum :: any).AudioApiRollout.Enabled, "Voice effects will not work")
	checkSetting("EnableDefaultVoice", false, "Everyone will also be heard a second time without voice effects")
	Framework.OnPlayerAdded(onPlayerAdded)
	Framework.OnCharacterAdded(onCharacterAdded)
end

return VoiceService
