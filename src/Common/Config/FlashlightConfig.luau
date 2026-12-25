-- The survivors' flashlight. The monster sees it as well.
return {
	Range = 58,
	Angle = 52,
	Brightness = 2.6,
	Color = Color3.fromRGB(255, 236, 206),

	-- It dies near the real monster, and now and then for no reason. A silent monster does not affect it.
	FailDistance = 35,
	FailChance = 0.12, -- each second within that distance
	FailCooldown = 70,
	FailDuration = NumberRange.new(5, 10),
	RetryChance = 0.25, -- of each press bringing it back sooner
	StutterTime = 0.5, -- before it goes out
	FlickerDistance = 40, -- it is unsteady while the monster is this close
	PressInterval = 0.15,
}
