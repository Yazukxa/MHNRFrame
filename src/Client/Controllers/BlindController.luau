local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

local FACE_COVERED_ATTRIBUTE = "IsFaceCovered"
local BLINDED_ATTRIBUTE = "BlindedUntil"
local COVERED_DARKNESS = 0.8
local COVERED_BLUR = 30
local GLARE_BLUR = 40
local GLARE_BRIGHTNESS = 0.65
local GLARE_TINT = Color3.fromRGB(255, 205, 185)
local GLARE_FADE_TIME = 1 -- seconds over which sight comes back at the end
local CHANGE_SPEED = 7

-- What the monster cannot see: hands over its eyes, or a flare in them.
local BlindController = {}

function BlindController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Blind"
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = -1
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local darkness = Instance.new("Frame")
	darkness.BackgroundColor3 = Color3.new(0, 0, 0)
	darkness.BackgroundTransparency = 1
	darkness.BorderSizePixel = 0
	darkness.Size = UDim2.fromScale(1, 1)
	darkness.Parent = screenGui

	local blur = Instance.new("BlurEffect")
	blur.Name = "BlindBlur"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Workspace.CurrentCamera
	local glare = Instance.new("ColorCorrectionEffect")
	glare.Name = "BlindGlare"
	glare.Enabled = false
	glare.Parent = Workspace.CurrentCamera

	local coveredLevel, glareLevel = 0, 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		local character = Players.LocalPlayer.Character
		local isMonster = character ~= nil and character:HasTag(Tags.Monster)
		local wantedCovered, wantedGlare = 0, 0
		if character and isMonster then
			wantedCovered = if character:GetAttribute(FACE_COVERED_ATTRIBUTE) then 1 else 0
			local timeLeft = ((character:GetAttribute(BLINDED_ATTRIBUTE) or 0) :: number) - Workspace:GetServerTimeNow()
			wantedGlare = math.clamp(timeLeft / GLARE_FADE_TIME, 0, 1)
		end
		local change = math.min(CHANGE_SPEED * deltaTime, 1)
		coveredLevel += (wantedCovered - coveredLevel) * change
		glareLevel += (wantedGlare - glareLevel) * change

		local isBlind = coveredLevel > 0.01 or glareLevel > 0.01
		screenGui.Enabled = isBlind
		blur.Enabled = isBlind
		glare.Enabled = isBlind
		darkness.BackgroundTransparency = 1 - COVERED_DARKNESS * coveredLevel
		blur.Size = math.max(COVERED_BLUR * coveredLevel, GLARE_BLUR * glareLevel)
		glare.Brightness = GLARE_BRIGHTNESS * glareLevel
		glare.TintColor = Color3.new(1, 1, 1):Lerp(GLARE_TINT, glareLevel)
	end)
end

return BlindController
