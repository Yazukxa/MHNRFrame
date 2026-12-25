-- What a survivor's body does to what they see and hear. Seen in first person. Nothing moves the camera around.
return {
	IsEnabled = true,
	FadeTime = 0.6, -- seconds for a change to come on

	FieldOfView = 70,
	RunFieldOfView = 7, -- added while running
	FearFieldOfView = -6, -- added when the monster is right there

	-- From 0 to 1, at their worst. They add up, to MaxDarkness.
	EdgeSize = 0.36,
	MaxDarkness = 0.85,
	TiredDarkness = 0.4, -- comes and goes with each breath
	HurtDarkness = 0.45, -- comes and goes with each heartbeat
	FearDarkness = 0.45,

	TiredBlur = 7,
	HurtBlur = 4,
	HurtSaturation = -0.45,
	FearContrast = 0.08,
	FearFarBlur = 0.4, -- everything further away than arm's length and a bit
	FearFocusDistance = 12,
	FearFocusRadius = 16,
	MuffleHigh = -14, -- decibels, when spent or badly hurt

	TiredFrom = 0.5, -- stamina below this starts to show
	BreathRate = NumberRange.new(0.32, 0.75), -- breaths a second, calm and spent
	HeartRate = 1.5, -- beats a second, badly hurt
	ExhaustedBreathInterval = NumberRange.new(3.4, 4),
	HurtBreathInterval = NumberRange.new(4, 7),

	-- A hurt head, from the character's BrainDamage attribute, 0 to 1. It comes and goes in slow waves.
	Brain = {
		WaveSpeed = 0.22,
		LowestWave = 0.35, -- how much is left between two waves
		Blur = 9,
		TintSpeed = 0.5,
		TintColors = { Color3.fromRGB(255, 214, 224), Color3.fromRGB(208, 240, 255) }, -- colour smears from one to the other
		Darkness = 0.4,

		DoubleDistance = 60, -- people and the monster are seen twice within this many studs
		DoubleCount = 3,
		DoubleOffset = 1.6, -- studs
		DoubleSpeed = 0.9,
		DoubleStrength = 0.55, -- how solid the second one is

		HearingFrom = 0.4, -- worse than this, hearing goes dull and rings
		MuffleHigh = -24,
		MuffleMid = -8,
		RingInterval = NumberRange.new(11, 22),
		BlackoutFrom = 0.75,
		BlackoutTime = 0.45, -- seconds, fading out and in
		BlackoutInterval = NumberRange.new(16, 34),
	},

	-- Breath in the cold air: always outside, and indoors when a room turns cold.
	Mist = { Distance = 45, IndoorAmount = 0.15 },
	DustRate = 14, -- specks a second around you, seen only where light falls on them
}
