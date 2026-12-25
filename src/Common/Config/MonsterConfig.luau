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

	ThrowSpeed = 95,
	ThrowLift = 25,
	ThrowStunDuration = 2.5,
	ImpactMinSpeedLoss = 35,
	ImpactDamagePerSpeed = 0.9,
}
