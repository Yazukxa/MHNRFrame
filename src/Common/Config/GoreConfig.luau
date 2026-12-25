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
	DriedBloodColor = Color3.fromRGB(48, 8, 5),
	DryDuration = 45,

	MistTexture = "rbxasset://textures/particles/smoke_main.dds",
	MistParticles = 10,
	BurstDroplets = 45,
	PulseDroplets = 12,
	MaxDroplets = 160, -- in the air at once
	SpraySpeed = 34,
	DropletGravity = 90, -- studs a second, each second
	PoolDiameter = 5,
	PoolDuration = 7,
	StumpBleedDuration = 6,
	MaxStains = 350,
	StainLifetime = 90,

	TwitchDuration = 3, -- how long a body twitches after death
	LimbLaunchSpeed = 25,
	LimbsLostOnDeath = 1, -- limbs lost when a hit or a throw kills
}
