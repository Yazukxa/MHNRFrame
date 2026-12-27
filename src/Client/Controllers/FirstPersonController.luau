local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local CameraConfig = Framework.Common.CameraConfig

local RENDER_STEP_NAME = "FirstPersonBody"
local MONSTER_ATTRIBUTE = "IsMonster"
local ITEM_ATTRIBUTE = "FightItem"
local PUSHING_ATTRIBUTE = "IsPushing"
local HIDING_ATTRIBUTE = "IsHiding"
-- While any of these is true the body is not upright, so the camera goes where the head goes.
local LOOSE_ATTRIBUTES = { "IsRagdolled", "IsClimbing", "IsPinned" }
local ITEM_MOVES = { "WeaponSwing", "ItemThrow", "TrapPlace" }
local NORMAL_ZOOM = NumberRange.new(0.5, 128)
local ZOOM_OUT_TIME = 0.2
local ROBLOX_EYE_HEIGHT = Vector3.new(0, 1.5, 0) -- above the root of an R6 character, whatever its size

-- Puts whoever is in first person behind their own eyes, whatever happens to them, and shows them their own body.
-- Keeps the camera of everyone else behind them. CameraConfig decides who is which.
local FirstPersonController = {}

local armRaise = 0 -- from 0, hanging, to 1
local isTurningForPush = false
local eyeOffset: Vector3? = nil -- from the root, smoothed
local wasFirstPerson: boolean? = nil

local function isFirstPerson(): boolean
	local player = Players.LocalPlayer
	if player:GetAttribute(MONSTER_ATTRIBUTE) then
		return CameraConfig.IsMonsterFirstPerson
	end
	-- From behind, there is nothing to see in there but the inside of a wardrobe.
	local isHiding = player.Character ~= nil and player.Character:GetAttribute(HIDING_ATTRIBUTE) == true
	return CameraConfig.IsSurvivorFirstPerson or isHiding
end

local function setZoom(zoom: NumberRange)
	local player = Players.LocalPlayer
	-- The nearest can never be past the furthest, not even between the two.
	player.CameraMinZoomDistance = math.min(zoom.Min, player.CameraMaxZoomDistance)
	player.CameraMaxZoomDistance = zoom.Max
	player.CameraMinZoomDistance = zoom.Min
end

local function updateMode()
	local player = Players.LocalPlayer
	local isFirst = isFirstPerson()
	wasFirstPerson = isFirst
	eyeOffset = nil
	player.CameraMode = if isFirst then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic
	if isFirst then
		setZoom(NORMAL_ZOOM)
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
	end
	local isMonster = player:GetAttribute(MONSTER_ATTRIBUTE) == true
	local zoom = if isMonster then CameraConfig.MonsterZoom else CameraConfig.SurvivorZoom
	-- Roblox keeps the distance it had, which was none, so it is pushed all the way back first.
	setZoom(NumberRange.new(zoom.Max, zoom.Max))
	task.delay(ZOOM_OUT_TIME, function()
		if not isFirstPerson() and (player:GetAttribute(MONSTER_ATTRIBUTE) == true) == isMonster then
			setZoom(zoom)
		end
	end)
end

local function isLoose(character: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or character:GetAttribute("HeldMode") then
		return true
	end
	for _, attributeName in LOOSE_ATTRIBUTES do
		if character:GetAttribute(attributeName) then
			return true
		end
	end
	return false
end

-- The monster is hunched and leans into what it does, so its eyes are not where Roblox expects them.
local function updateEyes(character: Model, humanoid: Humanoid, deltaTime: number)
	local head, rootPart = character:FindFirstChild("Head"), humanoid.RootPart
	if not head or not head:IsA("BasePart") or not rootPart then
		return
	end
	local wanted = rootPart.CFrame:PointToObjectSpace(head.Position) + CameraConfig.EyeOffset * character:GetScale()
	local current = eyeOffset or wanted
	local offset = current:Lerp(wanted, 1 - math.exp(-deltaTime / CameraConfig.EyeFollowTime))
	eyeOffset = offset
	humanoid.CameraOffset = offset - ROBLOX_EYE_HEIGHT
end

-- What the camera follows while the body is not upright: their eyes, or from behind, the body.
local function getLoosePart(character: Model, camera: Camera): Instance?
	if not isFirstPerson() then
		return character:FindFirstChild("Torso")
	end
	-- A head that comes off is no longer in the character, and the camera stays with it.
	local current = camera.CameraSubject
	local hasLostHead = current ~= nil and current.Name == "Head" and current:IsDescendantOf(Workspace)
	return character:FindFirstChild("Head") or (if hasLostHead then current else nil)
end

local function updateSubject(character: Model, humanoid: Humanoid, deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local subject: Instance = humanoid
	if isLoose(character, humanoid) then
		subject = getLoosePart(character, camera) or humanoid
		eyeOffset = nil
	elseif isFirstPerson() then
		updateEyes(character, humanoid, deltaTime)
	end
	if camera.CameraSubject ~= subject then
		camera.CameraSubject = subject :: any
	end
end

-- The eyes are inside these: the head with anything in or on it, and hats and hair.
local function isInTheWay(part: BasePart): boolean
	if table.find(CameraConfig.HiddenParts, part.Name) or part:FindFirstAncestorOfClass("Accessory") then
		return true
	end
	for _, partName in CameraConfig.HiddenParts do
		if part:FindFirstAncestor(partName) then
			return true
		end
	end
	return false
end

-- Roblox hides all of a player's own body in first person. This runs after that, every frame.
local function showBody(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = if isInTheWay(descendant) then 1 else 0
		end
	end
	-- A head that has come off takes the camera along.
	local camera = Workspace.CurrentCamera
	local subject = if camera then camera.CameraSubject else nil
	if subject and subject:IsA("BasePart") and not subject:IsDescendantOf(character) then
		local lostHead = subject:FindFirstAncestorOfClass("Model") or subject
		for _, descendant in lostHead:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.LocalTransparencyModifier = 1
			end
		end
	end
end

local function isMovingItem(character: Model): boolean
	for _, animationName in ITEM_MOVES do
		local animation = Framework.Shared.PublishedAnimation.Get(animationName)
		if animation and Framework.Shared.AnimationHandler.IsPlaying(character, animation) then
			return true
		end
	end
	return false
end

-- Lifts the hand that holds an item into view, except while an animation is using it.
local function updateArm(character: Model, humanoid: Humanoid, deltaTime: number)
	local torso = character:FindFirstChild("Torso")
	local shoulder = if torso then torso:FindFirstChild("Right Shoulder") else nil
	local camera = Workspace.CurrentCamera
	if not shoulder or not shoulder:IsA("Motor6D") or not camera then
		return
	end
	local isHolding = character:GetAttribute(ITEM_ATTRIBUTE) ~= nil
		and isFirstPerson()
		and not isLoose(character, humanoid)
		and not isMovingItem(character)
	armRaise += ((if isHolding then 1 else 0) - armRaise) * math.min(CameraConfig.ArmRaiseSpeed * deltaTime, 1)
	if armRaise < 0.01 then
		return
	end
	local pitch = math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1))
	local angle = math.rad(CameraConfig.HeldItemArmAngle) + pitch * CameraConfig.HeldItemArmFollow
	shoulder.Transform = shoulder.Transform:Lerp(CFrame.Angles(0, 0, angle), armRaise)
end

-- Furniture turns with the view, slowly. Someone who faced where they walk could never pull it back.
local function updatePushing(character: Model, humanoid: Humanoid, deltaTime: number)
	local isPushing = character:GetAttribute(PUSHING_ATTRIBUTE) == true
	if not isPushing then
		if isTurningForPush then
			isTurningForPush = false
			if not isLoose(character, humanoid) and not character:GetAttribute("IsMuffling") then
				humanoid.AutoRotate = true
			end
		end
		return
	end
	isTurningForPush = true
	humanoid.AutoRotate = false
	local rootPart = humanoid.RootPart
	local camera = Workspace.CurrentCamera
	if not rootPart or not camera then
		return
	end
	local look, bodyLook = camera.CFrame.LookVector, rootPart.CFrame.LookVector
	local wantedYaw, yaw = math.atan2(-look.X, -look.Z), math.atan2(-bodyLook.X, -bodyLook.Z)
	local turn = (wantedYaw - yaw + math.pi) % (2 * math.pi) - math.pi
	local limit = CameraConfig.PushingTurnSpeed * deltaTime
	rootPart.CFrame *= CFrame.Angles(0, math.clamp(turn, -limit, limit), 0)
end

local function getCharacter(): (Model?, Humanoid?)
	local character = Players.LocalPlayer.Character
	return character, if character then character:FindFirstChildOfClass("Humanoid") else nil
end

function FirstPersonController:Start()
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(updateMode)
	updateMode()

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Last.Value, function()
		local character, humanoid = getCharacter()
		if character and humanoid and isFirstPerson() then
			showBody(character)
		end
	end)
	RunService:BindToRenderStep(
		`{RENDER_STEP_NAME}Subject`,
		Enum.RenderPriority.Camera.Value - 1,
		function(deltaTime: number)
			if isFirstPerson() ~= wasFirstPerson then
				updateMode()
			end
			local character, humanoid = getCharacter()
			if character and humanoid then
				updateSubject(character, humanoid, deltaTime)
			end
		end
	)
	-- Animations have set the joints by now, and physics has not run yet.
	RunService.PreSimulation:Connect(function(deltaTime: number)
		local character, humanoid = getCharacter()
		if character and humanoid then
			updateArm(character, humanoid, deltaTime)
			updatePushing(character, humanoid, deltaTime)
		end
	end)
end

return FirstPersonController
