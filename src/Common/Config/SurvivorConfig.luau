-- Everyone who is not the monster, and the test dummies.
return {
	WalkSpeed = 12,
	RunSpeed = 17.5, -- the monster walks at 19
	Scale = 0.8, -- of an avatar's normal height, with the same proportions; 1 is full size

	-- Running uses it up, and so do swinging and hopping on the monster. Players only, not dummies.
	Stamina = {
		RunDuration = 7, -- seconds of running, from full to empty
		RecoverDuration = 14, -- seconds from empty to full
		RecoverDelay = 1.2, -- after using any, before it starts coming back
		ExhaustedUntil = 0.35, -- once it is empty they cannot run until it is back to this
		ExhaustedMultiplier = 0.8, -- of their walking speed meanwhile
		SwingCost = 0.18,
		HopCost = 0.25,
	},

	-- How badly hurt they are, worst first. The character's HurtLevel is 1 for the last of these and counts up.
	Hurt = {
		{ Health = 0.3, SpeedMultiplier = 0.65 }, -- of their full health, and of their speed below it
		{ Health = 0.6, SpeedMultiplier = 0.85 },
	},

	-- What carrying each item does to their speed.
	CarryMultipliers = { Weapon = 0.93, Flare = 1, BearTrap = 0.82 } :: { [string]: number },
}
