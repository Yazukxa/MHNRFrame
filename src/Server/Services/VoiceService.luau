local VoiceChatService = game:GetService("VoiceChatService")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local VoiceConfig = Framework.Common.VoiceConfig

local DEAD_ATTRIBUTE = "IsDead"
local HEARS_SELF_ATTRIBUTE = "HearsOwnVoice"
local MONSTER_ATTRIBUTE = "IsMonster"
local MIMICKING_ATTRIBUTE = "IsMimicking"
local SCRAMBLE_ATTRIBUTE = "Scramble"
local MIMIC_PITCH_ATTRIBUTE = "MimicPitch"
local HEAD_TIMEOUT = 5
-- As far as AudioPitchShifter goes.
local MIN_PITCH = 0.5
local MAX_PITCH = 2
-- A voice goes through these in order on its way from the microphone to the speaker's head.
local NODES: { { Class: string, Name: string? } } = {
	{ Class = "AudioPitchShifter" },
	{ Class = "AudioDistortion" },
	{ Class = "AudioEqualizer" },
	{ Class = "AudioTremolo" },
	-- Clients work these three themselves, in VoiceScrambleController.
	{ Class = "AudioPitchShifter", Name = "SlurPitchShifter" },
	{ Class = "AudioEcho", Name = "StutterEcho" },
	{ Class = "AudioFader", Name = "DropoutFader" },
	{ Class = "AudioReverb" },
	{ Class = "AudioEcho" }, -- only ever a delay: the original is silenced and it repeats once
	{ Class = "AudioFader" },
}

type Voice = {
	Input: Instance,
	Nodes: { [string]: any },
	Emitter: any,
	Character: Model?,
	EffectsOn: { [string]: boolean },
	MimicPitch: number?, -- nil while not mimicking
}

-- Gives every player a voice the game can change, in place of Roblox's default one.
local VoiceService = {
	Client = {
		MimicRequested = Framework.RemoteSignal(),
		MimicPitchRequested = Framework.RemoteSignal(), -- 1 for higher, -1 for lower
	},
}

local voices: { [Player]: Voice } = {}

local function wireUp(source: Instance, target: Instance, name: string)
	local wire = Instance.new("Wire")
	wire.Name = name
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end

local function isEffectOn(voice: Voice, effect: { [string]: any }): boolean
	if voice.MimicPitch and effect.IsOffInMimicry then
		return false
	end
	if effect.IsAlwaysOn or voice.EffectsOn[effect.Name] then
		return true
	end
	local hasAttribute = voice.Character ~= nil
		and effect.Attribute ~= nil
		and voice.Character:GetAttribute(effect.Attribute)
	return if hasAttribute then true else false
end

local function getSettings(voice: Voice): { [string]: any }
	local activeEffects: { { [string]: any } } = {}
	local replacedNames: { [string]: boolean } = {}
	for _, effect in VoiceConfig.Effects :: { { [string]: any } } do
		if isEffectOn(voice, effect) then
			table.insert(activeEffects, effect)
			if effect.Replaces then
				replacedNames[effect.Replaces] = true
			end
		end
	end

	local settings: { [string]: any } = {}
	local pitch = voice.MimicPitch or 1
	for _, effect in activeEffects do
		if replacedNames[effect.Name] then
			continue
		end
		pitch *= effect.Pitch or 1
		for key, value in effect do
			settings[key] = value
		end
		if effect.Scramble then
			local amount = if voice.Character and effect.Attribute
				then voice.Character:GetAttribute(effect.Attribute)
				else nil
			settings.Scramble = effect.Scramble * (if typeof(amount) == "number" then amount else 1)
		end
	end
	settings.Pitch = if pitch ~= 1 then math.clamp(pitch, MIN_PITCH, MAX_PITCH) else nil
	if voice.MimicPitch and VoiceConfig.Mimic.Delay > 0 then
		settings.Delay = VoiceConfig.Mimic.Delay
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

	nodes.AudioEcho.Bypass = settings.Delay == nil
	nodes.AudioEcho.DelayTime = settings.Delay or 1

	voice.Input:SetAttribute(SCRAMBLE_ATTRIBUTE, settings.Scramble)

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
	for _, nodeInfo in NODES do
		local node = Instance.new(nodeInfo.Class :: any) :: Instance
		node.Name = nodeInfo.Name or nodeInfo.Class
		node.Parent = input
		-- The player's own client unplugs MicrophoneWire, so they do not hear themselves.
		wireUp(previousNode, node, if previousNode == input then "MicrophoneWire" else "Wire")
		nodes[node.Name] = node
		previousNode = node
	end
	nodes.AudioEqualizer.MidRange = VoiceConfig.MidRange
	nodes.SlurPitchShifter.Bypass = true
	nodes.StutterEcho.Bypass = true
	nodes.AudioEcho.DryLevel = -80
	nodes.AudioEcho.WetLevel = 0
	nodes.AudioEcho.Feedback = 0

	local voice: Voice = { Input = input, Nodes = nodes, Emitter = nil, Character = nil, EffectsOn = {} }
	voices[player] = voice
	trove:Add(function()
		voices[player] = nil
	end)
	refresh(voice)
	input.Parent = player
	trove:Connect(player:GetAttributeChangedSignal(MONSTER_ATTRIBUTE), function()
		VoiceService:SetMimicking(player, false)
	end)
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

-- Only the monster can.
function VoiceService:SetMimicking(player: Player, isMimicking: boolean): boolean
	local voice = voices[player]
	if not voice or (isMimicking and not player:GetAttribute(MONSTER_ATTRIBUTE)) then
		return false
	end
	-- The pitch stays on the player, so it is where they left it next time.
	local pitch = (player:GetAttribute(MIMIC_PITCH_ATTRIBUTE) or VoiceConfig.Mimic.StartPitch) :: number
	voice.MimicPitch = if isMimicking then pitch else nil
	player:SetAttribute(MIMIC_PITCH_ATTRIBUTE, pitch)
	player:SetAttribute(MIMICKING_ATTRIBUTE, isMimicking or nil)
	refresh(voice)
	return true
end

function VoiceService:SetMimicPitch(player: Player, pitch: number)
	local voice = voices[player]
	if not voice or not voice.MimicPitch then
		return
	end
	local mimic = VoiceConfig.Mimic
	-- Rounded, so stepping down as often as up lands on exactly the same pitch.
	voice.MimicPitch = math.round(math.clamp(pitch, mimic.MinPitch, mimic.MaxPitch) * 100) / 100
	player:SetAttribute(MIMIC_PITCH_ATTRIBUTE, voice.MimicPitch)
	refresh(voice)
end

local function onMimicRequested(player: Player)
	VoiceService:SetMimicking(player, not player:GetAttribute(MIMICKING_ATTRIBUTE))
end

local function onMimicPitchRequested(player: Player, direction: any)
	local voice = voices[player]
	if voice and voice.MimicPitch and (direction == 1 or direction == -1) then
		VoiceService:SetMimicPitch(player, voice.MimicPitch + direction * VoiceConfig.Mimic.PitchStep)
	end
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
	self.Client.MimicRequested:Connect(onMimicRequested)
	self.Client.MimicPitchRequested:Connect(onMimicPitchRequested)
	Framework.OnPlayerAdded(onPlayerAdded)
	Framework.OnCharacterAdded(onCharacterAdded)
end

return VoiceService
