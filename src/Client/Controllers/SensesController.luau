local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local SensesConfig = Framework.Common.SensesConfig
local Tags = Framework.Common.Tags

local MONSTER_ATTRIBUTE = "IsMonster"
local SOUND_GROUP_NAME = "SoundEffects"
local MIST_NAME = "BreathMist"
local LOOK_INTERVAL = 0.25
local TEST_TIME = 10
local DUST_SIZE = Vector3.new(14, 8, 14)
local DUST_DISTANCE = 6

type Body = { Tired: number, Hurt: number, Fear: number, Run: number, Brain: number }

type Effects = {
	Color: ColorCorrectionEffect,
	Blur: BlurEffect,
	Focus: DepthOfFieldEffect,
	Vignette: any,
	Muffle: EqualizerSoundEffect?,
	Dust: Part,
}

-- Being tired, hurt or hunted, as felt from inside: sight closes in, breath mists, the world goes dull.
local SensesController = {}

local effects: Effects = nil :: any
local random = Random.new()
local levels: Body = { Tired = 0, Hurt = 0, Fear = 0, Run = 0, Brain = 0 }
local wanted: Body = { Tired = 0, Hurt = 0, Fear = 0, Run = 0, Brain = 0 }
local isIndoors = false
local test: { Name: string, Level: number, EndsAt: number }? = nil
local hasFieldOfView = false
local breathPhase = 0
local nextLookTime, nextBreathSoundTime = 0, 0
local nextRingTime, blackoutTime = 0, 0
local nextMistTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function getSurvivor(): Model?
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or player:GetAttribute(MONSTER_ATTRIBUTE)
		or character:GetAttribute("IsBleedingOut") -- BleedOutVisionController has that
	then
		return nil
	end
	return character
end

local function createDust(): Part
	local part = Instance.new("Part")
	part.Name = "Dust"
	part.Size = DUST_SIZE
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = SensesConfig.DustRate
	emitter.Lifetime = NumberRange.new(4, 8)
	emitter.Speed = NumberRange.new(0.05, 0.3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.035)
	emitter.LightInfluence = 1
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Enabled = false
	emitter.Parent = part
	part.Parent = Workspace
	return part
end

local function createEffects(): Effects
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "SensesColor"
	color.Parent = Workspace.CurrentCamera
	local blur = Instance.new("BlurEffect")
	blur.Name = "SensesBlur"
	blur.Size = 0
	blur.Parent = Workspace.CurrentCamera
	local focus = Instance.new("DepthOfFieldEffect")
	focus.Name = "SensesFocus"
	focus.NearIntensity = 0
	focus.FarIntensity = 0
	focus.FocusDistance = SensesConfig.FearFocusDistance
	focus.InFocusRadius = SensesConfig.FearFocusRadius
	focus.Parent = Workspace.CurrentCamera

	local muffle: EqualizerSoundEffect? = nil
	local soundGroup = SoundService:FindFirstChild(SOUND_GROUP_NAME)
	if soundGroup then
		local newMuffle = Instance.new("EqualizerSoundEffect")
		newMuffle.Name = "SensesMuffle"
		newMuffle.LowGain = 0
		newMuffle.MidGain = 0
		newMuffle.HighGain = 0
		newMuffle.Parent = soundGroup
		muffle = newMuffle
	end
	return {
		Color = color,
		Blur = blur,
		Focus = focus,
		Vignette = Framework.Modules.Vignette.new("Senses", SensesConfig.EdgeSize),
		Muffle = muffle,
		Dust = createDust(),
	}
end

local function getMist(head: BasePart): ParticleEmitter
	local mist = head:FindFirstChild(MIST_NAME)
	local existing = if mist then mist:FindFirstChildOfClass("ParticleEmitter") else nil
	if existing then
		return existing
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = MIST_NAME
	attachment.CFrame = CFrame.new(0, -head.Size.Y * 0.2, -head.Size.Z * 0.6)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Lifetime = NumberRange.new(0.9, 1.6)
	emitter.Speed = NumberRange.new(1, 2)
	emitter.Drag = 2
	emitter.Acceleration = Vector3.new(0, 0.5, 0)
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.RotSpeed = NumberRange.new(-30, 30)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new(0.12, 0.9)
	emitter.LightInfluence = 0.8
	emitter.Color = ColorSequence.new(Color3.fromRGB(205, 212, 220))
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.3, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = attachment
	attachment.Parent = head
	return emitter
end

-- Everyone's breath, so that it can be seen round a corner. A held one shows nothing.
local function breatheOut(now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local ownCharacter = Players.LocalPlayer.Character
	local cold = Framework.Controllers.ScareController:GetMood().Cold
	local amount = math.max(if isIndoors then SensesConfig.Mist.IndoorAmount else 1, cold)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		local head = character:FindFirstChild("Head")
		if
			not character:IsA("Model")
			or not head
			or not head:IsA("BasePart")
			or not head:IsDescendantOf(Workspace)
			or character:GetAttribute("IsHoldingBreath")
			or (head.Position - camera.CFrame.Position).Magnitude > SensesConfig.Mist.Distance
			or now < (nextMistTimes[character] or 0)
		then
			continue
		end
		local isPanting = character:GetAttribute("IsRunning") or character:GetAttribute("IsExhausted")
		local strain = if character == ownCharacter then math.max(levels.Tired, levels.Fear) else 0
		local rate = SensesConfig.BreathRate
		nextMistTimes[character] = now
			+ random:NextNumber(0.9, 1.1) / math.lerp(rate.Min, rate.Max, if isPanting then 1 else strain)
		if random:NextNumber() < amount then
			getMist(head):Emit(if isPanting then 5 else 3)
		end
	end
end

local function look(character: Model)
	local position = character:GetPivot().Position
	local Surroundings = Framework.Modules.Surroundings
	isIndoors = Surroundings.IsIndoors(position)

	local AtmosphereConfig = Framework.Common.AtmosphereConfig
	local distance = Surroundings.GetMonsterDistance(position)
	local dread = 1
		- math.clamp(
			(distance - AtmosphereConfig.DreadFullDistance)
				/ (AtmosphereConfig.DreadDistance - AtmosphereConfig.DreadFullDistance),
			0,
			1
		)
	wanted.Fear = math.max(dread, Framework.Controllers.ScareController:GetMood().Dread)

	local stamina = (character:GetAttribute("Stamina") or 1) :: number
	wanted.Tired = if character:GetAttribute("IsExhausted")
		then 1
		else math.clamp((SensesConfig.TiredFrom - stamina) / SensesConfig.TiredFrom, 0, 1) * 0.6
	wanted.Hurt = ((character:GetAttribute("HurtLevel") or 0) :: number) / 2
	wanted.Brain = math.clamp((character:GetAttribute("BrainDamage") or 0) :: number, 0, 1)
	wanted.Run = if character:GetAttribute("IsRunning") then 1 else 0
end

local function playBreath(now: number)
	if now < nextBreathSoundTime then
		return
	end
	local SoundEffectController = Framework.Controllers.SoundEffectController
	local interval: NumberRange? = nil
	if wanted.Tired >= 1 then
		SoundEffectController:PlayIfReady("ExhaustedBreath")
		interval = SensesConfig.ExhaustedBreathInterval
	elseif wanted.Hurt >= 1 then
		SoundEffectController:PlayIfReady("HurtBreath")
		interval = SensesConfig.HurtBreathInterval
	end
	if interval then
		nextBreathSoundTime = now + random:NextNumber(interval.Min, interval.Max)
	end
end

local function pick(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- 1 in the middle of a blackout, and 0 nearly always.
local function getBlackout(now: number): number
	local settings = SensesConfig.Brain
	if levels.Brain < settings.BlackoutFrom then
		blackoutTime = now + pick(settings.BlackoutInterval)
		return 0
	elseif now > blackoutTime + settings.BlackoutTime then
		blackoutTime = now + pick(settings.BlackoutInterval)
		return 0
	end
	return math.sin(math.clamp((now - blackoutTime) / settings.BlackoutTime, 0, 1) * math.pi)
end

local function ring(now: number)
	local settings = SensesConfig.Brain
	if levels.Brain >= settings.HearingFrom and now >= nextRingTime then
		nextRingTime = now + pick(settings.RingInterval)
		local sound = Framework.Controllers.SoundEffectController:PlayIfReady("ShockRinging", nil, levels.Brain)
		if sound then
			sound.SoundGroup = nil -- it is in their own head, which is not muffled
		end
	end
end

local function show(now: number, deltaTime: number)
	local rate = SensesConfig.BreathRate
	breathPhase += deltaTime * math.lerp(rate.Min, rate.Max, levels.Tired) * math.pi * 2
	local breath = 0.75 + 0.25 * math.sin(breathPhase)
	-- One hard beat, then rest.
	local heart = 0.65 + 0.35 * math.max(math.sin(now * SensesConfig.HeartRate * math.pi * 2), 0) ^ 3

	local reveal = Framework.Common.ScareConfig.Reveal
	local revealLevel = Framework.Controllers.RevealController:GetLevel()
	local brain = SensesConfig.Brain
	local wave = math.clamp(math.noise(now * brain.WaveSpeed, 11) + 0.5, 0, 1)
	local haze = levels.Brain * math.lerp(brain.LowestWave, 1, wave)
	local dullness = math.clamp((levels.Brain - brain.HearingFrom) / (1 - brain.HearingFrom), 0, 1)

	local darkness = SensesConfig.TiredDarkness * levels.Tired * breath
		+ SensesConfig.HurtDarkness * levels.Hurt * heart
		+ SensesConfig.FearDarkness * levels.Fear ^ 1.5
		+ brain.Darkness * haze
		+ reveal.Darkness * revealLevel
	effects.Vignette:SetDarkness(if darkness > 0.01 then math.min(darkness, SensesConfig.MaxDarkness) else 0)
	effects.Color.Saturation = SensesConfig.HurtSaturation * levels.Hurt + reveal.Saturation * revealLevel
	effects.Color.Contrast = SensesConfig.FearContrast * levels.Fear + reveal.Contrast * revealLevel
	effects.Color.Brightness = -getBlackout(now)
	local tint = brain.TintColors[1]:Lerp(brain.TintColors[2], math.sin(now * brain.TintSpeed) / 2 + 0.5)
	effects.Color.TintColor = Color3.new(1, 1, 1):Lerp(tint, haze)
	effects.Blur.Size = SensesConfig.TiredBlur * levels.Tired ^ 3 * breath
		+ SensesConfig.HurtBlur * levels.Hurt ^ 3 * heart
		+ brain.Blur * haze ^ 1.5
	Framework.Modules.DoubleVision.Show(haze)
	effects.Focus.Enabled = levels.Fear > 0.02
	effects.Focus.FarIntensity = SensesConfig.FearFarBlur * levels.Fear
	if effects.Muffle then
		effects.Muffle.HighGain =
			math.min(SensesConfig.MuffleHigh * math.max(levels.Tired ^ 3, levels.Hurt ^ 3), brain.MuffleHigh * dullness)
		effects.Muffle.MidGain = brain.MuffleMid * dullness
	end
end

local function updateFieldOfView(character: Model?)
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	if character then
		hasFieldOfView = true
		camera.FieldOfView = SensesConfig.FieldOfView
			+ SensesConfig.RunFieldOfView * levels.Run
			+ SensesConfig.FearFieldOfView * levels.Fear
			+ Framework.Common.ScareConfig.Reveal.FieldOfView * Framework.Controllers.RevealController:GetLevel()
	elseif hasFieldOfView then
		hasFieldOfView = false
		camera.FieldOfView = SensesConfig.FieldOfView
	end
end

local function update(deltaTime: number)
	local now = os.clock()
	local character = getSurvivor()
	if now >= nextLookTime then
		nextLookTime = now + LOOK_INTERVAL
		if character then
			look(character)
		else
			wanted = { Tired = 0, Hurt = 0, Fear = 0, Run = 0, Brain = 0 }
		end
		breatheOut(now)
	end
	if test then
		(wanted :: any)[test.Name] = test.Level
		if now > test.EndsAt then
			test = nil
		end
	end
	local change = 1 - math.exp(-deltaTime / SensesConfig.FadeTime * 3)
	for name, value in wanted :: any do
		(levels :: any)[name] += (value - (levels :: any)[name]) * change
	end
	if character then
		playBreath(now)
		ring(now)
	end
	show(now, deltaTime)
	updateFieldOfView(character)

	local camera = Workspace.CurrentCamera
	local emitter = effects.Dust:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		emitter.Enabled = character ~= nil and isIndoors
	end
	if camera then
		effects.Dust.CFrame = CFrame.new((camera.CFrame * CFrame.new(0, 0, -DUST_DISTANCE)).Position)
	end
end

function SensesController:Start()
	if not SensesConfig.IsEnabled then
		return
	end
	effects = createEffects()
	Framework.Server.ScareService.SenseTested:Connect(function(name: string, level: number)
		test = { Name = name, Level = level, EndsAt = os.clock() + TEST_TIME }
	end)
	RunService:BindToRenderStep("Senses", Enum.RenderPriority.Camera.Value + 2, update)
	Framework.OnCharacterAdded(function(_, _, trove: Types.Trove)
		trove:Add(function()
			levels = { Tired = 0, Hurt = 0, Fear = 0, Run = 0, Brain = 0 }
		end)
	end)
end

return SensesController
