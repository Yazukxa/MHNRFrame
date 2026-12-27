local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local HidingConfig = Framework.Common.HidingConfig
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local BREATH_ATTRIBUTE = "IsHoldingBreath"
local LEAVE_ACTION, BREATH_ACTION = "LeaveHiding", "HoldBreath"
local LEAVE_INPUTS = { Enum.KeyCode.R, Enum.KeyCode.ButtonR1 }
local BREATH_INPUTS = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA }
local SURVIVOR_KEYS = { Keyboard = Enum.KeyCode.R, Gamepad = Enum.KeyCode.ButtonR1 }
local MONSTER_KEYS = { Keyboard = Enum.KeyCode.F, Gamepad = Enum.KeyCode.DPadUp }
local EDGE_WIDTH = 0.22

-- What it is like inside a hiding place: a view through slats, and a breath to hold.
local HidingController = {}

local hideTrove: Types.Trove? = nil

local function isMonster(): boolean
	return Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) == true
end

local function updatePrompts()
	for _, prompt in CollectionService:GetTagged(Tags.HidePrompt) do
		if prompt:IsA("ProximityPrompt") then
			local keys = if isMonster() then MONSTER_KEYS else SURVIVOR_KEYS
			prompt.ActionText = if isMonster() then "Search" else "Hide"
			prompt.KeyboardKeyCode = keys.Keyboard
			prompt.GamepadKeyCode = keys.Gamepad
			prompt.HoldDuration = if isMonster() then HidingConfig.SearchHoldTime else 0
			prompt.Enabled = hideTrove == nil
		end
	end
end

local function createBar(parent: Instance, position: UDim2, size: UDim2, transparency: number)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.new()
	bar.BackgroundTransparency = transparency
	bar.BorderSizePixel = 0
	bar.Position = position
	bar.Size = size
	bar.Parent = parent
end

local function getHint(): string
	local preferredInput = UserInputService.PreferredInput
	if preferredInput == Enum.PreferredInput.Gamepad then
		return "Hold A to hold your breath    RB to get out"
	elseif preferredInput == Enum.PreferredInput.Touch then
		return "Hold Breath to stay quiet    Get out to leave"
	end
	return "Hold Space to hold your breath    R to get out"
end

local function showSlats(character: Model, trove: Types.Trove)
	local screenGui = trove:Add(Instance.new("ScreenGui"))
	screenGui.Name = "Hiding"
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = -3
	local count = HidingConfig.SlatCount
	for index = 0, count - 1 do
		createBar(
			screenGui,
			UDim2.fromScale(0, index / count),
			UDim2.fromScale(1, 0.62 / count),
			HidingConfig.SlatDarkness
		)
	end
	createBar(screenGui, UDim2.fromScale(0, 0), UDim2.fromScale(EDGE_WIDTH, 1), 0)
	createBar(screenGui, UDim2.fromScale(1 - EDGE_WIDTH, 0), UDim2.fromScale(EDGE_WIDTH, 1), 0)

	local hint = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 0.94)
	hint.Size = UDim2.fromScale(0.55, 0.04)
	hint.Font = Enum.Font.Gotham
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(190, 190, 185)
	hint.TextStrokeTransparency = 0.5
	hint.Text = getHint()
	hint.Parent = screenGui
	trove:Connect(character:GetAttributeChangedSignal(BREATH_ATTRIBUTE), function()
		hint.TextTransparency = if character:GetAttribute(BREATH_ATTRIBUTE) then 0.7 else 0
	end)
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function faceOut(character: Model)
	local camera = Workspace.CurrentCamera
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if camera and rootPart and rootPart:IsA("BasePart") then
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + rootPart.CFrame.LookVector)
	end
end

-- The slats stand in for the front of it, which would fill the whole view this close.
local function seeThrough(spot: Model, trove: Types.Trove)
	for _, descendant in spot:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = 1
			trove:Add(function()
				descendant.LocalTransparencyModifier = 0
			end)
		end
	end
end

local function bindKeys(trove: Types.Trove)
	local HidingService = Framework.Server.HidingService
	-- Sinking them keeps the character from jumping in there.
	ContextActionService:BindActionAtPriority(LEAVE_ACTION, function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin then
			HidingService.LeaveRequested:Fire()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.ContextActionPriority.High.Value, table.unpack(LEAVE_INPUTS))
	ContextActionService:SetTitle(LEAVE_ACTION, "Get out")
	ContextActionService:BindActionAtPriority(BREATH_ACTION, function(_, inputState: Enum.UserInputState)
		if inputState ~= Enum.UserInputState.Change then
			HidingService.BreathRequested:Fire(inputState == Enum.UserInputState.Begin)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.ContextActionPriority.High.Value, table.unpack(BREATH_INPUTS))
	ContextActionService:SetTitle(BREATH_ACTION, "Breath")
	trove:Add(function()
		ContextActionService:UnbindAction(LEAVE_ACTION)
		ContextActionService:UnbindAction(BREATH_ACTION)
	end)
end

local function onHid(spot: Model?)
	local previousTrove = hideTrove
	hideTrove = nil
	if previousTrove then
		previousTrove:Clean()
	end
	local character = Players.LocalPlayer.Character
	if spot and character then
		local trove = Framework.Trove.new()
		hideTrove = trove
		showSlats(character, trove)
		faceOut(character)
		seeThrough(spot, trove)
		bindKeys(trove)
	end
	updatePrompts()
end

function HidingController:Start()
	Framework.Server.HidingService.Hid:Connect(onHid)
	CollectionService:GetInstanceAddedSignal(Tags.HidePrompt):Connect(updatePrompts)
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updatePrompts)
	Framework.OnCharacterAdded(function(_, player: Player, trove: Types.Trove)
		if player == Players.LocalPlayer then
			trove:Add(function()
				onHid(nil)
			end)
		end
	end)
	updatePrompts()
end

return HidingController
