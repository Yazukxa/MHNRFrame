local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local AtmosphereConfig = Framework.Common.AtmosphereConfig
local ScareConfig = Framework.Common.ScareConfig

local MONSTER_ATTRIBUTE = "IsMonster"
local ON_ATTRIBUTE = "IsAtmosphereOn" -- on Workspace, set by the atmosphere command; without it the config decides
local BLEEDING_ATTRIBUTE = "IsBleedingOut"
local RENDER_STEP_NAME = "AtmosphereCamera"
local LOOK_INTERVAL = 0.25 -- seconds between looking for walls, roofs and monsters
local GUST_SPEED = 0.12
local MIN_MOVE_SPEED = 0.5
local WALK_SPEED = 16

local AtmosphereController = {}

local activeTrove: Types.Trove? = nil

local function getSmoothing(deltaTime: number): number
	return 1 - math.exp(-deltaTime / AtmosphereConfig.FadeTime * 3)
end

-- Sets properties, and puts back what the place had when the trove is cleaned.
local function override(instance: Instance, properties: { [string]: any }, trove: Types.Trove)
	local target = instance :: any
	local originals: { [string]: any } = {}
	for name, value in properties do
		originals[name] = target[name]
		target[name] = value
	end
	trove:Add(function()
		for name, value in originals do
			target[name] = value
		end
	end)
end

local function getFog(trove: Types.Trove): Atmosphere
	-- Only one Atmosphere counts, so the place's own one is borrowed if it has one.
	local fog = Lighting:FindFirstChildOfClass("Atmosphere")
	if not fog then
		local newFog = trove:Add(Instance.new("Atmosphere"))
		newFog.Name = "HorrorFog"
		newFog.Parent = Lighting
		fog = newFog
	end
	return fog :: Atmosphere
end

local function startLighting(trove: Types.Trove)
	override(Lighting, AtmosphereConfig.Lighting, trove)

	local fog = getFog(trove)
	override(fog, AtmosphereConfig.Fog, trove)
	return fog
end

local function startCameraSway(state: { Dread: number }, trove: Types.Trove)
	local stepTime = 0
	local stepStrength = 0
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function(deltaTime: number)
		local camera = Workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not camera or not humanoid or camera.CameraType ~= Enum.CameraType.Custom then
			return
		end

		local rootPart = humanoid.RootPart
		local velocity = if rootPart then rootPart.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local isStepping = speed > MIN_MOVE_SPEED
			and humanoid.MoveDirection.Magnitude > 0
			and humanoid.FloorMaterial ~= Enum.Material.Air
		local wantedStrength = if isStepping then math.clamp(speed / WALK_SPEED, 0, 1.5) else 0
		stepStrength += (wantedStrength - stepStrength) * math.min(deltaTime * 8, 1)
		stepTime += speed * AtmosphereConfig.StepsPerStud * deltaTime * math.pi

		local time = os.clock() * AtmosphereConfig.SwaySpeed * (1 + state.Dread * 2)
		local swayAngle = math.rad(AtmosphereConfig.SwayAngle + AtmosphereConfig.DreadSwayAngle * state.Dread) * 2
		local stepAngle = math.rad(AtmosphereConfig.StepAngle) * stepStrength
		camera.CFrame *= CFrame.Angles(
			math.noise(time, 0) * swayAngle + math.abs(math.sin(stepTime)) * stepAngle,
			math.noise(0, time) * swayAngle + math.sin(stepTime) * stepAngle * 0.5,
			math.noise(time, time) * swayAngle * 0.5 + math.sin(stepTime) * stepAngle * 0.5
		)
	end)
	trove:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
end

local function startWind(trove: Types.Trove)
	local originalWind = Workspace.GlobalWind
	trove:Add(function()
		Workspace.GlobalWind = originalWind
	end)
end

local function start(trove: Types.Trove)
	local Modules = Framework.Modules
	local Surroundings = Modules.Surroundings
	local player = Players.LocalPlayer

	local fog = if AtmosphereConfig.HasLighting then startLighting(trove) else nil
	local color: ColorCorrectionEffect? = nil
	if AtmosphereConfig.HasLighting or AtmosphereConfig.HasDread then
		local effect = trove:Add(Instance.new("ColorCorrectionEffect"))
		effect.Name = "HorrorColor"
		effect.Parent = Lighting
		color = effect
	end
	local baseColor: { [string]: any } = if AtmosphereConfig.HasLighting
		then AtmosphereConfig.Color
		else { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
	if color then
		for name, value in baseColor do
			(color :: any)[name] = value
		end
	end
	if AtmosphereConfig.HasAmbience then
		startWind(trove)
	end

	local mood = { Indoors = 0, Dread = 0, Silence = 0, Gust = 0, HasHeartbeat = true }
	local wanted = { Indoors = 0, Dread = 0, Silence = 0 }
	local nextLookTime = 0
	local monsterExposure = 0
	local fogBank, cold = 0, 0
	local windDirection = AtmosphereConfig.WindDirection.Unit
	local mixer = Modules.AmbienceMixer.new(trove)
	local flicker = if AtmosphereConfig.HasLightFlicker then Modules.LightFlicker.new(trove) else nil
	if AtmosphereConfig.HasCameraSway then
		startCameraSway(mood, trove)
	end

	local function look()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local character = player.Character
		local position = if character then character:GetPivot().Position else camera.CFrame.Position
		mood.HasHeartbeat = not (character and character:GetAttribute(BLEEDING_ATTRIBUTE))
		wanted.Indoors = if Surroundings.IsIndoors(position) then 1 else 0

		if player:GetAttribute(MONSTER_ATTRIBUTE) then
			-- It is the thing the forest is afraid of. It gets the quiet, not the fear.
			wanted.Silence = 1
			wanted.Dread = 0
			return
		end
		local distance = Surroundings.GetMonsterDistance(position)
		local silenceDistance = AtmosphereConfig.SilenceDistance
		wanted.Silence = 1 - math.clamp((distance - silenceDistance / 2) / (silenceDistance / 2), 0, 1)
		wanted.Dread = if AtmosphereConfig.HasDread
			then 1 - math.clamp(
				(distance - AtmosphereConfig.DreadFullDistance)
					/ (AtmosphereConfig.DreadDistance - AtmosphereConfig.DreadFullDistance),
				0,
				1
			)
			else 0
		-- A false alarm feels exactly the same.
		local scareMood = Framework.Controllers.ScareController:GetMood()
		wanted.Dread = math.max(wanted.Dread, scareMood.Dread)
		wanted.Silence = math.max(wanted.Silence, math.min(scareMood.Dread * 1.5, 1), scareMood.Hush)
	end

	trove:Connect(RunService.Heartbeat, function(deltaTime: number)
		local now = os.clock()
		if now >= nextLookTime then
			nextLookTime = now + LOOK_INTERVAL
			look()
		end

		local smoothing = getSmoothing(deltaTime)
		mood.Indoors += (wanted.Indoors - mood.Indoors) * smoothing
		mood.Dread += (wanted.Dread - mood.Dread) * smoothing
		mood.Silence += (wanted.Silence - mood.Silence) * smoothing
		local scareMood = Framework.Controllers.ScareController:GetMood()
		fogBank += (scareMood.Fog - fogBank) * smoothing
		cold += (scareMood.Cold - cold) * smoothing
		mood.Gust = math.clamp(math.noise(now * GUST_SPEED, 7) + 0.5, 0, 1)

		if AtmosphereConfig.HasAmbience then
			Workspace.GlobalWind = windDirection
				* (AtmosphereConfig.WindSpeed + AtmosphereConfig.WindGustSpeed * mood.Gust)
		end
		if fog then
			local drift = math.sin(now / AtmosphereConfig.FogDriftPeriod * math.pi * 2) * AtmosphereConfig.FogDrift
			local outdoorDensity = AtmosphereConfig.Fog.Density
				+ drift
				+ AtmosphereConfig.FogBankDensity * fogBank
			fog.Density = outdoorDensity + (AtmosphereConfig.IndoorFogDensity - outdoorDensity) * mood.Indoors

			local wantedExposure = if player:GetAttribute(MONSTER_ATTRIBUTE) then AtmosphereConfig.MonsterExposure else 0
			monsterExposure += (wantedExposure - monsterExposure) * smoothing
			Lighting.ExposureCompensation = AtmosphereConfig.Lighting.ExposureCompensation
				+ AtmosphereConfig.IndoorExposure * mood.Indoors
				+ monsterExposure
				+ ScareConfig.Lightning.Exposure
					* Framework.Controllers.ScareController:GetFlash()
					* (1 - ScareConfig.Lightning.IndoorDim * mood.Indoors)
		end
		if color then
			color.Saturation = baseColor.Saturation + AtmosphereConfig.DreadSaturation * mood.Dread
			color.Contrast = baseColor.Contrast + AtmosphereConfig.DreadContrast * mood.Dread
			color.TintColor = baseColor.TintColor:Lerp(AtmosphereConfig.ColdTint, cold)
		end
		mixer:Update(mood)
		if flicker then
			flicker:Update()
		end
	end)
end

local function refresh()
	local isOn = Workspace:GetAttribute(ON_ATTRIBUTE)
	if isOn == nil then
		isOn = AtmosphereConfig.IsEnabled
	end
	if isOn == (activeTrove ~= nil) then
		return
	end
	if activeTrove then
		activeTrove:Clean()
		activeTrove = nil
	else
		local trove = Framework.Trove.new()
		activeTrove = trove
		start(trove)
	end
end

function AtmosphereController:Start()
	Workspace:GetAttributeChangedSignal(ON_ATTRIBUTE):Connect(refresh)
	refresh()
end

return AtmosphereController
