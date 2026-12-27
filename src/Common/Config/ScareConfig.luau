-- What scares a survivor when nothing is really there, and when. The point is that they can never tell.
return {
	IsEnabled = true, -- false stops the random ones; the scare command still works, and the scares command switches it in game

	-- Seconds of calm before the next one. Chances out of all of these, so a quiet stretch can end at once or drag on.
	Calm = {
		{ Weight = 12, Seconds = NumberRange.new(4, 9) }, -- before they have settled down
		{ Weight = 55, Seconds = NumberRange.new(35, 80) },
		{ Weight = 33, Seconds = NumberRange.new(90, 200) },
	},
	StartDelay = NumberRange.new(30, 60), -- after spawning
	SkipChance = 0.15, -- nothing happens after all
	-- After the real monster was near. A chase needs no help. A silent monster counts as not being there, or the quiet
	-- would give it away.
	ThreatDistance = 45,
	CalmAfterThreat = NumberRange.new(12, 35),

	-- Tension builds from 0 to 1, brings scares closer together, and has to be high for a big one.
	TensionTime = 240, -- seconds to fill
	AloneTension = 1.5, -- how much faster with nobody near
	AloneDistance = 25,
	DarkTension = 1.4, -- without a flashlight
	BigTension = 0.6,
	BigGap = 150, -- seconds between big ones, at least
	TensionAfterBig = 0.1,

	-- The last few are never repeated, and each one played makes that one less likely.
	Memory = 3,
	Wear = 0.35,

	-- Weight 0 keeps one out of the random mix. It can still be set off with the scare command.
	Scares = {
		HouseDoor = { Weight = 10 }, -- a door creaks open or slams with nobody near it, for everyone
		Lights = { Weight = 7, IsBig = true }, -- they die one after the other, towards the player, for everyone
		StepsOverhead = { Weight = 12 },
		StepsBehind = { Weight = 10 }, -- they walk when you walk, and stop one step late
		StepsOutside = { Weight = 14 }, -- only while hiding
		Knock = { Weight = 7 },
		Thud = { Weight = 9 },
		Whisper = { Weight = 5 },
		FalseDread = { Weight = 8 }, -- the heartbeat and the drone, with no monster
		Flashlight = { Weight = 6 },
		Glimpse = { Weight = 6 }, -- a figure at the edge of sight, gone when looked at
		BehindYou = { Weight = 5, IsBig = true }, -- a figure right there when you turn around

		-- Of the forest and the air. These work on their own as mood, whether or not anything follows.
		Lightning = { Weight = 6 }, -- far off, for everyone, with the thunder later
		ColdSpot = { Weight = 8 }, -- a room turns cold and blue, and breath shows
		FogBank = { Weight = 7 },
		Hush = { Weight = 8 }, -- every insect stops at once
		EyesInTrees = { Weight = 9 },
		TwigSnap = { Weight = 12 },
		BirdsBurst = { Weight = 6 },
		DistantScream = { Weight = 4 },
	} :: { [string]: { Weight: number, IsBig: boolean? } },

	House = {
		RequestGap = 8, -- seconds between what one player can set off
		SharedGap = 5, -- and between any two for everyone
		DoorDistance = NumberRange.new(10, 45),
		DoorClearance = 9, -- no survivor may be closer to the door than this
		CreakDuration = NumberRange.new(2.2, 3.2),
		SlamDuration = 0.16,
		SlamChance = 0.6, -- of an open door slamming rather than creaking shut
	},
	Lights = {
		Radius = 45,
		Height = 9, -- up or down, so other floors stay lit
		StepTime = 0.55, -- between one light and the next
		MaxSpread = 4.5, -- seconds from the first to the last
		DarkTime = NumberRange.new(6, 14),
		ReturnTime = 0.6, -- of stuttering as they come back
	},
	Steps = {
		FloorHeight = 14, -- to the floor above
		OverheadInterval = NumberRange.new(0.72, 0.95),
		OverheadVolume = 0.9,
		BehindInterval = 0.55,
		BehindDistance = 8,
		BehindVolume = 0.4,
	},
	FalseDread = { Level = 0.75, RiseTime = 7, HoldTime = NumberRange.new(4, 11), FallTime = 1.5 },
	Glimpse = {
		Distance = NumberRange.new(16, 42),
		Angle = NumberRange.new(14, 34), -- degrees from the middle of the screen
		SeenAngle = 9, -- looked at straight on
		SeenTime = 0.25,
		VanishDistance = 12,
		MaxTime = 4,
	},
	BehindYou = {
		TurnAngle = 100, -- degrees
		WaitTime = 9, -- if they never look, nothing was there
		Distance = 9,
		ShowTime = 0.4,
	},
	Lightning = {
		Exposure = 1.7,
		IndoorDim = 0.65, -- how much of it a roof keeps out
		RiseTime = 0.09,
		FallTime = 0.45,
		SecondFlashDelay = 0.5, -- keep this and FallTime up: fast flashing can harm people with epilepsy
		ThunderDelay = NumberRange.new(2, 5),
	},
	ColdSpot = { FadeTime = 3, Time = NumberRange.new(9, 16) },
	FogBank = { FadeTime = 8, Time = NumberRange.new(20, 40) },
	Hush = { Time = NumberRange.new(10, 22) },
	Eyes = {
		Distance = NumberRange.new(24, 44),
		Angle = NumberRange.new(8, 34),
		Height = NumberRange.new(3.6, 6.5),
		VanishDistance = 18,
		Time = NumberRange.new(5, 10),
		Color = Color3.fromRGB(214, 206, 168),
	},
	FigureDarkness = 0.92, -- 1 is a solid black shape

	-- The moment the real monster comes into view.
	Reveal = {
		IsEnabled = true,
		Distance = 55,
		Angle = 32, -- degrees from the middle of the screen
		SilentDistance = 25,
		SilentAngle = 14,
		UnseenTime = 12, -- it must have been out of sight this long
		Cooldown = 25, -- seconds between two, at least
		WeakestStrength = 0.45, -- at the full distance; 1 is face to face
		RiseTime = 0.07,
		FallTime = 1.3,
		FieldOfView = -22, -- added at its height
		Darkness = 0.75, -- closing in round it
		Saturation = -0.6,
		Contrast = 0.25,
		PreviewDistance = 12,
		PreviewTime = 1.4,
	},

	-- The moment the monster gets hold of you.
	Catch = {
		IsEnabled = true,
		Duration = 1.15,
		TurnTime = 0.12, -- for the view to be pulled round to its face
		FaceDistance = 2.4,
		FieldOfView = 48,
		LightBrightness = 1.6,
		Cooldown = 20, -- caught again sooner than this, only the sound plays
	},
}
