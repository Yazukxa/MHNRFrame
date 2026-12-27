local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local Framework = require(script:FindFirstAncestor("MainModule"))

local VoiceConfig = Framework.Common.VoiceConfig
local VoiceService = Framework.Server.VoiceService

local HEARS_SELF_ATTRIBUTE = "HearsOwnVoice"
local MIMICKING_ATTRIBUTE = "IsMimicking"
local MONSTER_ATTRIBUTE = "IsMonster"
local MIMIC_INPUTS = { Enum.KeyCode.X }
local HIGHER_INPUTS = { Enum.KeyCode.Equals }
local LOWER_INPUTS = { Enum.KeyCode.Minus }

-- Keeps players from hearing their own voice come back at them, and gives the monster its mimicry keys.
local VoiceController = {}

local function bind(actionName: string, inputs: { Enum.KeyCode }, onPressed: () -> ())
	ContextActionService:BindAction(actionName, function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin then
			onPressed()
		end
		return Enum.ContextActionResult.Pass
	end, true, table.unpack(inputs))
	ContextActionService:SetTitle(actionName, actionName)
end

local function onMonsterChanged()
	if not Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) then
		for _, actionName in { "Mimic", "Higher", "Lower" } do
			ContextActionService:UnbindAction(actionName)
		end
		return
	end
	bind("Mimic", MIMIC_INPUTS, function()
		VoiceService.MimicRequested:Fire()
	end)
	bind("Higher", HIGHER_INPUTS, function()
		VoiceService.MimicPitchRequested:Fire(1)
	end)
	bind("Lower", LOWER_INPUTS, function()
		VoiceService.MimicPitchRequested:Fire(-1)
	end)
end

function VoiceController:Start()
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(onMonsterChanged)
	onMonsterChanged()

	local input = player:WaitForChild("Voice", math.huge) :: Instance
	local firstNode = input:WaitForChild("AudioPitchShifter", math.huge) :: Instance
	local wire = firstNode:WaitForChild("MicrophoneWire", math.huge) :: any

	local function refresh()
		local hearsSelf = player:GetAttribute(HEARS_SELF_ATTRIBUTE)
			or (player:GetAttribute(MIMICKING_ATTRIBUTE) and VoiceConfig.Mimic.HearsSelf)
		wire.SourceInstance = if hearsSelf then input else nil
	end
	for _, attributeName in { HEARS_SELF_ATTRIBUTE, MIMICKING_ATTRIBUTE } do
		player:GetAttributeChangedSignal(attributeName):Connect(refresh)
	end
	refresh()
end

return VoiceController
