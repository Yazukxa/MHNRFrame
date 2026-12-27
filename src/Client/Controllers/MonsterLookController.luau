local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterLookConfig = Framework.Common.MonsterLookConfig
local Tags = Framework.Common.Tags

type Look = {
	Highlight: Highlight,
	Eyes: { BasePart },
	TwitchAt: number,
	TwitchSide: number,
	NeckBefore: CFrame?, -- the neck without the twitch, and with it
	NeckAfter: CFrame?,
}

-- Darkens the monster, gives it eyes, and makes its head twitch. Never on its own screen, where it looks out of that
-- head.
local MonsterLookController = {}

local random = Random.new()
local looks: { [Model]: Look } = {}

local function pickTwitchTime(now: number): number
	local interval = MonsterLookConfig.TwitchInterval
	return now + random:NextNumber(interval.Min, interval.Max)
end

local function getHead(monster: Model): BasePart?
	local head = monster:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

local function createLook(monster: Model, head: BasePart): Look
	local highlight = Instance.new("Highlight")
	highlight.Name = "MonsterDarkness"
	highlight.Adornee = monster
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded -- never through walls
	highlight.FillColor = MonsterLookConfig.DarknessColor
	highlight.FillTransparency = 1 - MonsterLookConfig.Darkness
	highlight.OutlineTransparency = 1
	highlight.Parent = Workspace
	return {
		Highlight = highlight,
		Eyes = Framework.Modules.MonsterEyes.Create(head, Workspace),
		TwitchAt = pickTwitchTime(os.clock()),
		TwitchSide = 1,
	}
end

local function removeLook(monster: Model)
	local look = looks[monster]
	if look then
		looks[monster] = nil
		look.Highlight:Destroy()
		for _, eye in look.Eyes do
			eye:Destroy()
		end
	end
end

local function updateLooks()
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local isOther = monster:IsA("Model") and monster ~= Players.LocalPlayer.Character
		local head = if isOther and monster:IsDescendantOf(Workspace) then getHead(monster) else nil
		if not head then
			continue
		end
		local look = looks[monster] or createLook(monster, head)
		looks[monster] = look
		Framework.Modules.MonsterEyes.Place(look.Eyes, head)
		local humanoid = monster:FindFirstChildOfClass("Humanoid")
		local isShut = monster:GetAttribute("IsSilent") or not humanoid or humanoid.Health <= 0
		for _, eye in look.Eyes do
			eye.Transparency = if isShut then 1 else 0
		end
	end
	for monster in table.clone(looks) do
		if not monster:HasTag(Tags.Monster) or not monster:IsDescendantOf(Workspace) or not getHead(monster) then
			removeLook(monster)
		end
	end
end

-- An animation sets the neck again every frame. When none does, last frame's twitch is still in it.
local function getUntwisted(look: Look, neck: Motor6D): CFrame
	local before, after = look.NeckBefore, look.NeckAfter
	return if before and after and neck.Transform:FuzzyEq(after, 1e-4) then before else neck.Transform
end

local function twitch()
	local now = os.clock()
	for monster, look in looks do
		local torso = monster:FindFirstChild("Torso")
		local neck = if torso then torso:FindFirstChild("Neck") else nil
		if now < look.TwitchAt or not neck or not neck:IsA("Motor6D") then
			continue
		end
		local progress = (now - look.TwitchAt) / MonsterLookConfig.TwitchTime
		local transform = getUntwisted(look, neck)
		if progress >= 1 then
			neck.Transform = transform
			look.NeckBefore, look.NeckAfter = nil, nil
			look.TwitchSide = if random:NextNumber() < 0.5 then -1 else 1
			look.TwitchAt = if random:NextNumber() < MonsterLookConfig.TwitchRepeatChance
				then now + 0.08
				else pickTwitchTime(now)
			continue
		end
		-- Snaps over at once, and comes back slower. An R6 neck turns sideways round its own Y axis.
		local bend = if progress < 0.2 then progress / 0.2 else 1 - (progress - 0.2) / 0.8
		local twisted = transform * CFrame.Angles(0, math.rad(MonsterLookConfig.TwitchAngle) * look.TwitchSide * bend, 0)
		look.NeckBefore, look.NeckAfter = transform, twisted
		neck.Transform = twisted
	end
end

function MonsterLookController:Start()
	if not MonsterLookConfig.IsEnabled then
		return
	end
	RunService:BindToRenderStep("MonsterLook", Enum.RenderPriority.Last.Value, updateLooks)
	-- Animations have set the joints by now, and physics has not run yet.
	RunService.PreSimulation:Connect(twitch)
end

return MonsterLookController
