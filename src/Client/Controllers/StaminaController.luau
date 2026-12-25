local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MONSTER_ATTRIBUTE = "IsMonster"
local STAMINA_ATTRIBUTE = "Stamina"
local EXHAUSTED_ATTRIBUTE = "IsExhausted"
local NORMAL_COLOR = Color3.fromRGB(225, 220, 212)
local EXHAUSTED_COLOR = Color3.fromRGB(150, 60, 50)
local FADE_SPEED = 5

-- A thin line low on the screen while a survivor is short of breath. It is gone when they are rested.
local StaminaController = {}

function StaminaController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Stamina"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0.5, 1)
	fill.Position = UDim2.new(0.5, 0, 1, -18)
	fill.BorderSizePixel = 0
	fill.BackgroundTransparency = 1
	fill.Parent = screenGui

	local visibility = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		local player = Players.LocalPlayer
		local character = player.Character
		local stamina = if character then character:GetAttribute(STAMINA_ATTRIBUTE) :: number? else nil
		local isShown = stamina ~= nil
			and stamina < 1
			and character ~= nil
			and not character:GetAttribute("IsHiding")
			and not player:GetAttribute(MONSTER_ATTRIBUTE)
		visibility += ((if isShown then 1 else 0) - visibility) * math.min(FADE_SPEED * deltaTime, 1)
		fill.BackgroundTransparency = 1 - 0.7 * visibility
		fill.Size = UDim2.new(0.18 * (stamina or 1), 0, 0, 3)
		fill.BackgroundColor3 = if character and character:GetAttribute(EXHAUSTED_ATTRIBUTE)
			then EXHAUSTED_COLOR
			else NORMAL_COLOR
	end)
end

return StaminaController
