local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local AnimationHandler = Framework.Shared.AnimationHandler
local ClimbService = Framework.Server.ClimbService
local FightConfig = Framework.Common.FightConfig
local FightItemService = Framework.Server.FightItemService
local FightService = Framework.Server.FightService
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local ITEM_ATTRIBUTE = "FightItem"
local POSE_ATTRIBUTE = "ClimbPose"
local AIM_DISTANCE = 200
local HOP_ACTION, USE_ACTION, DROP_ACTION = "HopOn", "UseItem", "DropItem"
local HOP_INPUTS = { Enum.KeyCode.Q, Enum.KeyCode.ButtonY }
local USE_INPUTS = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 }
local DROP_INPUTS = { Enum.KeyCode.G, Enum.KeyCode.ButtonB }
local STRUGGLE_INPUTS = { [Enum.KeyCode.Space] = true, [Enum.KeyCode.ButtonA] = true }
local USE_VERBS = { Weapon = "Swing", Flare = "Throw", BearTrap = "Set" }
local FADE_TIME = 0.15

-- This player's part in a fight: the keys, their own animations, and the line that says what they can do.
local FightController = {}

local isHopBound, areItemActionsBound = false, false

local function isMonster(): boolean
	return Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) == true
end

local function getKeyName(keyboardName: string, gamepadName: string, touchName: string): string
	local preferredInput = UserInputService.PreferredInput
	if preferredInput == Enum.PreferredInput.Gamepad then
		return gamepadName
	elseif preferredInput == Enum.PreferredInput.Touch then
		return touchName
	end
	return keyboardName
end

local function bind(actionName: string, title: string, inputs: { any }, onPressed: () -> ())
	ContextActionService:BindAction(actionName, function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin then
			onPressed()
		end
		return Enum.ContextActionResult.Pass
	end, true, table.unpack(inputs))
	ContextActionService:SetTitle(actionName, title)
end

local function updatePrompts()
	local character = Players.LocalPlayer.Character
	local canPickUp = not isMonster() and not (character and character:GetAttribute(ITEM_ATTRIBUTE))
	for _, prompt in CollectionService:GetTagged(Tags.ItemPrompt) do
		if prompt:IsA("ProximityPrompt") then
			prompt.Enabled = canPickUp
		end
	end
end

-- From the character towards whatever is under the mouse, or in the middle of the screen without one.
local function getAim(character: Model): Vector3?
	local camera = Workspace.CurrentCamera
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not camera or not rootPart or not rootPart:IsA("BasePart") then
		return nil
	end
	local origin, look = camera.CFrame.Position, camera.CFrame.LookVector
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		origin, look = ray.Origin, ray.Direction
	end
	-- Nothing between the camera and the character counts.
	origin += look * math.max((rootPart.Position - origin):Dot(look), 0)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(origin, look * AIM_DISTANCE, raycastParams)
	local target = if hit then hit.Position else origin + look * AIM_DISTANCE
	local offset = target - rootPart.Position
	return if offset.Magnitude > 1 then offset.Unit else look
end

-- In third person the body may be facing anywhere.
local function faceAim(character: Model, aim: Vector3)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = if humanoid then humanoid.RootPart else nil
	local flatAim = aim * Vector3.new(1, 0, 1)
	if humanoid and rootPart and humanoid.AutoRotate and flatAim.Magnitude > 0.1 then
		rootPart.CFrame = CFrame.lookAlong(rootPart.Position, flatAim)
	end
end

local function useItem()
	local character = Players.LocalPlayer.Character
	local aim = if character then getAim(character) else nil
	if character and aim then
		faceAim(character, aim)
	end
	FightItemService.UseRequested:Fire(aim)
end

-- The monster uses the same keys for other things.
local function updateBindings()
	local character = Players.LocalPlayer.Character
	local itemKind = if character then character:GetAttribute(ITEM_ATTRIBUTE) :: string? else nil
	local isSurvivor = not isMonster()
	if isSurvivor ~= isHopBound then
		isHopBound = isSurvivor
		if isSurvivor then
			bind(HOP_ACTION, "Hop on", HOP_INPUTS, function()
				ClimbService.HopRequested:Fire()
			end)
		else
			ContextActionService:UnbindAction(HOP_ACTION)
		end
	end

	local hasItem = isSurvivor and itemKind ~= nil
	if hasItem ~= areItemActionsBound then
		areItemActionsBound = hasItem
		if hasItem then
			bind(USE_ACTION, "Use", USE_INPUTS, useItem)
			bind(DROP_ACTION, "Drop", DROP_INPUTS, function()
				FightItemService.DropRequested:Fire()
			end)
		else
			ContextActionService:UnbindAction(USE_ACTION)
			ContextActionService:UnbindAction(DROP_ACTION)
		end
	end
	updatePrompts()
end

-- Whether mashing does anything right now.
local function canStruggle(character: Model): boolean
	if isMonster() then
		return character:GetAttribute("RiderCount") ~= nil
	end
	local holdMode = character:GetAttribute("HeldMode")
	return character:GetAttribute("IsClimbing") == true or holdMode == "Carry" or holdMode == "Drag"
end

local function struggle()
	local character = Players.LocalPlayer.Character
	if character and canStruggle(character) then
		FightService.Struggled:Fire()
	end
end

local function isNearMonster(character: Model): boolean
	local position = character:GetPivot().Position
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		if monster:IsA("Model") and (monster:GetPivot().Position - position).Magnitude <= FightConfig.Climb.Reach then
			return true
		end
	end
	return false
end

-- What to press, and how it is going from 0 to 1 when that can be shown.
local function getHint(character: Model): (string?, number?)
	local struggleKey = getKeyName("SPACE", "A", "JUMP")
	if isMonster() then
		return if character:GetAttribute("RiderCount") and not character:GetAttribute("IsStunned")
			then `Mash {struggleKey} to shake them off`
			else nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("IsBleedingOut") then
		return nil
	end
	local hopKey = getKeyName("Q", "Y", "HOP ON")
	if character:GetAttribute("IsClimbing") then
		return `Mash {struggleKey} to hold on, {hopKey} to let go`, character:GetAttribute("ClimbGrip") :: number?
	end
	if canStruggle(character) then
		return `Mash {struggleKey} to break free`, (character:GetAttribute("StruggleProgress") or 0) :: number
	end
	if character:GetAttribute("IsRagdolled") or character:GetAttribute("HeldMode") then
		return nil
	end
	if isNearMonster(character) then
		return `{hopKey} to hop on`
	end
	local itemKind = character:GetAttribute(ITEM_ATTRIBUTE) :: string?
	if itemKind then
		local useKey, dropKey = getKeyName("CLICK", "RT", "USE"), getKeyName("G", "B", "DROP")
		return `{USE_VERBS[itemKind]}: {useKey}   Drop: {dropKey}`
	end
	return nil
end

local function createHint(): (TextLabel, Frame, Frame)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FightHint"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0.86, 0)
	label.Size = UDim2.fromOffset(420, 24)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 17
	label.TextColor3 = Color3.fromRGB(225, 220, 212)
	label.TextStrokeTransparency = 0.6
	label.Parent = screenGui

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0.86, 6)
	bar.Size = UDim2.fromOffset(220, 4)
	bar.BackgroundColor3 = Color3.fromRGB(20, 18, 18)
	bar.BackgroundTransparency = 0.4
	bar.BorderSizePixel = 0
	bar.Parent = screenGui
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(225, 220, 212)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	return label, bar, fill
end

local function onAnimated(animationName: string)
	local character = Players.LocalPlayer.Character
	local animation = Framework.Shared.PublishedAnimation.Get(animationName)
	if character and animation then
		AnimationHandler.Play(character, animation, {
			Looped = false,
			FadeTime = FADE_TIME,
			Priority = Enum.AnimationPriority.Action2,
		})
	end
end

local function onCharacterAdded(character: Model, _, trove: Types.Trove)
	local pose: Animation? = nil
	trove:Connect(character:GetAttributeChangedSignal(POSE_ATTRIBUTE), function()
		if pose then
			AnimationHandler.Stop(character, pose, FADE_TIME)
		end
		local poseName = character:GetAttribute(POSE_ATTRIBUTE) :: string?
		pose = if poseName then Framework.Shared.PublishedAnimation.Get(poseName) else nil
		if pose then
			AnimationHandler.Play(character, pose, {
				Looped = true,
				FadeTime = FADE_TIME,
				Priority = Enum.AnimationPriority.Action,
			})
		end
	end)
	trove:Connect(character:GetAttributeChangedSignal(ITEM_ATTRIBUTE), updateBindings)
	updateBindings()
end

function FightController:Start()
	FightService.Animated:Connect(onAnimated)
	Framework.OnCharacterAdded(onCharacterAdded)
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updateBindings)
	CollectionService:GetInstanceAddedSignal(Tags.ItemPrompt):Connect(updatePrompts)
	updateBindings()

	-- A key held down asks to jump over and over, so only a touch screen's button goes by that.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if STRUGGLE_INPUTS[input.KeyCode] and not UserInputService:GetFocusedTextBox() then
			struggle()
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			struggle()
		end
	end)

	local label, bar, fill = createHint()
	RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local hint: string?, progress: number? = nil, nil
		if character then
			hint, progress = getHint(character)
		end
		label.Visible = hint ~= nil
		label.Text = hint or ""
		bar.Visible = progress ~= nil
		fill.Size = UDim2.fromScale(math.clamp(progress or 0, 0, 1), 1)
	end)
end

return FightController
