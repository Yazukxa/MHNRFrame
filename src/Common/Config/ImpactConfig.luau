return {
	MinStrength = 0.25, -- weaker blood than this, such as slow bleeding, is not felt
	ShakeDistance = 40,
	ShakePerHit = 0.6,
	ShakeAngle = 7, -- degrees at the most
	ShakeSpeed = 14,
	ShakeDecay = 1.5, -- a second

	ScreenBloodDistance = 11,
	ScreenDropsPerHit = 16,
	MaxScreenDrops = 45,
	ScreenBloodDuration = 4,

	BleedOutTint = Color3.fromRGB(255, 150, 145),
	BleedOutBlur = 14,
	HeartbeatsPerSecond = 1.1,
}
