-- Roblox rates games on this. Full shows heavy realistic blood and dismemberment, so answer the
-- maturity questionnaire for that, which limits the game to age-checked players who are 18 or older.
return {
	Level = "Full",

	Levels = {
		Off = { BloodAmount = 0, HasStains = false, HasDismemberment = false },
		Light = { BloodAmount = 0.3, HasStains = false, HasDismemberment = false },
		Full = { BloodAmount = 1, HasStains = true, HasDismemberment = true },
	},

	BloodColor = Color3.fromRGB(110, 5, 5),
	BurstParticles = 60,
	StumpBleedDuration = 5,
	MaxStains = 80,
	StainLifetime = 60,
	LimbLaunchSpeed = 25,
	LimbsLostOnDeath = 1, -- limbs lost when a hit or a throw kills
}
