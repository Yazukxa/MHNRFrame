return {
	Duration = 30, -- seconds a downed victim has left
	LostLimbMultiplier = 0.6, -- each limb lost leaves them this much of the time they had
	DownedHealth = 0.25, -- of full health, draining to nothing as they bleed out
	OverkillDamage = 45, -- a hit this far past their last health kills outright

	ReviveHoldDuration = 4,
	ReviveDistance = 8,
	RevivedHealth = 0.4,

	BloodInterval = 1,

	-- What it does to their own sight.
	VisionTint = Color3.fromRGB(255, 150, 145),
	VisionBlur = 14,
	HeartbeatsPerSecond = 1.1,
}
