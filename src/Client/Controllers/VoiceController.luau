local Players = game:GetService("Players")

local HEARS_SELF_ATTRIBUTE = "HearsOwnVoice"

-- Keeps players from hearing their own voice come back at them.
local VoiceController = {}

function VoiceController:Start()
	local player = Players.LocalPlayer
	local input = player:WaitForChild("Voice", math.huge) :: Instance
	local firstNode = input:WaitForChild("AudioPitchShifter", math.huge) :: Instance
	local wire = firstNode:WaitForChild("MicrophoneWire", math.huge) :: any

	local function refresh()
		wire.SourceInstance = if player:GetAttribute(HEARS_SELF_ATTRIBUTE) then input else nil
	end
	player:GetAttributeChangedSignal(HEARS_SELF_ATTRIBUTE):Connect(refresh)
	refresh()
end

return VoiceController
