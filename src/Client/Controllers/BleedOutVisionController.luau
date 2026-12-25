local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local BleedOutConfig = Framework.Common.BleedOutConfig

-- This player's own sight fails while they bleed out.
local BleedOutVisionController = {}

local DOWNED_ATTRIBUTE = "IsBleedingOut"
local ENDS_AT_ATTRIBUTE = "BleedOutEndsAt"

local colorCorrection: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil

local function setVision(fade: number, pulse: number)
	if not colorCorrection or not blur then
		return
	end
	colorCorrection.Enabled = fade > 0
	blur.Enabled = fade > 0
	colorCorrection.Saturation = -0.85 * fade
	colorCorrection.Brightness = -0.18 * fade - 0.06 * pulse
	colorCorrection.Contrast = 0.25 * fade
	colorCorrection.TintColor = Color3.new(1, 1, 1):Lerp(BleedOutConfig.VisionTint, fade)
	blur.Size = BleedOutConfig.VisionBlur * fade * (0.5 + 0.5 * pulse)
end

local function updateVision()
	local character = Players.LocalPlayer.Character
	if not character or not character:GetAttribute(DOWNED_ATTRIBUTE) then
		setVision(0, 0)
		return
	end
	local endsAt = character:GetAttribute(ENDS_AT_ATTRIBUTE) or 0
	local timeLeft = endsAt - Workspace:GetServerTimeNow()
	local fade = 1 - math.clamp(timeLeft / BleedOutConfig.Duration, 0, 1)
	-- A sharp beat and a slow release, like a pulse.
	local pulse = (1 - os.clock() * BleedOutConfig.HeartbeatsPerSecond % 1) ^ 3
	setVision(0.35 + 0.65 * fade, pulse)
end

function BleedOutVisionController:Start()
	-- On the camera, so nothing that sets up Lighting gets in the way.
	local newColorCorrection = Instance.new("ColorCorrectionEffect")
	newColorCorrection.Enabled = false
	newColorCorrection.Parent = Workspace.CurrentCamera
	colorCorrection = newColorCorrection
	local newBlur = Instance.new("BlurEffect")
	newBlur.Enabled = false
	newBlur.Parent = Workspace.CurrentCamera
	blur = newBlur

	RunService.Heartbeat:Connect(updateVision)
end

return BleedOutVisionController
