-- How survivors fight back. Nothing here kills the monster: it slows it, blinds it or stops it for a while.
return {
	StunImmunity = 6, -- seconds after a stun before survivors can cause another
	PressInterval = 0.1, -- presses of the struggle key faster than this do not count

	-- Hopping on the monster. Riders lose their grip over time, and faster while it shakes.
	Climb = {
		Reach = 9,
		SlowMultiplier = 0.82, -- of the monster's speed, for each rider
		GripDuration = 14, -- seconds a rider can hang on if nothing shakes them
		ShakeLoss = 0.07, -- of a full grip, for each press; shared out a little when there are more riders
		HoldOnGain = 0.03, -- won back by each press of the rider's own
		ViolentLoss = 0.5, -- when the monster rushes, or does something else that violent
		LooseGrip = 0.35, -- below this the monster can pluck them off by grabbing
		ThrowOffSpeed = 38,
		ThrowOffDuration = 1.6, -- seconds limp on the floor
		Cooldown = 3, -- before someone thrown off can hop back on

		RidersToTopple = 3,
		ToppleTime = 2, -- seconds that many have to hang on
		ToppleDuration = 3.5,
	},

	-- Breaking out of the monster's hand.
	Struggle = {
		PressesToEscape = 28,
		RiderBonus = 0.5, -- each rider makes every press count this much more
		FadeTime = 12, -- seconds for a full struggle to fade away once they stop
		StunDuration = 1.2, -- the head start they get
	},

	-- For anything tagged Weapon, Flare or BearTrap. Put a model with the same name in Server/Assets to
	-- change what the fightItems command makes.
	Items = {
		RespawnTime = 45, -- until something taken from the map is back in its place
		DroppedLifetime = 90,
		PickupDistance = 7,

		Weapon = {
			Uses = 6,
			Cooldown = 1.1,
			HitDelay = 0.3, -- when the WeaponSwing animation connects
			Reach = 8.5,
			ReachAngle = 75, -- degrees to either side of where they are facing
			StaggerMultiplier = 0.5,
			StaggerDuration = 1.2,
			HitsToStun = 3,
			HitWindow = 8, -- seconds those hits have to land in
			StunDuration = 2.5,
			FreeingAmount = 0.35, -- of the way out of its hand, for whoever it holds
		},
		Flare = {
			ThrowDelay = 0.25,
			ThrowSpeed = 65,
			ThrowLift = 18,
			BurnDuration = 14,
			BlindDistance = 26, -- while the monster faces it
			BlindAngle = 65,
			BlindDuration = 1.5, -- after it looks away
			SlowDistance = 12,
			SlowMultiplier = 0.65,
			FaceStunDuration = 2, -- shoved into its face by someone it holds, or who is riding it
		},
		BearTrap = {
			PlaceDistance = 3.5,
			ArmTime = 1.5,
			TriggerDistance = 2.6,
			StunDuration = 4,
			MaxPlaced = 6, -- the oldest goes when there are more
		},
	},

	-- The spawnMonster command's test monster.
	TestMonster = {
		SightDistance = 80,
		HoldDuration = 9, -- how long it carries someone before it lets go
		RestDuration = 5, -- how long it leaves them alone afterwards
		ShakesPerSecond = 3,
	},
}
