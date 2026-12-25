return {
	ModelName = "Monster", -- a rig in Server/Assets; without one the player's avatar is made R6, to fit the animations, and scaled up
	Scale = 1.35,

	WalkSpeed = 19,
	JumpHeight = 16,
	CrouchSpeed = 9,
	CarrySpeedMultiplier = 0.8,
	DragSpeedMultiplier = 0.9,

	RushSpeed = 46,
	RushDuration = 2.5,
	RushCooldown = 8,

	Reach = 9,
	ReachAngle = 70, -- degrees to either side of where the monster is facing
	GrabCooldown = 1.5,

	AttackDamage = 35,
	AttackCooldown = 0.9,
	RipHoldDuration = 0.7, -- how long a torn off limb stays in the hand
	KnockbackSpeed = 40,
	KnockbackDuration = 1.2,

	SpikeModelName = "HandSpike", -- a part in Server/Assets, pointing down; without one a plain spike is made
	SpikeLength = 3,
	SpikeGrowDuration = 0.25,
	SpikeCooldown = 0.6,
	SpikeDamage = 50,
	SpikeReach = 12,
	SpikeBleedRate = 4, -- health a second
	SpikeBleedDuration = 10,

	ThrowReleaseTime = 0.9, -- when the Throw animation lets go
	ThrowSpeed = 45, -- away from the monster
	ThrowLift = 140, -- upwards, about 50 studs high; landing always kills
	ThrowMaxAirTime = 8, -- anyone still falling after this is let off
}
