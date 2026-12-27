local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterAnimationConfig = Framework.Common.MonsterAnimationConfig

local SAVES_NAME = "AnimSaves"
local CLIPS_NAME = "MonsterClips"

-- Hands the rig's saved animations to clients, so they play in Studio before they are published.
local MonsterAnimationService = {}

function MonsterAnimationService:Init()
	if not RunService:IsStudio() then
		return
	end
	local rig = Workspace:FindFirstChild(MonsterAnimationConfig.RigName)
	local saves = if rig then rig:FindFirstChild(SAVES_NAME) else nil
	if not saves then
		return
	end

	local clips = Instance.new("Folder")
	clips.Name = CLIPS_NAME
	for _, child in saves:GetChildren() do
		if child:IsA("AnimationClip") then
			child:Clone().Parent = clips
		end
	end
	clips.Parent = Framework.Assets.Animations
end

return MonsterAnimationService
