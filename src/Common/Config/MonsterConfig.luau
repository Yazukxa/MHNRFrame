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
	RushHitReach = 6,
	RushDamage = 15,
	RushKnockbackSpeed = 65,

	Reach = 9,
	ReachAngle = 70, -- degrees to either side of where the monster is facing
	GrabCooldown = 1.5,

	AttackDamage = 35,
	AttackCooldown = 0.9,
	RipHoldDuration = 0.7, -- how long a torn off limb stays in the hand
	KnockbackSpeed = 50,
	KnockbackDuration = 2, -- how long whoever is hit stays limp

	SpikeModelName = "HandSpike", -- a part in Server/Assets, pointing down; without one a plain spike is made
	SpikeLength = 3,
	SpikeGrowDuration = 0.25,
	SpikeCooldown = 0.6,
	SpikeDamage = 50,
	SpikeKnockbackSpeed = 22,
	SpikeReach = 12,
	SpikeBleedRate = 4, -- health a second
	SpikeBleedDuration = 10,

	SkewerDamage = 25,
	SkewerBleedDuration = 6,
	EjectReleaseTime = 0.25, -- when the Eject animation fires; PinConfig has the rest

	GrappleRange = 75,
	GrappleAimAngle = 14, -- how far off the aim someone can be and still be caught, in degrees
	GrappleCooldown = 7,
	GrappleWindup = 0.15, -- when the Grapple animation reaches out
	GrapplePullSpeed = 85, -- of someone being reeled in
	GrappleMaxPullTime = 1.6, -- longer than this and it loses them
	GrappleArriveDistance = 6,
	GrappleHaulSpeed = 95, -- of the monster, to a wall
	GrappleStopDistance = 6,

	SlamCooldown = 9,
	SlamLeapSpeed = 95,
	SlamLeapTime = 0.35,
	SlamDiveSpeed = 140,
	SlamForwardSpeed = 30,
	SlamMaxTime = 3,
	SlamRadius = 22,
	SlamDamage = 45, -- right under it, and less further out
	SlamKnockbackSpeed = 60,

	ClubCooldown = 1.1,
	ClubHitTime = 0.35, -- when the Club animation connects
	ClubReach = 12,
	ClubDamage = 40,
	ClubSelfDamage = 15, -- to whoever is being swung
	ClubKnockbackSpeed = 70,

	SilentSpeedMultiplier = 0.6,
	SilentCooldown = 4, -- before it can go silent again

	ThrowReleaseTime = 0.9, -- when the Throw animation lets go
	ThrowSpeed = 45, -- away from the monster
	ThrowLift = 140, -- upwards, about 50 studs high; landing always kills
	ThrowMaxAirTime = 8, -- anyone still falling after this is let off
}
