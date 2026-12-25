return {
	IsSurvivorFirstPerson = true,
	IsMonsterFirstPerson = false, -- in third person it sees its own grabs and kills
	ThirdPersonZoom = NumberRange.new(9, 18), -- how close and how far back that camera can go

	-- Where the eyes are, from where Roblox puts the camera, at normal size.
	EyeOffset = Vector3.new(0, -0.3, -0.35),
	HiddenParts = { "Head" }, -- of their own body, in first person; hats and hair go too

	-- An item in the hand is held up where its owner can see it. Everyone else sees the arm hang.
	HeldItemArmAngle = 62, -- degrees up from hanging
	HeldItemArmFollow = 0.8, -- how much of the camera's look up or down the arm follows
	ArmRaiseSpeed = 12,

	-- How fast someone pushing furniture can turn, in radians a second, so a quick look round does not
	-- tear it out of their hands.
	PushingTurnSpeed = 1.6,
}
