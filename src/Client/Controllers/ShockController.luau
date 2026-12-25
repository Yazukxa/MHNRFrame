local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local ShockConfig = Framework.Common.ShockConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local DOWNED_ATTRIBUTE = "IsBleedingOut"
local SOUND_GROUP_NAME = "SoundEffects"
local FADE_CURVE = 1.5 -- hits hard, then lets go slowly
local EDGE_ROTATIONS = { Left = 0, Top = 90, Right = 180, Bottom = 270 }

-- Seeing someone die: sight and hearing close in, and come back over a few seconds.
local ShockController = {}

type Effects = {
	Color: ColorCorrectionEffect,
	Blur: BlurEffect,
	ScreenGui: ScreenGui,
	Edges: { Frame },
	Muffle: EqualizerSoundEffect?,
}

local effects: Effects = nil :: any
local seenAlive: { [Instance]: boolean } = {}
local strength = 0
local startedAt = -math.huge
local breath: Sound? = nil
local wasShocked = false

local function getSurvivor(): Model?
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or character:GetAttribute(DOWNED_ATTRIBUTE)
		or player:GetAttribute(MONSTER_ATTRIBUTE)
	then
		return nil
	end
	return character
end

local function hasClearView(from: Vector3, to: Vector3): boolean
	local ignoredInstances: { Instance } = {}
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = ignoredInstances
	raycastParams.RespectCanCollide = true
	return Workspace:Raycast(from, to - from, raycastParams) == nil
end

-- From 0, for a death this player knows nothing about, to 1.
local function getWitnessStrength(character: Model, position: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local ownPosition = character:GetPivot().Position
	local distance = (ownPosition - position).Magnitude
	if distance > ShockConfig.Distance or not hasClearView(ownPosition, position) then
		return 0
	end
	local farness =
		math.clamp((distance - ShockConfig.FullDistance) / (ShockConfig.Distance - ShockConfig.FullDistance), 0, 1)
	local seenStrength = 1 + (ShockConfig.WeakestSeen - 1) * farness

	local _, isOnScreen = camera:WorldToViewportPoint(position)
	if isOnScreen then
		return seenStrength
	end
	return if distance <= ShockConfig.BehindDistance then seenStrength * ShockConfig.BehindStrength else 0
end

local function createEdges(screenGui: ScreenGui): { Frame }
	local size = ShockConfig.EdgeSize
	local edges = {}
	for name, rotation in EDGE_ROTATIONS do
		local isSide = name == "Left" or name == "Right"
		local edge = Instance.new("Frame")
		edge.Name = name
		edge.BackgroundColor3 = Color3.new(0, 0, 0)
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		edge.Size = if isSide then UDim2.fromScale(size, 1) else UDim2.fromScale(1, size)
		edge.Position = UDim2.fromScale(
			if name == "Right" then 1 - size else 0,
			if name == "Bottom" then 1 - size else 0
		)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = rotation
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = edge
		edge.Parent = screenGui
		table.insert(edges, edge)
	end
	return edges
end

local function createEffects(): Effects
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Shock"
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = -2
	screenGui.Enabled = false
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "ShockColor"
	color.Enabled = false
	color.Parent = Workspace.CurrentCamera
	local blur = Instance.new("BlurEffect")
	blur.Name = "ShockBlur"
	blur.Enabled = false
	blur.Parent = Workspace.CurrentCamera

	local muffle: EqualizerSoundEffect? = nil
	local soundGroup = SoundService:FindFirstChild(SOUND_GROUP_NAME)
	if soundGroup then
		local newMuffle = Instance.new("EqualizerSoundEffect")
		newMuffle.Name = "ShockMuffle"
		newMuffle.LowGain = 0
		newMuffle.MidGain = 0
		newMuffle.HighGain = 0
		newMuffle.Enabled = false
		newMuffle.Parent = soundGroup
		muffle = newMuffle
	end
	return { Color = color, Blur = blur, ScreenGui = screenGui, Edges = createEdges(screenGui), Muffle = muffle }
end

-- Plays inside this player's own head, so the deadened hearing leaves it alone.
local function playInHead(cueName: string, volumeScale: number): Sound?
	if not SoundConfig.Cues[cueName] then
		return nil
	end
	local sound = Framework.Controllers.SoundEffectController:Play(cueName, nil, volumeScale)
	if sound then
		sound.SoundGroup = nil
	end
	return sound
end

local function show(level: number)
	local isShocked = level > 0
	if not isShocked and not wasShocked then
		return
	end
	wasShocked = isShocked
	effects.Color.Enabled = isShocked
	effects.Color.Saturation = ShockConfig.Saturation * level
	effects.Color.Brightness = ShockConfig.Brightness * level
	effects.Color.Contrast = ShockConfig.Contrast * level
	effects.Blur.Enabled = isShocked
	-- Sight clears before the rest does.
	effects.Blur.Size = ShockConfig.Blur * level ^ 2
	effects.ScreenGui.Enabled = isShocked
	for _, edge in effects.Edges do
		edge.BackgroundTransparency = 1 - ShockConfig.EdgeDarkness * level
	end
	if effects.Muffle then
		effects.Muffle.Enabled = isShocked
		effects.Muffle.HighGain = ShockConfig.MuffleHigh * level
		effects.Muffle.MidGain = ShockConfig.MuffleMid * level
	end
end

-- From 0 to 1.
function ShockController:GetLevel(): number
	local progress = math.clamp((os.clock() - startedAt) / ShockConfig.Duration, 0, 1)
	return strength * (1 - progress) ^ FADE_CURVE
end

function ShockController:Shock(newStrength: number)
	local level = self:GetLevel()
	strength = math.clamp(
		math.max(level, newStrength) + (if level > 0 then ShockConfig.RepeatStrength else 0),
		0,
		1
	)
	startedAt = os.clock()
	playInHead("ShockHit", strength)
	if level <= 0 then
		playInHead("ShockRinging", strength)
	end
end

function ShockController:Stop()
	strength = 0
	if breath then
		breath:Destroy()
		breath = nil
	end
	show(0)
end

local function onDeath(corpse: Instance)
	-- A body that has only just streamed in died some other time.
	local wasSeenAlive = seenAlive[corpse]
	seenAlive[corpse] = nil
	local survivor = getSurvivor()
	if not wasSeenAlive or not survivor or corpse == survivor or not corpse:IsA("Model") then
		return
	end
	local witnessStrength = getWitnessStrength(survivor, corpse:GetPivot().Position)
	if witnessStrength > 0 then
		ShockController:Shock(witnessStrength)
	end
end

local function update()
	local level = ShockController:GetLevel()
	if level > 0 and not getSurvivor() then
		ShockController:Stop()
		return
	end
	show(level)
	if level > ShockConfig.BreathUntil and not (breath and breath.Parent) then
		breath = playInHead("PanicBreath", math.min(level * 1.5, 1))
	end
end

function ShockController:Start()
	if not ShockConfig.IsEnabled then
		return
	end
	effects = createEffects()

	CollectionService:GetInstanceAddedSignal(Tags.Victim):Connect(function(character: Instance)
		seenAlive[character] = true
	end)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		seenAlive[character] = true
	end
	-- The Victim tag comes off just before the Corpse tag goes on, so it is only forgotten once the body is gone.
	CollectionService:GetInstanceAddedSignal(Tags.Corpse):Connect(onDeath)
	Workspace.DescendantRemoving:Connect(function(instance: Instance)
		seenAlive[instance] = nil
	end)
	RunService.Heartbeat:Connect(update)
end

return ShockController
