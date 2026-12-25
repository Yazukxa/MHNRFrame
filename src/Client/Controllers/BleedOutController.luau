local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"

local BleedOutController = {}

-- The monster cannot help anyone, and nobody can help themselves. The server checks both too.
local function updatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local isOwn = character ~= nil and prompt:IsDescendantOf(character)
	prompt.Enabled = not isOwn and player:GetAttribute(MONSTER_ATTRIBUTE) ~= true
end

local function updateAllPrompts()
	for _, prompt in CollectionService:GetTagged(Tags.RevivePrompt) do
		updatePrompt(prompt)
	end
end

function BleedOutController:Start()
	CollectionService:GetInstanceAddedSignal(Tags.RevivePrompt):Connect(updatePrompt)
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updateAllPrompts)
	updateAllPrompts()
end

return BleedOutController
