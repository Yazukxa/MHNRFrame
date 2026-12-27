local Players = game:GetService("Players")

local ROTATIONS = { Left = 0, Top = 90, Right = 180, Bottom = 270 }

-- Darkness that closes in from the edges of the screen.
local Vignette = {}
Vignette.__index = Vignette

local function createEdge(name: string, rotation: number, size: number): Frame
	local isSide = name == "Left" or name == "Right"
	local edge = Instance.new("Frame")
	edge.Name = name
	edge.BackgroundColor3 = Color3.new(0, 0, 0)
	edge.BackgroundTransparency = 1
	edge.BorderSizePixel = 0
	edge.Size = if isSide then UDim2.fromScale(size, 1) else UDim2.fromScale(1, size)
	edge.Position = UDim2.fromScale(if name == "Right" then 1 - size else 0, if name == "Bottom" then 1 - size else 0)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = edge
	return edge
end

-- The size is how far the edges reach in, as a share of the screen.
function Vignette.new(name: string, size: number)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = name
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = -2
	screenGui.Enabled = false
	local edges: { Frame } = {}
	for edgeName, rotation in ROTATIONS do
		local edge = createEdge(edgeName, rotation, size)
		edge.Parent = screenGui
		table.insert(edges, edge)
	end
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({ ScreenGui = screenGui, Edges = edges }, Vignette)
end

-- From 0, which is nothing, to 1.
function Vignette.SetDarkness(self, darkness: number)
	self.ScreenGui.Enabled = darkness > 0
	for _, edge in self.Edges do
		edge.BackgroundTransparency = 1 - darkness
	end
end

return Vignette
