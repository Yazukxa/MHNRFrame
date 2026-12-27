local Types = require(script:FindFirstAncestor("MainModule").Types)

-- Every sound effect in the game, and what sets each one off. The sounds are Pro Sound Effects clips
-- from Roblox's Creator Store, which any experience may use.
--
-- To use your own instead, put a Sound with the cue's name in Assets/Sounds, or a Folder with that
-- name holding a few Sounds to pick between. Those play in place of the cue's Clips.
return {
	Volume = 1, -- of all of it at once

	-- When the monster starts a move. A kill that is not listed uses Kill.
	Moves = {
		Attack = { "Swing" },
		SpikeAttack = { "SpikeSwing" },
		SpikeOut = { "SpikeOut", "MonsterGrowl" },
		SpikeIn = { "SpikeIn" },
		Rush = { "MonsterRoar" },
		Carry = { "Grab", "MonsterGrowl" },
		Drag = { "Grab", "MonsterGrowl" },
		Throw = { "MonsterLunge" },
		Rip = { "MonsterGrowl" },
		ShakeOff = { "ShakeOff" },
		Staggered = { "MonsterGrowl" },
		Toppled = { "MonsterPain", "BodySmash" },
		Trapped = { "MonsterPain" },
		Skewer = { "MonsterLunge", "SpikeSwing" },
		Eject = { "MonsterLunge", "SpikePull" },
		Grapple = { "TendrilWhip" },
		GrappleSurface = { "TendrilGrab" },
		Slam = { "MonsterRoar" },
		SlamLand = { "GroundBreak" },
		Club = { "MonsterLunge", "Swing" },
		Stunned = { "MonsterPain" },

		Kill = { "MonsterLunge" },
		HeadRip = { "MonsterLunge", "BoneStrain" },
		HeadCrush = { "MonsterGrowl", "BoneStrain" },
		NeckSnap = { "MonsterGrowl", "BoneStrain" },
		TearInHalf = { "MonsterRoar", "BoneStrain" },
		Dismantle = { "MonsterRoar" },
		CheesePull = { "MonsterGrowl" },
		GroundSlam = { "MonsterRoar" },
	} :: { [string]: { string } },

	-- What the monster does not make while its silent mode is on. Hits, kills and roars still sound.
	Silenced = {
		MonsterFootstep = true,
		MonsterJump = true,
		MonsterLand = true,
		MonsterBreath = true,
		MonsterGrowl = true,
	} :: { [string]: boolean },

	-- When a move connects, on whoever it hits. A kill does this on every one of its hits, on top of
	-- the sound of the wound. A kill that is not listed uses Kill.
	Hits = {
		Attack = { "PunchHit" },
		SpikeAttack = { "SpikeHit" },
		Throw = { "Swing" },
		ThrowImpact = { "BodySmash" },
		Rush = { "BodySmash" },
		Skewer = { "SkeweredThrough" },
		Pin = { "PinnedDown" },
		PullFree = { "SpikePull" },
		Grapple = { "TendrilGrab" },
		Slam = { "BodySmash" },
		Club = { "BodySmash", "PunchHit" },

		Kill = { "WetBurst", "BloodSpurt", "WetGuts" },
		NeckSnap = { "NeckBroken" },
		GroundSlam = { "BodySmash", "Stomp" },
		Bite = { "BiteDown" },
		ChestPunch = { "PunchHit" },
		HeadStomp = { "Stomp" },
		ChestStomp = { "Stomp" },
		SpikeImpale = { "SpikeHit" },
		SpikeBehead = { "SpikeHit" },
		SpikeSplit = { "SpikeHit" },
		SpikeSkewer = { "SpikeHit" },
		SpikeCarve = { "SpikeHit" },
	} :: { [string]: { string } },

	-- When a body is torn up, whatever did it.
	Wounds = {
		Limb = { "LimbTorn" },
		Head = { "HeadTorn" },
		CrushHead = { "HeadCrushed" },
		Torso = { "TorsoBurst" },
		Halve = { "TornInHalf" },
	} :: { [string]: { string } },

	-- Seconds between each one, for the sounds that keep coming.
	Intervals = {
		MonsterBreath = NumberRange.new(4, 8),
		BodyDrag = NumberRange.new(1.1, 1.5),
		VictimChoke = NumberRange.new(2.5, 5),
		ClothStruggle = NumberRange.new(0.5, 1.2),
		KillScream = NumberRange.new(0.1, 0.3),
		PinnedGroan = NumberRange.new(2, 4.5),
		RunBreath = NumberRange.new(2, 4),
		MuffledCry = NumberRange.new(1.5, 3.5),
	},

	-- What the sounds of flesh and bone go through together.
	Gore = {
		FullVolumeDistance = 14, -- studs
		LowGain = 5, -- in decibels, for weight
		MidGain = 0,
		HighGain = 3, -- for wetness
		Distortion = 0.12,
		-- Evens out all the layers of a big wound, so they stay loud without breaking up.
		Threshold = -14,
		Ratio = 5,
		MakeupGain = 4,
	},
	-- How far everything outdoors drops away under gore, and how many seconds it takes to come back.
	Hush = { Threshold = -35, Ratio = 12, Release = 2.5 },

	WalkStride = 6, -- studs between the monster's footsteps
	RushStride = 9,
	CrouchVolume = 0.35,
	BodyFallMinSpeedLoss = 14,
	-- What a hand over the mouth takes out of a cry, in decibels.
	MuffledHighGain = -50,
	MuffledMidGain = -18,

	-- Volume:   of the whole cue. 1 is normal, and 1.5 is about as loud as it can go cleanly
	-- Distance: in studs, how far away it can be heard; without one it plays for the listener only
	-- Speed:    picked at random each time, so repeats do not sound the same. Lower is deeper
	-- Rise:     how many times faster and higher it has become by its end
	-- IsFading: it dies away to nothing by its end
	-- IsGore:   it gets the bass and grit in Gore, and hushes the outdoors
	-- Gap:      the least time in seconds between two of them
	-- Clips:    one is picked at random, never the same twice in a row. From and To cut out the part
	--           that is used, and Volume makes them all equally loud
	-- Also:     other cues that play with it, and how many seconds later each one starts. A list plays
	--           it several times
	Cues = {
		-- The monster
		MonsterFootstep = {
			Volume = 0.55,
			Distance = 110,
			Speed = NumberRange.new(0.92, 1.05),
			Clips = {
				{ Id = 9114081009, From = 0.02, To = 0.6, Volume = 2.04 },
				{ Id = 9114080859, From = 0, To = 0.6, Volume = 2.14 },
				{ Id = 9114078861, From = 0.02, To = 0.7, Volume = 1.26 },
				{ Id = 9114080709, From = 0.04, To = 0.7, Volume = 2.16 },
				{ Id = 9114078783, From = 0.01, To = 0.7, Volume = 1.27 },
				{ Id = 9114079130, From = 0, To = 0.7, Volume = 1.35 },
				{ Id = 9114076848, From = 0.03, To = 1, Volume = 1.54 },
			},
		},
		MonsterJump = {
			Volume = 0.4,
			Distance = 60,
			Speed = NumberRange.new(0.8, 0.9),
			Clips = {
				{ Id = 9126014082, From = 0.05, To = 0.45, Volume = 1.55 },
				{ Id = 9120728815, From = 0.08, To = 0.5, Volume = 0.72 },
			},
		},
		MonsterLand = {
			Volume = 0.8,
			Distance = 130,
			Speed = NumberRange.new(0.8, 0.95),
			Clips = {
				{ Id = 9113535217, From = 0.02, To = 0.6, Volume = 0.79 },
				{ Id = 9113535176, From = 0, To = 0.7, Volume = 0.65 },
				{ Id = 9113524237, From = 0.02, To = 0.5, Volume = 0.45 },
				{ Id = 9113525391, From = 0.08, To = 0.7, Volume = 0.63 },
			},
		},
		MonsterBreath = {
			Volume = 0.35,
			Distance = 45,
			Speed = NumberRange.new(0.9, 1),
			Clips = {
				{ Id = 9113984056, From = 0.15, To = 1.6, Volume = 5.00 },
				{ Id = 9113984056, From = 2.35, To = 4.3, Volume = 5.00 },
				{ Id = 9113984054, From = 0.15, To = 1.7, Volume = 6.00 },
				{ Id = 9113984054, From = 2.2, To = 3.9, Volume = 6.00 },
				{ Id = 9113983944, From = 2.4, To = 4.3, Volume = 4.25 },
			},
		},
		MonsterGrowl = {
			Gap = 2,
			Volume = 0.7,
			Distance = 120,
			Speed = NumberRange.new(0.85, 0.95),
			Clips = {
				{ Id = 9113971531, From = 0.03, To = 1.6, Volume = 1.77 },
				{ Id = 9113973119, From = 0.08, To = 0.95, Volume = 0.79 },
				{ Id = 9113973128, From = 0.08, To = 1.15, Volume = 0.67 },
				{ Id = 9125470306, From = 0.1, To = 1.1, Volume = 0.80 },
				{ Id = 9125470377, From = 0.05, To = 1.9, Volume = 0.92 },
				{ Id = 9125470318, From = 0.05, To = 2.1, Volume = 0.91 },
				{ Id = 9113972977, From = 0.18, To = 1.7, Volume = 1.37 },
			},
		},
		MonsterRoar = {
			Volume = 1,
			Distance = 260,
			Speed = NumberRange.new(0.88, 0.96),
			Clips = {
				{ Id = 9113985604, From = 0.05, To = 3.2, Volume = 1.22 },
				{ Id = 9113985717, From = 0.03, To = 3.15, Volume = 0.99 },
				{ Id = 9113985598, From = 0.08, To = 3.1, Volume = 1.62 },
				{ Id = 9116302511, From = 0.05, To = 1.4, Volume = 0.60 },
			},
		},
		MonsterLunge = {
			Volume = 0.8,
			Distance = 150,
			Speed = NumberRange.new(0.85, 0.95),
			Clips = {
				{ Id = 9116302323, From = 0, To = 1.2, Volume = 0.83 },
				{ Id = 9125629224, From = 0.4, To = 1.5, Volume = 0.59 },
				{ Id = 9125629454, From = 0.38, To = 1.6, Volume = 0.53 },
			},
		},
		MonsterDie = {
			Volume = 1,
			Distance = 260,
			Speed = NumberRange.new(0.85, 0.9),
			Clips = {
				{ Id = 9113987603, From = 0.6, To = 3.5, Volume = 0.65 },
			},
		},
		Swing = {
			Volume = 0.5,
			Distance = 60,
			Speed = NumberRange.new(0.85, 1),
			Clips = {
				{ Id = 9120728815, From = 0.08, To = 0.5, Volume = 0.72 },
				{ Id = 9120729007, From = 0.06, To = 0.5, Volume = 0.67 },
				{ Id = 9120728883, From = 0.08, To = 0.5, Volume = 0.60 },
				{ Id = 9120729339, From = 0.07, To = 0.5, Volume = 0.69 },
				{ Id = 9120729412, From = 0.09, To = 0.5, Volume = 0.59 },
			},
		},
		PunchHit = {
			Volume = 1.2,
			Distance = 100,
			Speed = NumberRange.new(0.78, 0.92),
			Also = { GoreBoom = 0, BoneSnap = 0.01 },
			Clips = {
				{ Id = 9116483571, From = 0.05, To = 0.6, Volume = 0.95 },
				{ Id = 9116484665, From = 0.06, To = 0.6, Volume = 1.02 },
				{ Id = 9116484667, From = 0.05, To = 0.6, Volume = 0.89 },
				{ Id = 9116482367, From = 0.06, To = 0.5, Volume = 1.34 },
				{ Id = 9116481543, From = 0.06, To = 0.6, Volume = 1.11 },
				{ Id = 9114483029, From = 0.12, To = 0.6, Volume = 1.03 },
			},
		},
		SpikeSwing = {
			Volume = 0.5,
			Distance = 60,
			Speed = NumberRange.new(0.95, 1.1),
			Clips = {
				{ Id = 9126014008, From = 0.06, To = 0.45, Volume = 0.92 },
				{ Id = 9126014082, From = 0.05, To = 0.45, Volume = 1.55 },
				{ Id = 9120972321, From = 0.05, To = 0.45, Volume = 2.18 },
				{ Id = 9120972323, From = 0.04, To = 0.45, Volume = 4.02 },
			},
		},
		SpikeHit = {
			Volume = 1.2,
			Distance = 80,
			Speed = NumberRange.new(0.92, 1.05),
			Also = { WetBurst = 0.01, BloodSpurt = { 0.05, 0.35 }, WetGuts = 0.15 },
			IsGore = true,
			Clips = {
				{ Id = 9116197520, From = 0, To = 0.5, Volume = 1.05 },
				{ Id = 9116197517, From = 0.01, To = 0.5, Volume = 2.21 },
				{ Id = 9125619589, From = 0.05, To = 0.4, Volume = 1.53 },
				{ Id = 9125619609, From = 0.08, To = 0.45, Volume = 1.66 },
				{ Id = 9125619811, From = 0.11, To = 0.5, Volume = 1.59 },
				{ Id = 9116486279, From = 0, To = 0.8, Volume = 1.89 },
			},
		},
		SpikeOut = {
			Volume = 0.8,
			Distance = 60,
			Speed = NumberRange.new(0.85, 0.95),
			Also = { FleshTear = 0, BoneStrain = 0.05 },
			Clips = {
				{ Id = 9119990452, From = 0.1, To = 0.8, Volume = 1.27 },
				{ Id = 9119990151, From = 0.12, To = 0.95, Volume = 2.07 },
				{ Id = 9119990528, From = 0.28, To = 1.2, Volume = 2.70 },
			},
		},
		SpikeIn = {
			Volume = 0.7,
			Distance = 50,
			Speed = NumberRange.new(0.9, 1),
			Clips = {
				{ Id = 9119990100, From = 0.55, To = 1.1, Volume = 3.25 },
				{ Id = 9119990123, From = 0.68, To = 1.2, Volume = 3.80 },
				{ Id = 9119990151, From = 0.12, To = 0.95, Volume = 2.07 },
			},
		},
		Grab = {
			Volume = 0.7,
			Distance = 60,
			Speed = NumberRange.new(0.9, 1.05),
			Clips = {
				{ Id = 9113482690, From = 0, To = 0.4, Volume = 0.54 },
				{ Id = 9113482967, From = 0, To = 0.5, Volume = 0.77 },
				{ Id = 9113482981, From = 0.16, To = 0.7, Volume = 3.26 },
				{ Id = 9116258584, From = 0, To = 0.5, Volume = 0.52 },
				{ Id = 9116258730, From = 0, To = 0.4, Volume = 0.68 },
				{ Id = 9116258802, From = 0, To = 0.4, Volume = 0.49 },
			},
		},
		BodyDrag = {
			Volume = 0.5,
			Distance = 60,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9118766000, From = 0.6, To = 2.35, Volume = 4.59 },
				{ Id = 9118767462, From = 3.9, To = 5.6, Volume = 1.64 },
				{ Id = 9113464694, From = 0.05, To = 1.3, Volume = 6.00 },
			},
		},
		Stomp = {
			Volume = 0.9,
			Distance = 100,
			Speed = NumberRange.new(0.8, 0.9),
			Also = { MonsterLand = 0, GoreBoom = 0 },
			Clips = {
				{ Id = 9114523358, From = 0, To = 0.4, Volume = 3.00 },
				{ Id = 9114523612, From = 0, To = 0.4, Volume = 1.72 },
				{ Id = 9114523161, From = 0, To = 0.4, Volume = 2.07 },
				{ Id = 9114523345, From = 0, To = 0.4, Volume = 3.63 },
			},
		},
		-- Gore
		BoneSnap = {
			Volume = 1.2,
			Distance = 90,
			Speed = NumberRange.new(0.9, 1.05),
			IsGore = true,
			Clips = {
				{ Id = 9113542208, From = 0.1, To = 0.5, Volume = 0.96 },
				{ Id = 9113542363, From = 0.09, To = 0.5, Volume = 1.10 },
				{ Id = 9113542098, From = 0.06, To = 0.5, Volume = 1.00 },
				{ Id = 9113542386, From = 0.08, To = 0.85, Volume = 1.09 },
				{ Id = 9113542557, From = 0.02, To = 0.5, Volume = 1.05 },
				{ Id = 9113538605, From = 0.28, To = 0.8, Volume = 1.19 },
			},
		},
		BoneStrain = {
			Volume = 1.2,
			Distance = 60,
			Speed = NumberRange.new(0.9, 1),
			Also = { WetGuts = 0.2 },
			Clips = {
				{ Id = 9119560493, From = 0.38, To = 1.6, Volume = 2.72 },
				{ Id = 9119560180, From = 0.04, To = 1.3, Volume = 2.96 },
				{ Id = 9119558965, From = 0.05, To = 1.7, Volume = 3.78 },
				{ Id = 9119559515, From = 0.4, To = 1.95, Volume = 2.84 },
				{ Id = 9113734494, From = 1.4, To = 2.9, Volume = 2.13 },
				{ Id = 9113734496, From = 0.9, To = 2.8, Volume = 2.35 },
			},
		},
		FleshTear = {
			Volume = 1.5,
			Distance = 90,
			Speed = NumberRange.new(0.78, 0.92),
			IsGore = true,
			Clips = {
				{ Id = 9116485421, From = 1.72, To = 2.4, Volume = 0.96 },
				{ Id = 9116485404, From = 1.28, To = 2.2, Volume = 0.62 },
				{ Id = 9116485400, From = 1, To = 2.4, Volume = 2.92 },
			},
		},
		Splat = {
			Volume = 1.2,
			Distance = 80,
			Speed = NumberRange.new(0.85, 1),
			IsGore = true,
			Clips = {
				{ Id = 9120572784, From = 0.08, To = 0.7, Volume = 2.13 },
				{ Id = 9120572970, From = 0.02, To = 0.5, Volume = 1.67 },
				{ Id = 9114741339, From = 0.55, To = 1.3, Volume = 1.58 },
				{ Id = 9114741337, From = 0.56, To = 1.6, Volume = 1.57 },
				{ Id = 9114741340, From = 0.56, To = 1.6, Volume = 0.76 },
			},
		},
		WetGuts = {
			Volume = 1,
			Distance = 60,
			Speed = NumberRange.new(0.85, 1),
			Gap = 0.2,
			IsGore = true,
			Clips = {
				{ Id = 9113607821, From = 0.55, To = 2.3, Volume = 1.19 },
				{ Id = 9113607285, From = 0.5, To = 2.2, Volume = 1.28 },
				{ Id = 9114447546, From = 0.3, To = 2.1, Volume = 0.55 },
				{ Id = 9113464921, From = 0.2, To = 2, Volume = 2.92 },
			},
		},
		-- The monster's reach, spike and slam
		MonsterPain = {
			Volume = 1.2,
			Distance = 220,
			Speed = NumberRange.new(1.12, 1.25),
			Gap = 1,
			Clips = {
				{ Id = 9113980512, From = 2.8, To = 5.2, Volume = 1.70 },
				{ Id = 9113980507, From = 3.6, To = 5.6, Volume = 1.27 },
				{ Id = 9113980507, From = 6, To = 8.2, Volume = 1.07 },
			},
		},
		SkeweredThrough = {
			Also = {
				SpikeHit = 0,
				FleshTear = { 0.03, 0.14 },
				BoneCrunch = 0.05,
				GutsSpill = 0.3,
				BloodDribble = { 0.9, 1.7, 2.6 },
			},
		},
		SpikePull = {
			Also = {
				FleshTear = { 0, 0.08 },
				WetBurst = 0.04,
				ArterySpray = 0.12,
				GutsSpill = 0.25,
			},
		},
		PinnedDown = {
			Also = {
				BodySmash = 0,
				RockBreak = 0.01,
				SpikeHit = 0.02,
				BoneCrunch = 0.05,
				BloodDribble = { 0.8, 1.6, 2.5 },
			},
		},
		TendrilWhip = {
			Volume = 1,
			Distance = 100,
			Speed = NumberRange.new(0.75, 0.88),
			Also = { SpikeOut = 0 },
			Clips = {
				{ Id = 9126211237, From = 0.1, To = 0.7, Volume = 1.63 },
				{ Id = 9120663217, From = 0.36, To = 0.8, Volume = 1.36 },
				{ Id = 9120660402, From = 0.5, To = 1, Volume = 1.54 },
			},
		},
		TendrilGrab = {
			Also = {
				Splat = 0,
				Grab = 0.01,
				TendrilReel = 0.08,
			},
		},
		TendrilReel = {
			Volume = 0.9,
			Distance = 80,
			Speed = NumberRange.new(0.75, 0.85),
			Rise = 1.4,
			Also = { WetGuts = 0.05 },
			IsGore = true,
			Clips = {
				{ Id = 9125886201, From = 0.04, To = 1, Volume = 1.01 },
				{ Id = 9118745995, From = 0.1, To = 1.7, Volume = 3.36 },
			},
		},
		RockBreak = {
			Volume = 1.1,
			Distance = 160,
			Speed = NumberRange.new(0.7, 0.85),
			Clips = {
				{ Id = 9118614718, From = 0.15, To = 2.4, Volume = 0.75 },
				{ Id = 9118612945, From = 0.09, To = 2.2, Volume = 0.95 },
			},
		},
		DeepBlast = {
			Volume = 1.3,
			Distance = 260,
			Speed = NumberRange.new(0.55, 0.65),
			Clips = {
				{ Id = 9114362625, From = 0, To = 1.8, Volume = 3.28 },
				{ Id = 9114362918, From = 0.04, To = 1.8, Volume = 2.78 },
				{ Id = 9114362114, From = 0, To = 1.2, Volume = 2.90 },
			},
		},
		GroundBreak = {
			Also = {
				DeepBlast = 0,
				MonsterLand = 0,
				RockBreak = 0.02,
			},
		},

		-- Fighting back
		ClimbOn = {
			Also = {
				BodyFall = 0,
				Grab = 0.04,
				ClothStruggle = { 0.15, 0.5 },
			},
		},
		ShakeOff = {
			Volume = 0.9,
			Distance = 130,
			Speed = NumberRange.new(0.95, 1.1),
			Gap = 0.3,
			Also = { ClothStruggle = 0.05 },
			Clips = {
				{ Id = 9114628818, From = 0.05, To = 1.1, Volume = 1.78 },
				{ Id = 9114628818, From = 0.9, To = 2, Volume = 1.68 },
				{ Id = 9114630281, From = 0.05, To = 1, Volume = 1.70 },
				{ Id = 9114630281, From = 0.9, To = 2, Volume = 1.93 },
			},
		},
		StruggleFree = {
			Volume = 0.8,
			Distance = 60,
			Speed = NumberRange.new(0.9, 1.05),
			Also = { ClothStruggle = { 0, 0.2 }, Swing = 0.15 },
			Clips = {
				{ Id = 9113834018, From = 0.02, To = 0.8, Volume = 2.42 },
				{ Id = 9113835659, From = 0.05, To = 0.7, Volume = 4.28 },
			},
		},
		WeaponHit = {
			Volume = 1.2,
			Distance = 110,
			Speed = NumberRange.new(0.8, 0.95),
			Also = { GoreBoom = 0, Splat = 0.02 },
			Clips = {
				{ Id = 9113500510, From = 0.01, To = 0.6, Volume = 2.04 },
				{ Id = 9113500380, From = 0, To = 0.6, Volume = 2.12 },
				{ Id = 9113500863, From = 0, To = 0.5, Volume = 1.93 },
				{ Id = 9113500760, From = 0, To = 0.6, Volume = 2.16 },
				{ Id = 9125380872, From = 0.59, To = 0.8, Volume = 1.45 },
			},
		},
		WeaponBreak = {
			Volume = 1,
			Distance = 90,
			Speed = NumberRange.new(0.85, 1),
			Clips = {
				{ Id = 9120801590, From = 0, To = 0.9, Volume = 0.81 },
				{ Id = 9120965777, From = 0, To = 0.6, Volume = 1.00 },
				{ Id = 9126242477, From = 0.18, To = 1, Volume = 1.32 },
				{ Id = 9113581977, From = 0.24, To = 0.8, Volume = 1.30 },
			},
		},
		FlareLight = {
			Volume = 1,
			Distance = 70,
			Speed = NumberRange.new(1.1, 1.25),
			Clips = {
				{ Id = 9118882814, From = 0.27, To = 1.3, Volume = 3.56 },
			},
		},
		-- About 12 seconds. It stops early if the part it plays from is destroyed.
		FlareBurn = {
			Also = {
				FlareHiss = { 0, 6 },
				FlareCrackle = { 0, 4, 8 },
			},
		},
		FlareHiss = {
			Volume = 0.35,
			Distance = 60,
			Speed = NumberRange.new(1.08, 1.1),
			Clips = {
				{ Id = 9120591870, From = 0.28, To = 6.9, Volume = 1.71 },
			},
		},
		FlareCrackle = {
			Volume = 0.7,
			Distance = 60,
			Speed = NumberRange.new(1.15, 1.25),
			Clips = {
				{ Id = 9114447275, From = 0.3, To = 5.2, Volume = 3.67 },
			},
		},
		TrapSet = {
			Volume = 0.8,
			Distance = 45,
			Speed = NumberRange.new(0.9, 1),
			Also = { TrapClick = 1.4 },
			Clips = {
				{ Id = 9118046160, From = 0.14, To = 1.5, Volume = 1.48 },
				{ Id = 9118047334, From = 0.08, To = 1.5, Volume = 1.99 },
				{ Id = 9118048125, From = 0.06, To = 1.5, Volume = 2.02 },
			},
		},
		TrapClick = {
			Volume = 0.9,
			Distance = 45,
			Speed = NumberRange.new(0.8, 0.9),
			Clips = {
				{ Id = 9125921116, From = 0.22, To = 0.6, Volume = 1.45 },
			},
		},
		TrapSnap = {
			Volume = 1.3,
			Distance = 130,
			Speed = NumberRange.new(0.8, 0.92),
			Also = { TrapClick = 0, BoneCrunch = 0.02, FleshTear = 0.03, BloodSpurt = 0.1 },
			Clips = {
				{ Id = 9116650995, From = 0, To = 0.7, Volume = 0.95 },
				{ Id = 9126268045, From = 0, To = 0.7, Volume = 1.03 },
				{ Id = 9116719662, From = 0.98, To = 1.8, Volume = 1.00 },
			},
		},

		-- Doors and furniture
		DoorOpen = {
			Volume = 0.8,
			Distance = 70,
			Speed = NumberRange.new(0.82, 0.95),
			Also = { DoorLatch = 0 },
			Clips = {
				{ Id = 9120839010, From = 0.1, To = 1.95, Volume = 9.00 },
				{ Id = 9120839174, From = 0.05, To = 1.2, Volume = 9.00 },
				{ Id = 9120839364, From = 0.12, To = 1.8, Volume = 9.00 },
				{ Id = 9120839599, From = 0.76, To = 2.1, Volume = 9.00 },
			},
		},
		DoorClose = {
			Volume = 0.8,
			Distance = 80,
			Speed = NumberRange.new(0.85, 0.95),
			Also = { DoorLatch = 0.05 },
			Clips = {
				{ Id = 9114135971, From = 0.19, To = 0.7, Volume = 1.75 },
				{ Id = 9114153270, From = 0.34, To = 0.9, Volume = 2.26 },
			},
		},
		DoorLatch = {
			Volume = 0.5,
			Distance = 45,
			Speed = NumberRange.new(0.9, 1),
			Clips = {
				{ Id = 9114142431, From = 0, To = 0.3, Volume = 9.00 },
				{ Id = 9114142417, From = 0, To = 0.3, Volume = 9.00 },
			},
		},
		DoorRattle = {
			Volume = 0.8,
			Distance = 70,
			Speed = NumberRange.new(0.9, 1.05),
			Clips = {
				{ Id = 9114138011, From = 0.23, To = 1.1, Volume = 4.52 },
				{ Id = 9114138202, From = 0.25, To = 0.9, Volume = 1.13 },
				{ Id = 9114138854, From = 0.1, To = 0.9, Volume = 6.00 },
				{ Id = 9114138574, From = 0.32, To = 1.4, Volume = 3.85 },
				{ Id = 9114138479, From = 0.3, To = 1.1, Volume = 5.79 },
			},
		},
		DoorPound = {
			Volume = 1.3,
			Distance = 150,
			Speed = NumberRange.new(0.7, 0.82),
			Also = { FurnitureJolt = 0.03 },
			Clips = {
				{ Id = 9114129572, From = 0.08, To = 0.8, Volume = 2.10 },
				{ Id = 9114129182, From = 0.04, To = 0.7, Volume = 1.84 },
				{ Id = 9114129185, From = 0.06, To = 0.7, Volume = 2.06 },
				{ Id = 9114129370, From = 0.09, To = 0.7, Volume = 1.81 },
			},
		},
		DoorSmash = {
			Volume = 1.3,
			Distance = 180,
			Speed = NumberRange.new(0.75, 0.88),
			Also = { DoorPound = 0, DoorSplinter = 0.06 },
			Clips = {
				{ Id = 9120961670, From = 0.75, To = 1.6, Volume = 1.13 },
				{ Id = 9120961746, From = 0.59, To = 1.2, Volume = 1.15 },
				{ Id = 9126242455, From = 0.28, To = 1, Volume = 1.62 },
				{ Id = 9126242263, From = 0.88, To = 1.4, Volume = 1.86 },
			},
		},
		DoorSplinter = {
			Volume = 1,
			Distance = 120,
			Speed = NumberRange.new(0.85, 1),
			Clips = {
				{ Id = 9120805690, From = 0.03, To = 0.7, Volume = 3.15 },
				{ Id = 9120805470, From = 0.17, To = 0.7, Volume = 2.04 },
				{ Id = 9120804807, From = 0, To = 1, Volume = 2.65 },
				{ Id = 9120804993, From = 0.1, To = 1.5, Volume = 2.01 },
				{ Id = 9120805175, From = 0.07, To = 1, Volume = 2.17 },
			},
		},
		FurnitureDrag = {
			Volume = 0.8,
			Distance = 90,
			Speed = NumberRange.new(0.68, 0.76),
			Clips = {
				{ Id = 9119199705, From = 0.12, To = 0.8, Volume = 2.62 },
				{ Id = 9119199370, From = 0.17, To = 0.9, Volume = 2.19 },
				{ Id = 9119199344, From = 0.15, To = 0.85, Volume = 2.70 },
				{ Id = 9119199727, From = 0.11, To = 0.85, Volume = 3.65 },
				{ Id = 9119199952, From = 0.1, To = 1, Volume = 3.03 },
				{ Id = 9119198713, From = 0.16, To = 0.85, Volume = 4.22 },
			},
		},
		FurnitureJolt = {
			Volume = 0.8,
			Distance = 90,
			Speed = NumberRange.new(0.75, 0.9),
			Clips = {
				{ Id = 9125567401, From = 0.03, To = 0.6, Volume = 1.38 },
				{ Id = 9125567482, From = 0, To = 0.6, Volume = 2.69 },
				{ Id = 9125567277, From = 0.02, To = 0.7, Volume = 2.64 },
				{ Id = 9125567505, From = 0.02, To = 0.6, Volume = 1.37 },
				{ Id = 9125567327, From = 0, To = 0.6, Volume = 1.50 },
			},
		},

		-- Haunting the house
		HauntStep = {
			Volume = 0.8,
			Distance = 60,
			Speed = NumberRange.new(0.6, 0.68),
			Also = { FloorCreak = 0.12 },
			Clips = {
				{ Id = 9113481039, From = 0, To = 0.5, Volume = 3.85 },
				{ Id = 9113481994, From = 0.07, To = 0.8, Volume = 3.23 },
				{ Id = 9113535176, From = 0, To = 0.8, Volume = 1.45 },
			},
		},
		FloorCreak = {
			Volume = 0.6,
			Distance = 45,
			Speed = NumberRange.new(0.75, 0.9),
			Clips = {
				{ Id = 9114493757, From = 0.14, To = 0.95, Volume = 3.83 },
				{ Id = 9114496277, From = 0.3, To = 0.7, Volume = 9.00 },
				{ Id = 9114495966, From = 0.2, To = 1.1, Volume = 9.00 },
			},
		},
		HauntKnock = { Also = { WoodKnock = { 0, 0.8, 1.6 } } },
		WoodKnock = {
			Volume = 0.9,
			Distance = 80,
			Speed = NumberRange.new(0.72, 0.76),
			Clips = {
				{ Id = 9120918492, From = 0, To = 0.35, Volume = 1.43 },
				{ Id = 9120918492, From = 0.68, To = 1.05, Volume = 1.40 },
			},
		},
		HauntThud = {
			Volume = 1,
			Distance = 110,
			Speed = NumberRange.new(0.6, 0.7),
			Clips = {
				{ Id = 9114543259, From = 0.7, To = 1.15, Volume = 0.50 },
				{ Id = 9114543350, From = 0.66, To = 1.2, Volume = 1.30 },
				{ Id = 9113526471, From = 0.25, To = 0.9, Volume = 1.40 },
			},
		},
		HauntCreak = {
			Volume = 0.7,
			Distance = 70,
			Speed = NumberRange.new(0.82, 0.92),
			Clips = {
				{ Id = 9114145395, From = 2, To = 4.3, Volume = 10.00 },
				{ Id = 9114145202, From = 1.5, To = 3.8, Volume = 10.00 },
				{ Id = 9120838961, From = 3, To = 4.95, Volume = 10.00 },
			},
		},
		HauntSlam = {
			Volume = 1.3,
			Distance = 160,
			Speed = NumberRange.new(0.72, 0.82),
			Also = { DoorPound = 0, DoorLatch = 0.04 },
			Clips = {
				{ Id = 9114135971, From = 0.19, To = 0.7, Volume = 1.75 },
				{ Id = 9114153270, From = 0.34, To = 0.9, Volume = 2.26 },
			},
		},
		LightDie = {
			Volume = 0.6,
			Distance = 60,
			Speed = NumberRange.new(1, 1.2),
			IsFading = true,
			Also = { BulbPop = 0.02 },
			Clips = {
				{ Id = 9116276288, From = 0, To = 0.4, Volume = 0.88 },
				{ Id = 9116275998, From = 0.4, To = 0.9, Volume = 0.74 },
				{ Id = 9116279339, From = 0, To = 0.4, Volume = 2.45 },
			},
		},
		BulbPop = {
			Volume = 0.4,
			Distance = 60,
			Speed = NumberRange.new(1.1, 1.3),
			Clips = {
				{ Id = 9114592716, From = 0.39, To = 0.8, Volume = 2.28 },
				{ Id = 9114592237, From = 0.5, To = 0.8, Volume = 1.71 },
			},
		},

		-- Hiding, and the flashlight
		HideDoor = {
			Volume = 0.35,
			Distance = 30,
			Speed = NumberRange.new(0.9, 1),
			Also = { DoorLatch = 0.7 },
			Clips = {
				{ Id = 9120839174, From = 0.5, To = 1.2, Volume = 9.00 },
				{ Id = 9120839364, From = 0.9, To = 1.8, Volume = 9.00 },
			},
		},
		HideBreath = {
			Volume = 0.3,
			Distance = 22,
			Speed = NumberRange.new(0.85, 0.95),
			Clips = {
				{ Id = 9125572110, From = 0.36, To = 1.6, Volume = 2.59 },
				{ Id = 9125572989, From = 0.5, To = 1.6, Volume = 3.75 },
				{ Id = 9113586144, From = 0.05, To = 0.6, Volume = 9.00 },
			},
		},
		HideGasp = {
			Volume = 0.6,
			Distance = 40,
			Speed = NumberRange.new(1, 1.1),
			Clips = {
				{ Id = 9125572450, From = 0.06, To = 0.7, Volume = 2.05 },
				{ Id = 9125572759, From = 0.02, To = 0.7, Volume = 4.17 },
				{ Id = 9114029789, From = 0, To = 0.7, Volume = 1.22 },
			},
		},
		FlashlightClick = {
			Volume = 0.35,
			Distance = 25,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9114480271, From = 0.17, To = 0.35, Volume = 6.00 },
				{ Id = 9114480269, From = 0.11, To = 0.35, Volume = 6.00 },
			},
		},
		FlashlightFail = {
			Volume = 0.45,
			Distance = 35,
			Speed = NumberRange.new(1, 1.15),
			IsFading = true,
			Clips = {
				{ Id = 9114235460, From = 0.18, To = 1.2, Volume = 1.61 },
				{ Id = 9114235503, From = 0.27, To = 0.9, Volume = 2.12 },
			},
		},

		-- Stings, inside one player's head. Their clips are turned down so that all the layers of one
		-- together stay under full volume, so keep each Volume here at 1 or less.
		HauntWhisper = {
			Volume = 0.6,
			Speed = NumberRange.new(0.8, 0.92),
			Clips = {
				{ Id = 9114228524, From = 0.13, To = 1.9, Volume = 3.96 },
				{ Id = 9126213993, From = 0.26, To = 2.1, Volume = 3.29 },
				{ Id = 9126214321, From = 0.45, To = 2.1, Volume = 2.72 },
				{ Id = 9126213995, From = 0.22, To = 1.8, Volume = 4.31 },
				{ Id = 9126214611, From = 0.34, To = 2, Volume = 4.69 },
			},
		},
		GlimpseSting = {
			Volume = 1,
			Speed = NumberRange.new(0.6, 0.66),
			IsFading = true,
			Clips = {
				{ Id = 9120574812, From = 0.2, To = 1.2, Volume = 0.72 },
				{ Id = 9120574824, From = 0.4, To = 1.4, Volume = 0.45 },
				{ Id = 9120575099, From = 0.1, To = 1.1, Volume = 0.59 },
			},
		},
		BehindSting = {
			Volume = 1,
			Speed = NumberRange.new(0.8, 0.88),
			IsFading = true,
			Also = { StingBoom = 0 },
			Clips = {
				{ Id = 9117323309, From = 0.09, To = 1.6, Volume = 0.75 },
				{ Id = 9117323019, From = 0.03, To = 1.4, Volume = 0.85 },
				{ Id = 9117323053, From = 0.06, To = 1.1, Volume = 0.93 },
			},
		},
		CatchSting = {
			Volume = 1,
			Speed = NumberRange.new(0.9, 0.95),
			IsFading = true,
			Also = { StingBoom = 0, StingScream = 0 },
			Clips = {
				{ Id = 9117323309, From = 0.09, To = 1.6, Volume = 0.52 },
				{ Id = 9117323076, From = 0.06, To = 1.6, Volume = 0.76 },
			},
		},
		StingBoom = {
			Volume = 1,
			Speed = NumberRange.new(0.7, 0.75),
			IsFading = true,
			Clips = {
				{ Id = 9119661508, From = 0.14, To = 1.3, Volume = 0.47 },
				{ Id = 9119661511, From = 0.11, To = 1.3, Volume = 0.48 },
			},
		},
		StingScream = {
			Volume = 1,
			Speed = NumberRange.new(1.05, 1.15),
			IsFading = true,
			Clips = {
				{ Id = 9114195817, From = 0.13, To = 1.8, Volume = 0.67 },
			},
		},

		-- The forest and the weather
		HauntLeafStep = {
			Volume = 0.6,
			Distance = 60,
			Speed = NumberRange.new(0.72, 0.85),
			Clips = {
				{ Id = 9114518245, From = 0.15, To = 1, Volume = 1.11 },
				{ Id = 9114518070, From = 0.26, To = 1, Volume = 1.66 },
				{ Id = 9114518070, From = 0.95, To = 1.7, Volume = 1.66 },
				{ Id = 9114576507, From = 0.2, To = 0.85, Volume = 3.65 },
				{ Id = 9114576507, From = 0.8, To = 1.6, Volume = 3.23 },
				{ Id = 9114576499, From = 0.36, To = 1, Volume = 2.90 },
				{ Id = 9114576499, From = 1.2, To = 1.9, Volume = 2.90 },
			},
		},
		TwigSnap = {
			Volume = 0.9,
			Distance = 90,
			Speed = NumberRange.new(0.72, 0.88),
			Clips = {
				{ Id = 9120258724, From = 0.12, To = 0.6, Volume = 1.74 },
				{ Id = 9120258937, From = 0.92, To = 1.4, Volume = 1.22 },
				{ Id = 9119232293, From = 0.8, To = 1.2, Volume = 1.73 },
				{ Id = 9120258936, From = 0.85, To = 1.6, Volume = 1.36 },
				{ Id = 9119232605, From = 0.34, To = 0.8, Volume = 1.87 },
				{ Id = 9120259141, From = 1.02, To = 1.7, Volume = 1.36 },
			},
		},
		BirdsBurst = {
			Volume = 0.9,
			Distance = 140,
			Speed = NumberRange.new(0.92, 1.05),
			Clips = {
				{ Id = 9125738421, From = 0.62, To = 2.5, Volume = 4.11 },
				{ Id = 9125738773, From = 1.8, To = 5.8, Volume = 5.52 },
				{ Id = 9125739071, From = 0.68, To = 5, Volume = 9.00 },
			},
		},
		Thunder = {
			Volume = 0.6,
			Speed = NumberRange.new(0.68, 0.78),
			Clips = {
				{ Id = 9120018216, From = 0.15, To = 5.2, Volume = 5.28 },
				{ Id = 9120016245, From = 0.25, To = 5.1, Volume = 4.45 },
				{ Id = 9120017674, From = 0.2, To = 4.9, Volume = 4.37 },
				{ Id = 9120017048, From = 0.45, To = 6, Volume = 6.00 },
				{ Id = 9120017929, From = 0.15, To = 6.4, Volume = 4.75 },
			},
		},
		ColdGust = {
			Volume = 0.45,
			Speed = NumberRange.new(0.92, 1),
			IsFading = true,
			Clips = {
				{ Id = 9114229142, From = 0.4, To = 4.4, Volume = 7.46 },
				{ Id = 9114229167, From = 0.5, To = 4.5, Volume = 9.00 },
				{ Id = 9114229144, From = 0.35, To = 4.4, Volume = 9.00 },
			},
		},

		-- A survivor's own breath, in their own head
		ExhaustedBreath = {
			Volume = 0.7,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9114556683, From = 0.45, To = 3.3, Volume = 1.59 },
				{ Id = 9114556648, From = 0.55, To = 3.7, Volume = 1.03 },
				{ Id = 9125572110, From = 0.36, To = 3.2, Volume = 3.18 },
			},
		},
		HurtBreath = {
			Volume = 0.5,
			Speed = NumberRange.new(0.95, 1.02),
			Clips = {
				{ Id = 9120659004, From = 0.2, To = 2.8, Volume = 10.00 },
				{ Id = 9120659004, From = 1.95, To = 4.6, Volume = 10.00 },
				{ Id = 9120658787, From = 0.1, To = 2.6, Volume = 10.00 },
				{ Id = 9120658787, From = 1.45, To = 4.4, Volume = 10.00 },
			},
		},

		-- The layers that wounds are built from
		GoreBoom = {
			Volume = 1.2,
			Distance = 140,
			Speed = NumberRange.new(0.7, 0.85),
			IsGore = true,
			Clips = {
				{ Id = 9120769331, From = 0.2, To = 1.1, Volume = 0.66 },
				{ Id = 9120769456, From = 0.85, To = 1.6, Volume = 0.70 },
				{ Id = 9113535176, From = 0, To = 0.8, Volume = 1.45 },
			},
		},
		WetBurst = {
			Volume = 1.4,
			Distance = 110,
			Speed = NumberRange.new(0.75, 0.92),
			IsGore = true,
			Clips = {
				{ Id = 9119228445, From = 0, To = 1.1, Volume = 0.83 },
				{ Id = 9113469906, From = 0.05, To = 1.3, Volume = 0.96 },
				{ Id = 9119229504, From = 0.3, To = 1, Volume = 0.55 },
				{ Id = 9114741191, From = 0.25, To = 0.8, Volume = 0.95 },
				{ Id = 9114741340, From = 0.56, To = 1.6, Volume = 0.96 },
			},
		},
		BoneCrunch = {
			Volume = 1.3,
			Distance = 110,
			Speed = NumberRange.new(0.8, 0.95),
			IsGore = true,
			Clips = {
				{ Id = 9113542694, From = 0, To = 0.9, Volume = 1.55 },
				{ Id = 9113538757, From = 0, To = 0.6, Volume = 1.76 },
				{ Id = 9113540587, From = 0, To = 0.6, Volume = 2.58 },
				{ Id = 9119560549, From = 0.4, To = 1.4, Volume = 2.86 },
				{ Id = 9119559515, From = 0.4, To = 1.4, Volume = 3.04 },
			},
		},
		GutsSpill = {
			Volume = 1.1,
			Distance = 70,
			Speed = NumberRange.new(0.75, 0.92),
			IsGore = true,
			Clips = {
				{ Id = 9120113238, From = 0.3, To = 2.4, Volume = 1.65 },
				{ Id = 9120113238, From = 2.4, To = 4.6, Volume = 1.65 },
				{ Id = 9114447920, From = 0, To = 1.2, Volume = 0.95 },
				{ Id = 9114447793, From = 1.1, To = 3.4, Volume = 0.95 },
				{ Id = 9119560549, From = 3, To = 5.6, Volume = 2.97 },
			},
		},
		ArterySpray = {
			Volume = 0.9,
			Distance = 60,
			Speed = NumberRange.new(0.8, 0.95),
			IsGore = true,
			Clips = {
				{ Id = 9119991930, From = 0.2, To = 1.7, Volume = 1.00 },
				{ Id = 9113464670, From = 1.58, To = 2.2, Volume = 0.63 },
				{ Id = 9113464462, From = 0, To = 0.5, Volume = 1.24 },
			},
		},
		BloodDribble = {
			Volume = 0.7,
			Distance = 40,
			Speed = NumberRange.new(0.8, 1),
			IsGore = true,
			Clips = {
				{ Id = 9120573803, From = 0.75, To = 1.25, Volume = 2.83 },
				{ Id = 9120574159, From = 1.4, To = 2.1, Volume = 1.85 },
				{ Id = 9120573800, From = 0.2, To = 0.6, Volume = 4.52 },
				{ Id = 9120574509, From = 0.8, To = 1.4, Volume = 6.00 },
			},
		},
		BiteDown = {
			Also = {
				FleshTear = 0,
				BoneCrunch = 0.02,
				WetBurst = 0.04,
				BloodSpurt = { 0.12, 0.3 },
				WetGuts = 0.15,
			},
		},
		NeckBroken = { Also = { BoneSnap = 0, BoneCrunch = { 0.015, 0.14 }, GoreBoom = 0.01 } },
		LimbTorn = {
			Also = {
				FleshTear = { 0, 0.06 },
				BoneCrunch = 0.02,
				GoreBoom = 0.03,
				WetBurst = 0.05,
				BloodSpurt = { 0.12, 0.45, 0.85, 1.3 },
				GutsSpill = 0.3,
				BloodDribble = { 1.2, 2, 2.9 },
			},
		},
		HeadTorn = {
			Also = {
				FleshTear = { 0, 0.07 },
				BoneCrunch = { 0.02, 0.12 },
				GoreBoom = 0.03,
				WetBurst = 0.05,
				ArterySpray = 0.12,
				GutsSpill = 0.35,
				BloodSpurt = { 0.55, 0.9, 1.4 },
				BloodDribble = { 1.5, 2.3, 3.2 },
			},
		},
		HeadCrushed = {
			Also = {
				GoreBoom = 0,
				HeadCrush = 0,
				BoneCrunch = { 0.01, 0.09 },
				WetBurst = 0.03,
				Splat = 0.07,
				GutsSpill = 0.25,
				BloodSpurt = { 0.3, 0.8 },
				GibSplat = { 0.5, 0.8 },
				BloodDribble = { 1.3, 2.2 },
			},
		},
		TorsoBurst = {
			Also = {
				GoreBoom = 0,
				WetBurst = 0,
				BoneCrunch = 0.02,
				FleshTear = 0.04,
				Splat = 0.08,
				ArterySpray = 0.15,
				GutsSpill = 0.2,
				GibSplat = { 0.45, 0.7 },
				BloodDribble = { 1.4, 2.1, 3 },
			},
		},
		FleshStretch = {
			Volume = 1,
			Distance = 90,
			Speed = NumberRange.new(1.19, 1.23), -- with this Rise, about 1.6 seconds, as long as the stretch
			Rise = 1.9,
			Also = { Grab = 0, WetGuts = 0.1 },
			Clips = {
				{ Id = 9118744535, From = 0.5, To = 3.3, Volume = 1.66 },
				{ Id = 9118744535, From = 3.55, To = 6.3, Volume = 1.66 },
			},
		},
		TornInHalf = {
			Also = {
				FleshTear = { 0, 0.1 },
				BoneCrunch = { 0.02, 0.16 },
				GoreBoom = 0.05,
				WetBurst = 0.08,
				Splat = 0.14,
				ArterySpray = 0.25,
				GutsSpill = { 0.2, 1.4 },
				BloodSpurt = { 0.5, 0.9, 1.4 },
				GibSplat = { 0.6, 0.9, 1.2 },
				BloodDribble = { 1.8, 2.6, 3.4 },
			},
		},
		HeadCrush = {
			Volume = 1.5,
			Distance = 100,
			Speed = NumberRange.new(0.75, 0.88),
			IsGore = true,
			Clips = {
				{ Id = 9120572784, From = 0.08, To = 0.7, Volume = 2.13 },
				{ Id = 9120572959, From = 0.06, To = 0.75, Volume = 1.98 },
				{ Id = 9119229504, From = 0.3, To = 1, Volume = 0.29 },
			},
		},
		BloodSpurt = {
			Volume = 0.8,
			Distance = 50,
			Speed = NumberRange.new(0.9, 1.1),
			Gap = 0.08,
			IsGore = true,
			Clips = {
				{ Id = 9113464577, From = 0.27, To = 1, Volume = 1.30 },
				{ Id = 9113464670, From = 1.58, To = 2.2, Volume = 0.50 },
				{ Id = 9119512683, From = 0.12, To = 0.7, Volume = 1.31 },
				{ Id = 9119512857, From = 0.11, To = 0.7, Volume = 1.26 },
			},
		},
		BloodDrip = {
			Volume = 0.3,
			Distance = 25,
			Speed = NumberRange.new(0.9, 1.1),
			Clips = {
				{ Id = 9113463629, From = 0.96, To = 1.3, Volume = 6.00 },
				{ Id = 9113464198, From = 0.6, To = 1, Volume = 1.98 },
				{ Id = 9113463763, From = 1.37, To = 1.7, Volume = 3.73 },
				{ Id = 9113464190, From = 0.3, To = 0.6, Volume = 3.65 },
				{ Id = 9113463910, From = 0.95, To = 1.4, Volume = 1.92 },
			},
		},
		GibSplat = {
			Volume = 0.7,
			Distance = 45,
			Speed = NumberRange.new(0.9, 1.15),
			Gap = 0.06,
			Clips = {
				{ Id = 9114631768, From = 0.73, To = 1.2, Volume = 1.32 },
				{ Id = 9114631918, From = 0.05, To = 0.7, Volume = 4.85 },
				{ Id = 9120649423, From = 0.11, To = 0.5, Volume = 2.84 },
				{ Id = 9126209045, From = 0.14, To = 0.5, Volume = 1.83 },
			},
		},
		BodyFall = {
			Volume = 0.7,
			Distance = 70,
			Speed = NumberRange.new(0.9, 1.05),
			Clips = {
				{ Id = 9113469292, From = 0.26, To = 0.8, Volume = 0.47 },
				{ Id = 9113470178, From = 0.08, To = 0.5, Volume = 0.49 },
				{ Id = 9113470180, From = 0.1, To = 1.1, Volume = 0.84 },
				{ Id = 9113480915, From = 0.07, To = 0.7, Volume = 0.75 },
				{ Id = 9113480917, From = 0.09, To = 0.36, Volume = 1.19 },
			},
		},
		BodySmash = {
			Volume = 1.3,
			Distance = 130,
			Speed = NumberRange.new(0.85, 0.95),
			Also = { GoreBoom = 0, BoneCrunch = 0.02, WetBurst = 0.04 },
			IsGore = true,
			Clips = {
				{ Id = 9113535176, From = 0, To = 0.7, Volume = 0.65 },
				{ Id = 9113525391, From = 0.08, To = 0.7, Volume = 0.63 },
				{ Id = 9116488438, From = 0.19, To = 0.9, Volume = 1.37 },
				{ Id = 9116487603, From = 0.17, To = 0.9, Volume = 0.92 },
				{ Id = 9116488391, From = 0.19, To = 0.9, Volume = 1.30 },
			},
		},
		-- Everyone else
		VictimHurt = {
			Volume = 0.6,
			Distance = 110,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9125650883, From = 0.1, To = 0.6, Volume = 0.44 },
				{ Id = 9125651364, From = 0, To = 0.6, Volume = 1.05 },
				{ Id = 9125652443, From = 0.04, To = 0.6, Volume = 0.40 },
				{ Id = 9125652949, From = 0.02, To = 0.6, Volume = 0.83 },
				{ Id = 9125653559, From = 0.04, To = 0.6, Volume = 0.56 },
				{ Id = 9125652466, From = 0.09, To = 0.8, Volume = 0.88 },
				{ Id = 9125652963, From = 0.1, To = 0.9, Volume = 2.30 },
			},
		},
		VictimScream = {
			Volume = 0.8,
			Distance = 180,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9125652432, From = 0.07, To = 1.05, Volume = 0.71 },
				{ Id = 9125651083, From = 0.09, To = 1.4, Volume = 0.58 },
				{ Id = 9125651408, From = 0.1, To = 1.3, Volume = 0.47 },
				{ Id = 9125652666, From = 0.02, To = 0.8, Volume = 0.68 },
				{ Id = 9125652675, From = 0.02, To = 0.8, Volume = 0.84 },
				{ Id = 9125651079, From = 0.08, To = 0.8, Volume = 0.46 },
			},
		},
		VictimAgony = {
			Volume = 1.2,
			Distance = 200,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9116454870, From = 0.18, To = 1.8, Volume = 1.50 },
				{ Id = 9116454961, From = 0.57, To = 2.5, Volume = 2.29 },
				{ Id = 9116455270, From = 0.85, To = 2.5, Volume = 1.24 },
				{ Id = 9116455473, From = 0.56, To = 2.5, Volume = 3.33 },
			},
		},
		VictimGroan = {
			Volume = 0.5,
			Distance = 60,
			Speed = NumberRange.new(0.74, 0.82),
			IsFading = true,
			Clips = {
				{ Id = 9116454870, From = 0.18, To = 1.8, Volume = 1.50 },
				{ Id = 9116454961, From = 0.57, To = 2.5, Volume = 2.29 },
				{ Id = 9116455270, From = 0.85, To = 2.5, Volume = 1.24 },
				{ Id = 9116455473, From = 0.56, To = 2.5, Volume = 3.33 },
			},
		},
		VictimGasp = {
			Volume = 0.45,
			Distance = 45,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9114029789, From = 0, To = 0.9, Volume = 0.55 },
				{ Id = 9114029889, From = 0, To = 0.7, Volume = 0.78 },
				{ Id = 9114030290, From = 0, To = 0.7, Volume = 1.32 },
				{ Id = 9114030325, From = 0.5, To = 1.4, Volume = 0.66 },
				{ Id = 9114030432, From = 0.02, To = 0.8, Volume = 1.11 },
				{ Id = 9114029937, From = 0, To = 0.6, Volume = 2.58 },
			},
		},
		VictimChoke = {
			Volume = 0.55,
			Distance = 50,
			Speed = NumberRange.new(0.92, 1.02),
			Clips = {
				{ Id = 9114554185, From = 0.2, To = 2.9, Volume = 0.78 },
				{ Id = 9125583637, From = 0.25, To = 1.25, Volume = 3.73 },
				{ Id = 9120445207, From = 0, To = 0.6, Volume = 1.45 },
				{ Id = 9120445392, From = 0, To = 0.5, Volume = 0.81 },
			},
		},
		VictimDie = {
			Volume = 1.1,
			Distance = 80,
			Speed = NumberRange.new(0.85, 0.95),
			Clips = {
				{ Id = 9114554185, From = 0.2, To = 2.9, Volume = 0.83 },
				{ Id = 9120005520, From = 1, To = 2, Volume = 0.97 },
				{ Id = 9120005523, From = 0, To = 1.9, Volume = 2.11 },
				{ Id = 9120005523, From = 2.1, To = 4.2, Volume = 2.11 },
			},
		},

		VictimRelief = {
			Volume = 0.5,
			Distance = 40,
			Speed = NumberRange.new(0.95, 1.05),
			Clips = {
				{ Id = 9125572450, From = 0.1, To = 0.9, Volume = 1.05 },
				{ Id = 9125572759, From = 0, To = 0.7, Volume = 1.68 },
			},
		},
		ClothStruggle = {
			Volume = 0.4,
			Distance = 30,
			Speed = NumberRange.new(0.95, 1.1),
			Clips = {
				{ Id = 9113534108, From = 0.02, To = 0.65, Volume = 1.97 },
				{ Id = 9113823112, From = 0.18, To = 0.6, Volume = 2.49 },
				{ Id = 9113824050, From = 0.82, To = 1.3, Volume = 3.02 },
				{ Id = 9113823418, From = 0.26, To = 0.8, Volume = 2.87 },
				{ Id = 9113533010, From = 0, To = 0.5, Volume = 3.01 },
			},
		},
		MuffleGrab = {
			Volume = 0.5,
			Distance = 40,
			Speed = NumberRange.new(0.9, 1),
			Clips = {
				{ Id = 9113534863, From = 0, To = 0.5, Volume = 0.63 },
				{ Id = 9113482967, From = 0, To = 0.5, Volume = 0.77 },
			},
		},
		Bandage = {
			Volume = 0.5,
			Distance = 35,
			Speed = NumberRange.new(1, 1),
			Clips = {
				{ Id = 9113266071, From = 0.03, To = 2.6, Volume = 3.54 },
				{ Id = 9113266090, From = 0, To = 2.8, Volume = 4.59 },
			},
		},
		RunBreath = {
			Volume = 0.35,
			Distance = 35,
			Speed = NumberRange.new(1, 1.12),
			Clips = {
				{ Id = 9125572110, From = 0.35, To = 3.2, Volume = 1.68 },
				{ Id = 9125572989, From = 0.45, To = 2.5, Volume = 2.03 },
				{ Id = 9125573009, From = 2.3, To = 4.2, Volume = 3.90 },
			},
		},
		PanicBreath = {
			Volume = 0.8,
			Speed = NumberRange.new(1, 1.12),
			Clips = {
				{ Id = 9125572110, From = 0.35, To = 3.2, Volume = 1.68 },
				{ Id = 9125572989, From = 0.45, To = 2.5, Volume = 2.03 },
				{ Id = 9125573009, From = 2.3, To = 4.2, Volume = 3.90 },
			},
		},
		ShockHit = {
			Volume = 1.3,
			Speed = NumberRange.new(0.5, 0.55),
			Clips = {
				{ Id = 9120769331, From = 0.2, To = 1.6, Volume = 0.77 },
				{ Id = 9120769456, From = 0.85, To = 2, Volume = 0.82 },
			},
		},
		ShockRinging = {
			Volume = 0.7,
			Speed = NumberRange.new(0.74, 0.76),
			IsFading = true,
			Clips = {
				{ Id = 9125803999, From = 0.15, To = 3.3, Volume = 0.68 },
			},
		},
		Heartbeat = {
			Volume = 0.7,
			Speed = NumberRange.new(0.75, 0.75),
			Clips = {
				{ Id = 9119882039, From = 0.03, To = 0.6, Volume = 1.16 },
				{ Id = 9113042060, From = 0.03, To = 0.6, Volume = 1.72 },
			},
		},
	} :: { [string]: Types.SoundCue },
}
