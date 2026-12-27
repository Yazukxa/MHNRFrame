-- What makes the monster's avatar frightening. Drawn on each player's own screen, over whatever the avatar wears.
return {
	IsEnabled = true,

	Darkness = 0.6, -- 1 is a solid black shape
	DarknessColor = Color3.fromRGB(8, 6, 7),

	EyeColor = Color3.fromRGB(236, 232, 214),
	EyeSize = 0.13, -- the rest are shares of the head's size
	EyeSpread = 0.17,
	EyeHeight = 0.12,
	-- Its eyes shut while it is silent, or they would give it away in the dark.

	-- Its head jerks to one side and back.
	TwitchInterval = NumberRange.new(2.5, 8),
	TwitchTime = 0.22,
	TwitchAngle = 38, -- degrees
	TwitchRepeatChance = 0.45, -- of another straight after
}
