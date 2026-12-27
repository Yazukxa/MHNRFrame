-- The monster's kill moves. The finish key picks a random one that fits, never the same twice in a row.
-- To add one, copy an entry. An animation with the same name plays with it.
--
-- From:    "Held" for someone in the monster's hand, "Downed" for someone bleeding out in reach
-- IsSpike: whether it is used with the hand spike out or away
-- Hits:    what happens and when, in seconds from the start. The first hit is what kills them,
--          unless it is a Stretch.
-- Effects: LeftArm, RightArm, LeftLeg, RightLeg and Head come off. CrushHead ruins the head where it is,
--          Torso tears it open, Halve takes the lower half away, Stretch pulls the legs away on a sheet of
--          flesh until the next hit; let go before that and they live. None leaves no wound, and Blood
--          only draws more blood, for a blade coming back out or a second blow.
-- Spray:   which way the blood goes, as the monster sees it: Up, Forward, Back, Left or Right. Every way without one.
-- From:    on a hit, the part it comes from: Head, or the torso without one
-- Amount:  how much blood, from 0 to 1
-- Chunks:  how many loose pieces fly off as well
-- HeldUntil: on a hit that takes a piece off, when the monster lets go of it, in seconds from the start
return {
	Cooldown = 1,

	Kills = {
		HeadRip = {
			From = "Held",
			IsSpike = false,
			Duration = 2.6,
			Hits = {
				{ Time = 1.7, Effect = "Head", Spray = "Up", From = "Head", Chunks = 5, HeldUntil = 2.35 },
			},
		},
		HeadCrush = {
			From = "Held",
			IsSpike = false,
			Duration = 2.8,
			Hits = {
				{ Time = 1.9, Effect = "CrushHead", From = "Head", Chunks = 6 },
				{ Time = 2.4, Effect = "Blood", Spray = "Left", From = "Head", Amount = 0.3 },
			},
		},
		NeckSnap = {
			From = "Held",
			IsSpike = false,
			Duration = 1.6,
			Hits = {
				{ Time = 0.8, Effect = "None" },
			},
		},
		TearInHalf = {
			From = "Held",
			IsSpike = false,
			Duration = 3,
			Hits = {
				{ Time = 2.1, Effect = "Halve", Chunks = 8 },
				{ Time = 2.5, Effect = "Blood", Chunks = 3 },
			},
		},
		CheesePull = {
			From = "Held",
			IsSpike = false,
			Duration = 3,
			Hits = {
				{ Time = 0.6, Effect = "Stretch" },
				{ Time = 2.2, Effect = "Halve", Chunks = 10 },
			},
		},
		ChestPunch = {
			From = "Held",
			IsSpike = false,
			Duration = 2.3,
			Hits = {
				{ Time = 0.8, Effect = "Torso", Spray = "Forward", Chunks = 6 },
				{ Time = 1.1, Effect = "Blood", Spray = "Forward" },
				{ Time = 1.35, Effect = "Blood", Spray = "Forward" },
				{ Time = 1.6, Effect = "Blood", Spray = "Back", Chunks = 3 },
			},
		},
		Dismantle = {
			From = "Held",
			IsSpike = false,
			Duration = 4.4,
			Hits = {
				{ Time = 0.9, Effect = "LeftArm", Spray = "Left", HeldUntil = 1.2 },
				{ Time = 1.75, Effect = "RightArm", Spray = "Right", HeldUntil = 2.05 },
				{ Time = 2.6, Effect = "LeftLeg", HeldUntil = 2.9 },
				{ Time = 3.6, Effect = "Head", Spray = "Up", From = "Head", Chunks = 5, HeldUntil = 4.1 },
			},
		},
		GroundSlam = {
			From = "Held",
			IsSpike = false,
			Duration = 2.6,
			Hits = {
				{ Time = 0.8, Effect = "CrushHead", From = "Head", Chunks = 8 },
				{ Time = 1.45, Effect = "Blood", Amount = 0.8, Chunks = 3 },
				{ Time = 2, Effect = "Blood", Amount = 0.8, Chunks = 4 },
			},
		},
		Bite = {
			From = "Held",
			IsSpike = false,
			Duration = 2.2,
			Hits = {
				{ Time = 0.7, Effect = "Blood", Spray = "Back", From = "Head", Amount = 1 },
				{ Time = 1, Effect = "Blood", Spray = "Left", From = "Head" },
				{ Time = 1.2, Effect = "Blood", Spray = "Right", From = "Head" },
				{ Time = 1.5, Effect = "Blood", Spray = "Back", From = "Head", Amount = 1, Chunks = 4 },
			},
		},
		SpikeImpale = {
			From = "Held",
			IsSpike = true,
			Duration = 2.8,
			Hits = {
				{ Time = 0.9, Effect = "Torso", Spray = "Forward", Chunks = 6 },
				{ Time = 1.5, Effect = "Blood", Spray = "Up" },
				{ Time = 2.15, Effect = "Blood", Spray = "Forward", Amount = 0.8, Chunks = 3 },
			},
		},
		SpikeBehead = {
			From = "Held",
			IsSpike = true,
			Duration = 1.8,
			Hits = {
				{ Time = 0.8, Effect = "Head", Spray = "Right", From = "Head" },
				{ Time = 1.3, Effect = "Blood", Spray = "Up", Amount = 0.8 },
			},
		},
		SpikeSplit = {
			From = "Held",
			IsSpike = true,
			Duration = 2.2,
			Hits = {
				{ Time = 1.1, Effect = "Halve", Chunks = 8 },
				{ Time = 1.35, Effect = "Blood", Spray = "Forward", Chunks = 3 },
			},
		},
		HeadStomp = {
			From = "Downed",
			IsSpike = false,
			Duration = 2.1,
			Hits = {
				{ Time = 0.7, Effect = "CrushHead", From = "Head", Chunks = 6 },
				{ Time = 1.1, Effect = "Blood", From = "Head", Chunks = 3 },
				{ Time = 1.5, Effect = "Blood", From = "Head", Chunks = 3 },
			},
		},
		ChestStomp = {
			From = "Downed",
			IsSpike = false,
			Duration = 2,
			Hits = {
				{ Time = 0.7, Effect = "Torso", Chunks = 7 },
				{ Time = 1.3, Effect = "Blood", Spray = "Up", Chunks = 2 },
			},
		},
		SpikeSkewer = {
			From = "Downed",
			IsSpike = true,
			Duration = 2.3,
			Hits = {
				{ Time = 0.7, Effect = "CrushHead", Spray = "Up", From = "Head", Chunks = 4 },
				{ Time = 1.05, Effect = "Blood", Spray = "Up", From = "Head" },
				{ Time = 1.35, Effect = "Blood", Spray = "Up", From = "Head" },
				{ Time = 1.7, Effect = "Blood", Spray = "Back", From = "Head", Amount = 0.8, Chunks = 3 },
			},
		},
		SpikeCarve = {
			From = "Downed",
			IsSpike = true,
			Duration = 2.8,
			Hits = {
				{ Time = 0.6, Effect = "LeftArm", Spray = "Left" },
				{ Time = 1.2, Effect = "RightLeg", Spray = "Right" },
				{ Time = 1.9, Effect = "Torso", Spray = "Up", Chunks = 6 },
				{ Time = 2.2, Effect = "Blood", Spray = "Back" },
			},
		},
	},
}
