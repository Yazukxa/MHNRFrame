local CollectionService = game:GetService("CollectionService")
local StarterPlayer = game:GetService("StarterPlayer")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

-- Nobody has a name or a health bar over their head: not players, dummies or the monster.
local NameTagService = {}

local function hide(character: Instance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
end

function NameTagService:Init()
	StarterPlayer.NameDisplayDistance = 0
	StarterPlayer.HealthDisplayDistance = 0
end

function NameTagService:Start()
	Framework.OnCharacterAdded(function(character: Model)
		character:WaitForChild("Humanoid")
		hide(character)
	end)
	for _, tagName in { Tags.Victim, Tags.Monster } do
		CollectionService:GetInstanceAddedSignal(tagName):Connect(hide)
		for _, character in CollectionService:GetTagged(tagName) do
			hide(character)
		end
	end
end

return NameTagService
