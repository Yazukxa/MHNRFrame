return {
	Reach = 6,
	HoldDistance = 1.5, -- how far behind the victim the holder stands
	BreakDistance = 10,
	VictimSpeedMultiplier = 0.5,

	StrugglesToEscape = 10, -- jump presses
	StruggleInterval = 0.12, -- presses faster than this do not count
	EscapeCooldown = 4, -- how long someone waits after a victim breaks free of them

	-- The asset ids once published. While one is 0, Studio plays the unpublished animation with
	-- that name in Assets/Animations or AnimationRig. They fit R6 characters only.
	AnimationIds = {
		MuffleHold = 136729153022954,
		Muffled = 97903708373471,
	},
	FadeTime = 0.2,
}
