local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local DoorService = Framework.Server.DoorService
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local SURVIVOR_KEYS = { Keyboard = Enum.KeyCode.E, Gamepad = Enum.KeyCode.ButtonX }
local MONSTER_KEYS = { Keyboard = Enum.KeyCode.F, Gamepad = Enum.KeyCode.DPadUp } -- E is Carry

-- Swings the doors on this screen, and shows the prompts that fit who this player is.
local DoorController = {}

local swings: { [Model]: CFrameValue } = {}

local function onSwung(door: Model?, pivot: CFrame, duration: number)
	-- Too far away to be loaded here.
	if not door or not door.Parent then
		return
	end
	local leaf = door:FindFirstChild("Leaf")
	if leaf and leaf:IsA("BasePart") then
		leaf.CanCollide = false
	end
	local previousSwing = swings[door]
	if previousSwing then
		previousSwing:Destroy()
	end
	local value = Instance.new("CFrameValue")
	swings[door] = value
	value.Value = door:GetPivot()
	value.Changed:Connect(function(cframe: CFrame)
		door:PivotTo(cframe)
	end)
	local tween = TweenService:Create(
		value,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = pivot }
	)
	tween.Completed:Connect(function()
		if swings[door] == value then
			swings[door] = nil
		end
		value:Destroy()
	end)
	tween:Play()
end

local function updatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local isMonster = Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) == true
	local keys = if isMonster then MONSTER_KEYS else SURVIVOR_KEYS
	prompt.KeyboardKeyCode = keys.Keyboard
	prompt.GamepadKeyCode = keys.Gamepad
	if prompt:HasTag(Tags.PushPrompt) then
		prompt.Enabled = not isMonster
	end
end

local function updatePrompts()
	for _, tagName in { Tags.DoorPrompt, Tags.PushPrompt } do
		for _, prompt in CollectionService:GetTagged(tagName) do
			updatePrompt(prompt)
		end
	end
end

function DoorController:Start()
	DoorService.Swung:Connect(onSwung)
	for _, tagName in { Tags.DoorPrompt, Tags.PushPrompt } do
		CollectionService:GetInstanceAddedSignal(tagName):Connect(updatePrompt)
	end
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updatePrompts)
	updatePrompts()
end

return DoorController
