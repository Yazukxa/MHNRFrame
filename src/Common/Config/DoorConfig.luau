-- Doors, the furniture that blocks them, and what it takes the monster to get through.
return {
	SwingDuration = 0.7,
	BurstDuration = 0.18, -- when the monster forces it
	RattleTime = 1.2, -- before a blocked door can be tried again
	Cooldown = 0.25, -- after a swing, before the door can be used again
	PromptDistance = 6, -- short, so that helping someone who lies next to a door comes first
	DefaultOpenAngle = 90, -- for a door without the OpenAngle attribute

	-- A door that cannot move because something stands against it.
	BlockDepth = 5, -- how far through the doorway a piece counts, both sides together

	Monster = {
		HitsToBreak = 4, -- on a barricade
		RushHits = 2, -- how many of those a rush is worth
		Reach = 10,
		ReachAngle = 70, -- degrees to either side of where it is facing
		HitDelay = 0.25, -- when a swing connects
		BurstReach = 5.5, -- a door this close opens by itself while it rushes or has someone
	},

	Furniture = {
		PushSpeed = 6,
		PromptDistance = 6,
		LoseDistance = 5, -- further from where they hold it than this, and they lose their grip
		Force = 60000,
		TurnSpeed = 2.5, -- radians a second
		SettleTime = 2, -- the longest it can keep sliding or falling once let go
		DragSoundInterval = 0.8,
		DebrisLifetime = 6,
		DebrisSpeed = 28,
		RespawnTime = 90, -- before a broken piece is back where the map had it
	},
}
