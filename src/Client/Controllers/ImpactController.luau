local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GoreConfig = Framework.Common.GoreConfig
local ImpactConfig = Framework.Common.ImpactConfig

-- What violence does to this player's own view: shake, blood in the eyes, and failing sight while they bleed out.
local ImpactController = {}

local SHAKE_BINDING = "ImpactShake"
local DOWNED_ATTRIBUTE = "IsBleedingOut"
local ENDS_AT_ATTRIBUTE = "BleedOutEndsAt"

local trauma = 0
local screenGui: ScreenGui? = nil
local colorCorrection: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil

local function updateShake(deltaTime: number)
	trauma = math.max(0, trauma - ImpactConfig.ShakeDecay * deltaTime)
	local camera = Workspace.CurrentCamera
	if trauma <= 0 or not camera or GuiService.ReducedMotionEnabled then
		return
	end
	local strength = trauma * trauma * math.rad(ImpactConfig.ShakeAngle)
	local time = os.clock() * ImpactConfig.ShakeSpeed
	camera.CFrame *= CFrame.Angles(
		math.noise(time, 0) * strength,
		math.noise(0, time) * strength,
		math.noise(time, time) * strength
	)
end

local function addScreenDrop(parent: ScreenGui)
	local size = 0.008 + math.random() ^ 2 * 0.05
	local position = UDim2.fromScale(math.random(), math.random() * 0.9)
	local drop = Instance.new("Frame")
	drop.AnchorPoint = Vector2.new(0.5, 0)
	drop.Position = position
	drop.Size = UDim2.fromScale(size, size)
	drop.SizeConstraint = Enum.SizeConstraint.RelativeYY
	drop.BackgroundColor3 = GoreConfig.BloodColor
	drop.BackgroundTransparency = 0.1 + math.random() * 0.25
	drop.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = drop
	drop.Parent = parent

	-- Heavy drops run down the screen and leave a streak.
	local duration = ImpactConfig.ScreenBloodDuration * (0.6 + math.random() * 0.6)
	local streak = if size > 0.02 then size * (2 + math.random() * 5) else size
	TweenService:Create(drop, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(size * 0.8, streak),
	}):Play()
	local fade = TweenService:Create(
		drop,
		TweenInfo.new(duration / 2, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, duration / 2),
		{ BackgroundTransparency = 1 }
	)
	fade.Completed:Once(function()
		drop:Destroy()
	end)
	fade:Play()
end

local function setVision(fade: number, pulse: number)
	if not colorCorrection or not blur then
		return
	end
	colorCorrection.Enabled = fade > 0
	blur.Enabled = fade > 0
	colorCorrection.Saturation = -0.85 * fade
	colorCorrection.Brightness = -0.18 * fade - 0.06 * pulse
	colorCorrection.Contrast = 0.25 * fade
	colorCorrection.TintColor = Color3.new(1, 1, 1):Lerp(ImpactConfig.BleedOutTint, fade)
	blur.Size = ImpactConfig.BleedOutBlur * fade * (0.5 + 0.5 * pulse)
end

local function updateVision()
	local character = Players.LocalPlayer.Character
	if not character or not character:GetAttribute(DOWNED_ATTRIBUTE) then
		setVision(0, 0)
		return
	end
	local endsAt = character:GetAttribute(ENDS_AT_ATTRIBUTE) or 0
	local timeLeft = endsAt - Workspace:GetServerTimeNow()
	local fade = 1 - math.clamp(timeLeft / Framework.Common.BleedOutConfig.Duration, 0, 1)
	-- A sharp beat and a slow release, like a pulse.
	local pulse = (1 - os.clock() * ImpactConfig.HeartbeatsPerSecond % 1) ^ 3
	setVision(0.35 + 0.65 * fade, pulse)
end

-- strength runs from 0 to 1. The closer the camera is, the more of it is felt.
function ImpactController:Hit(position: Vector3, strength: number)
	local camera = Workspace.CurrentCamera
	if not camera or strength < ImpactConfig.MinStrength then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	local closeness = math.clamp(1 - distance / ImpactConfig.ShakeDistance, 0, 1)
	trauma = math.min(1, trauma + strength * closeness * ImpactConfig.ShakePerHit)

	-- The camera trails behind its own character, so their distance counts too.
	local character = Players.LocalPlayer.Character
	local ownDistance = if character then (character:GetPivot().Position - position).Magnitude else math.huge
	local splashDistance = math.min(distance, ownDistance)
	if screenGui and splashDistance < ImpactConfig.ScreenBloodDistance then
		local splash = strength * (1 - splashDistance / ImpactConfig.ScreenBloodDistance)
		local space = ImpactConfig.MaxScreenDrops - #screenGui:GetChildren()
		for _ = 1, math.min(space, math.ceil(ImpactConfig.ScreenDropsPerHit * splash)) do
			addScreenDrop(screenGui)
		end
	end
end

function ImpactController:Start()
	local newScreenGui = Instance.new("ScreenGui")
	newScreenGui.Name = "ScreenBlood"
	newScreenGui.IgnoreGuiInset = true
	newScreenGui.ResetOnSpawn = false
	newScreenGui.DisplayOrder = -1
	newScreenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screenGui = newScreenGui

	-- On the camera, so nothing that sets up Lighting gets in the way.
	local newColorCorrection = Instance.new("ColorCorrectionEffect")
	newColorCorrection.Enabled = false
	newColorCorrection.Parent = Workspace.CurrentCamera
	colorCorrection = newColorCorrection
	local newBlur = Instance.new("BlurEffect")
	newBlur.Enabled = false
	newBlur.Parent = Workspace.CurrentCamera
	blur = newBlur

	RunService:BindToRenderStep(SHAKE_BINDING, Enum.RenderPriority.Camera.Value + 1, updateShake)
	RunService.Heartbeat:Connect(updateVision)
end

return ImpactController
