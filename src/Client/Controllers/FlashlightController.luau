local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local FlashlightConfig = Framework.Common.FlashlightConfig

local ACTION_NAME = "Flashlight"
local INPUTS = { Enum.KeyCode.T, Enum.KeyCode.DPadLeft }
local MONSTER_ATTRIBUTE = "IsMonster"
local ON_ATTRIBUTE = "IsFlashlightOn"
local FAILED_ATTRIBUTE = "FlashlightFailedUntil"
local FLICKER_SPEED = 11
local MONSTER_CHECK_INTERVAL = 0.25
local MAX_ARM_TURN = math.rad(70)

type Beam = { Part: Part, Light: SpotLight, FailedUntil: number, FailedAt: number, MonsterDistance: number, CheckAt: number }

-- Draws every survivor's flashlight on this screen, and turns this player's on and off.
local FlashlightController = {}

local beams: { [Model]: Beam } = {}
local isBound = false

local function createBeam(): Beam
	local part = Instance.new("Part")
	part.Name = "FlashlightBeam"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = FlashlightConfig.Range
	light.Angle = FlashlightConfig.Angle
	light.Color = FlashlightConfig.Color
	light.Shadows = true
	light.Parent = part
	part.Parent = Workspace
	return { Part = part, Light = light, FailedUntil = 0, FailedAt = 0, MonsterDistance = math.huge, CheckAt = 0 }
end

local function getLevel(beam: Beam, character: Model, position: Vector3): number
	local now = os.clock()
	local failedUntil = (character:GetAttribute(FAILED_ATTRIBUTE) or 0) :: number
	if failedUntil ~= beam.FailedUntil then
		beam.FailedUntil = failedUntil
		beam.FailedAt = now
	end
	local noise = math.noise(now * FLICKER_SPEED, 3)
	if failedUntil > Workspace:GetServerTimeNow() then
		local isStuttering = now - beam.FailedAt < FlashlightConfig.StutterTime
		return if isStuttering and noise > 0 then 0.6 else 0
	end
	if now >= beam.CheckAt then
		beam.CheckAt = now + MONSTER_CHECK_INTERVAL
		beam.MonsterDistance = Framework.Modules.Surroundings.GetMonsterDistance(position)
	end
	local strength = 1 - math.clamp(beam.MonsterDistance / FlashlightConfig.FlickerDistance, 0, 1)
	return if noise < strength * 0.9 - 0.45 then 0.15 else 1 - strength * 0.35 * math.abs(noise)
end

-- In third person the view can go all the way round the body. The light follows it as far as an arm would, and comes
-- back to the front as the view goes on behind.
local function getOwnLook(view: Vector3, body: Vector3): Vector3
	if Framework.Common.CameraConfig.IsSurvivorFirstPerson then
		return view
	end
	local bodyYaw = math.atan2(-body.X, -body.Z)
	local turn = (math.atan2(-view.X, -view.Z) - bodyYaw + math.pi) % (2 * math.pi) - math.pi
	local reach = math.abs(turn)
	if reach > MAX_ARM_TURN then
		reach = MAX_ARM_TURN * (math.pi - reach) / (math.pi - MAX_ARM_TURN)
	end
	local pitch = math.asin(math.clamp(view.Y, -1, 1))
	return CFrame.fromOrientation(pitch, bodyYaw + reach * math.sign(turn), 0).LookVector
end

local function updateBeam(beam: Beam, character: Model, head: BasePart)
	local camera = Workspace.CurrentCamera
	local isOwn = character == Players.LocalPlayer.Character
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local bodyLook = if rootPart and rootPart:IsA("BasePart") then rootPart.CFrame.LookVector else head.CFrame.LookVector
	local look = if isOwn and camera then getOwnLook(camera.CFrame.LookVector, bodyLook) else bodyLook
	local origin = head.Position + look * 0.9 - Vector3.yAxis * 0.4
	beam.Part.CFrame = CFrame.lookAt(origin, origin + look)
	beam.Light.Brightness = FlashlightConfig.Brightness * getLevel(beam, character, head.Position)
end

local function update()
	local lit: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local head = if character then character:FindFirstChild("Head") else nil
		if
			not character
			or not head
			or not head:IsA("BasePart")
			or not character:IsDescendantOf(Workspace)
			or not character:GetAttribute(ON_ATTRIBUTE)
			or player:GetAttribute(MONSTER_ATTRIBUTE)
		then
			continue
		end
		lit[character] = true
		local beam = beams[character] or createBeam()
		beams[character] = beam
		updateBeam(beam, character, head)
	end
	for character, beam in beams do
		if not lit[character] then
			beams[character] = nil
			beam.Part:Destroy()
		end
	end
end

local function onAction(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		Framework.Server.FlashlightService.ToggleRequested:Fire()
	end
	return Enum.ContextActionResult.Pass
end

-- The same keys are Spike for the monster.
local function onMonsterChanged()
	local isSurvivor = Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) ~= true
	if isSurvivor == isBound then
		return
	end
	isBound = isSurvivor
	if isSurvivor then
		ContextActionService:BindAction(ACTION_NAME, onAction, true, table.unpack(INPUTS))
		ContextActionService:SetTitle(ACTION_NAME, "Light")
	else
		ContextActionService:UnbindAction(ACTION_NAME)
	end
end

function FlashlightController:Start()
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(onMonsterChanged)
	onMonsterChanged()
	RunService:BindToRenderStep("Flashlights", Enum.RenderPriority.Camera.Value + 1, update)
end

return FlashlightController
