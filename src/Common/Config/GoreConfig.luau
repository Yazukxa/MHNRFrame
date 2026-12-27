-- Roblox rates games on this. Full shows heavy realistic blood and dismemberment, so answer the
-- maturity questionnaire for that, which limits the game to age-checked players who are 18 or older.
return {
	Level = "Full",

	Levels = {
		Off = { BloodAmount = 0, HasStains = false, HasDismemberment = false },
		Light = { BloodAmount = 0.3, HasStains = false, HasDismemberment = false },
		Full = { BloodAmount = 1, HasStains = true, HasDismemberment = true },
	},

	BloodColor = Color3.fromRGB(125, 6, 6),

	MistTexture = "rbxasset://textures/particles/smoke_main.dds",
	MistParticles = 10,
	BurstDroplets = 45,
	PulseDroplets = 12,
	SpraySpeed = 45,
	PoolDiameter = 5,
	StumpBleedDuration = 6,
	LimbLaunchSpeed = 25,
	LimbsLostOnDeath = 1, -- limbs lost when a hit or a throw kills
}
