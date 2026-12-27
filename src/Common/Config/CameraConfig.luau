return {
	IsSurvivorFirstPerson = false, -- inside a hiding place they always are
	IsMonsterFirstPerson = true,
	-- How close and how far back the camera can go in third person. It starts at the furthest.
	SurvivorZoom = NumberRange.new(5, 10),
	MonsterZoom = NumberRange.new(9, 18),

	-- Where the eyes are, from the middle of the head, at normal size.
	EyeOffset = Vector3.new(0, 0.1, -0.45),
	-- Seconds the eyes take to follow the head through a lean or a lunge. Lower lets every step shake the view.
	EyeFollowTime = 0.18,
	HiddenParts = { "Head" }, -- of their own body, in first person; hats and hair go too

	-- In first person an item in the hand is held up where its owner can see it. Everyone else sees the arm hang.
	HeldItemArmAngle = 62, -- degrees up from hanging
	HeldItemArmFollow = 0.8, -- how much of the camera's look up or down the arm follows
	ArmRaiseSpeed = 12,

	-- How fast someone pushing furniture can turn, in radians a second, so a quick look round does not
	-- tear it out of their hands.
	PushingTurnSpeed = 1.6,
}
