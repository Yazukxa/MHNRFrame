-- Everything here only changes what each player sees and hears while the game runs. The place's own Lighting is never saved over.
return {
	IsEnabled = true, -- false leaves the place exactly as it was built; the atmosphere command switches it in game

	-- Each part can be turned off alone.
	HasLighting = true, -- night, fog and colour. Turn off to light the map by hand
	HasAmbience = true, -- wind, insects, distant noises, creaks
	HasDread = true, -- what survivors feel as the monster gets close
	HasCameraSway = false, -- a slight handheld sway and step
	HasLightFlicker = true,

	-- Any property of Lighting that game scripts may set, which leaves out LightingStyle.
	Lighting = {
		ClockTime = 1.6,
		GeographicLatitude = 35, -- keeps the moon low enough for long shadows
		Brightness = 5, -- moonlight
		Ambient = Color3.fromRGB(44, 48, 56), -- under a roof
		OutdoorAmbient = Color3.fromRGB(72, 80, 94), -- under the sky
		EnvironmentDiffuseScale = 0.5,
		EnvironmentSpecularScale = 0.4,
		ExposureCompensation = 0.7,
		ShadowSoftness = 0.3,
		GlobalShadows = true,
	},
	-- Any property of Atmosphere.
	Fog = {
		Density = 0.55,
		Offset = 0,
		Color = Color3.fromRGB(104, 106, 108),
		Decay = Color3.fromRGB(40, 42, 46),
		Glare = 0,
		Haze = 2.4,
	},
	FogDrift = 0.03, -- how far Density wanders, so the fog never sits still
	FogDriftPeriod = 40, -- seconds
	IndoorFogDensity = 0.25,
	FogBankDensity = 0.16, -- added while a fog bank rolls through
	ColdTint = Color3.fromRGB(186, 208, 238), -- of everything while a room turns cold
	IndoorExposure = 0.3, -- added while under a roof, as if eyes got used to the dark

	-- Any property of ColorCorrectionEffect.
	Color = {
		Brightness = 0,
		Contrast = 0.05, -- much more turns the dark parts solid black
		Saturation = -0.35,
		TintColor = Color3.fromRGB(236, 238, 240),
	},
	MonsterExposure = 0.5, -- added for the monster, who sees better in the dark

	-- The game works out whether a player is indoors from the roof and walls around them.
	-- Parts tagged IndoorZone replace that: once there is one, indoors means inside one of them.
	RoofHeight = 45,
	WallDistance = 45,

	WindSpeed = 9, -- studs a second; moves grass, clouds and particles
	WindGustSpeed = 16, -- added at the top of a gust
	WindDirection = Vector3.new(1, 0, 0.35),

	-- Looping sounds. Outdoor and Indoor are the volume in each place, and the two blend at the door.
	Beds = {
		Wind = { SoundId = "rbxassetid://9116258282", Outdoor = 0.35, Indoor = 0.1, FollowsGusts = true },
		Insects = { SoundId = "rbxassetid://9114895049", Outdoor = 0.22, Indoor = 0.05, StopsForMonster = true },
		House = { SoundId = "rbxassetid://9119643864", Outdoor = 0, Indoor = 0.16 },
	},
	IndoorMuffle = -22, -- decibels taken off the high end of outdoor sounds while indoors
	FadeTime = 1.5,

	-- One-off sounds from a random spot near the player. None play while the monster is close: the forest holds its breath.
	Events = {
		Outdoor = {
			Interval = NumberRange.new(18, 50),
			Distance = NumberRange.new(50, 110),
			Volume = 0.6,
			SoundIds = {
				"rbxassetid://9117182187", -- owls
				"rbxassetid://9117181273",
				"rbxassetid://9117181543",
				"rbxassetid://9120789309", -- a wolf
				"rbxassetid://9113581977", -- branches snapping
				"rbxassetid://9113582139",
				"rbxassetid://9119232293",
				"rbxassetid://9114576499", -- something moving in the leaves
				"rbxassetid://9114518245",
			},
		},
		Indoor = {
			Interval = NumberRange.new(14, 40),
			Distance = NumberRange.new(12, 35),
			Volume = 0.45,
			SoundIds = {
				"rbxassetid://9114838873", -- the house settling
				"rbxassetid://9114835002",
				"rbxassetid://9114837030",
				"rbxassetid://9114493393", -- single boards
				"rbxassetid://9120830503",
			},
		},
	},

	SilenceDistance = 130, -- the insects start to stop when the monster is this close, and are gone at half of it
	DreadDistance = 80, -- the drone, the heartbeat and the draining colour start here
	DreadFullDistance = 14,
	CrouchedDistanceMultiplier = 0.4, -- a crouching monster gives much less warning
	-- A silent monster gives none. Seconds for the warnings to fade as it goes silent, and to come back after.
	SilentFadeTime = 6,
	SilentReturnTime = 1,
	Drone = { SoundId = "rbxassetid://9112795463", Volume = 0.45 },
	-- Two low thumps to a beat. Someone bleeding out hears their own heart instead.
	Heartbeat = {
		SoundId = "rbxassetid://9119882039",
		Region = NumberRange.new(0.03, 0.6), -- the part of the sound to play
		PlaybackSpeed = 0.75,
		Volume = 1,
		SecondThumpVolume = 0.7,
		ThumpGap = 0.2, -- seconds
		StartsAt = 0.25, -- of full dread
		BeatsPerMinute = NumberRange.new(58, 135),
	},
	DreadSaturation = -0.25, -- added at full dread
	DreadContrast = 0.04,

	-- Angles in degrees.
	SwayAngle = 0.25, -- standing still
	SwaySpeed = 0.35,
	DreadSwayAngle = 0.5, -- added at full dread
	StepAngle = 0.35, -- at walking speed
	StepsPerStud = 0.11,

	-- Lights, or anything with lights inside, tagged FlickerLight.
	FlickerDistance = 55, -- from the monster to the light
}
