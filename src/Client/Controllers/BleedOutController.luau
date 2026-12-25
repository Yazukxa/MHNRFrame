local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

local PROMPT_TAGS = { Tags.RevivePrompt, Tags.RescuePrompt }
local MONSTER_ATTRIBUTE = "IsMonster"
local PINNED_ATTRIBUTE = "IsPinned"

local BleedOutController = {}

-- The monster cannot help anyone, and nobody can help themselves. Someone pinned has to be pulled free
-- before their bleeding is stopped. The server checks all of it too.
local function updatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local isOwn = character ~= nil and prompt:IsDescendantOf(character)
	local patient = prompt:FindFirstAncestorOfClass("Model")
	local isTooSoon = prompt:HasTag(Tags.RevivePrompt)
		and patient ~= nil
		and patient:GetAttribute(PINNED_ATTRIBUTE) == true
	prompt.Enabled = not isOwn and not isTooSoon and player:GetAttribute(MONSTER_ATTRIBUTE) ~= true
end

local function updateAllPrompts()
	for _, tagName in PROMPT_TAGS do
		for _, prompt in CollectionService:GetTagged(tagName) do
			updatePrompt(prompt)
		end
	end
end

function BleedOutController:Start()
	CollectionService:GetInstanceAddedSignal(Tags.RevivePrompt):Connect(updatePrompt)
	-- Going up on a wall or coming off it changes whether their bleeding can be stopped.
	for _, signal in
		{
			CollectionService:GetInstanceAddedSignal(Tags.RescuePrompt),
			CollectionService:GetInstanceRemovedSignal(Tags.RescuePrompt),
		}
	do
		signal:Connect(function()
			task.defer(updateAllPrompts)
		end)
	end
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updateAllPrompts)
	updateAllPrompts()
end

return BleedOutController
