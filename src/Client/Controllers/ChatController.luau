local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local ChatConfig = Framework.Common.ChatConfig

-- Takes the text chat off this player's screen. Voice chat and the admin console do not use any of it.
local ChatController = {}

local CONFIGURATION_NAMES = {
	"ChatWindowConfiguration",
	"ChatInputBarConfiguration",
	"ChannelTabsConfiguration",
	"BubbleChatConfiguration",
}

function ChatController:Start()
	if ChatConfig.IsVisible then
		return
	end
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
	for _, className in CONFIGURATION_NAMES do
		task.spawn(function()
			local configuration = TextChatService:WaitForChild(className, 30) :: any
			if configuration then
				configuration.Enabled = false
			end
		end)
	end
end

return ChatController
