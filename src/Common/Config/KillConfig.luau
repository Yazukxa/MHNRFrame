-- The monster's kill moves. The finish key picks a random one that fits, never the same twice in a row.
-- To add one, copy an entry. An animation with the same name plays with it.
--
-- From:    "Held" for someone in the monster's hand, "Downed" for someone bleeding out in reach
-- IsSpike: whether it is used with the hand spike out or away
-- Hits:    what happens and when, in seconds from the start. The first hit is what kills them.
-- Effects: LeftArm, RightArm, LeftLeg, RightLeg and Head come off. CrushHead ruins the head where it is,
--          Torso tears it open, Halve takes the lower half away, None leaves no wound, and Blood
--          only draws more blood, for a blade coming back out or a second blow.
-- HeldUntil: on a hit that takes a piece off, when the monster lets go of it, in seconds from the start
return {
	Cooldown = 1,

	Kills = {
		HeadRip = { From = "Held", IsSpike = false, Duration = 1.6, Hits = { { Time = 1.1, Effect = "Head" } } },
		HeadCrush = { From = "Held", IsSpike = false, Duration = 1.8, Hits = { { Time = 1.2, Effect = "CrushHead" } } },
		NeckSnap = { From = "Held", IsSpike = false, Duration = 1.1, Hits = { { Time = 0.6, Effect = "None" } } },
		TearInHalf = { From = "Held", IsSpike = false, Duration = 2, Hits = { { Time = 1.4, Effect = "Halve" } } },
		ChestPunch = { From = "Held", IsSpike = false, Duration = 1.3, Hits = { { Time = 0.7, Effect = "Torso" } } },
		Dismantle = {
			From = "Held",
			IsSpike = false,
			Duration = 3,
			Hits = {
				{ Time = 0.6, Effect = "LeftArm" },
				{ Time = 1.2, Effect = "RightArm" },
				{ Time = 1.8, Effect = "LeftLeg" },
				{ Time = 2.4, Effect = "Head" },
			},
		},

		SpikeImpale = { From = "Held", IsSpike = true, Duration = 1.8, Hits = { { Time = 0.7, Effect = "Torso" } } },
		SpikeBehead = { From = "Held", IsSpike = true, Duration = 1.3, Hits = { { Time = 0.7, Effect = "Head" } } },
		SpikeSplit = { From = "Held", IsSpike = true, Duration = 1.6, Hits = { { Time = 0.9, Effect = "Halve" } } },

		HeadStomp = {
			From = "Downed",
			IsSpike = false,
			Duration = 1.2,
			Hits = { { Time = 0.6, Effect = "CrushHead" } },
		},
		ChestStomp = { From = "Downed", IsSpike = false, Duration = 1.2, Hits = { { Time = 0.6, Effect = "Torso" } } },
		SpikeSkewer = {
			From = "Downed",
			IsSpike = true,
			Duration = 1.3,
			Hits = { { Time = 0.6, Effect = "CrushHead" } },
		},
		SpikeCarve = {
			From = "Downed",
			IsSpike = true,
			Duration = 2,
			Hits = {
				{ Time = 0.5, Effect = "LeftArm" },
				{ Time = 1, Effect = "RightLeg" },
				{ Time = 1.5, Effect = "Torso" },
			},
		},
	},
}
