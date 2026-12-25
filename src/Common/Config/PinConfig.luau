-- Firing someone off the hand spike, and what happens to them where they stick.
return {
	ShotSpeed = 150,
	MaxShotTime = 1.2, -- with nothing hit by then, they just fall
	SpikeRegrowTime = 3, -- the spike goes with them

	-- Nobody is stuck forever: after this the spike gives way and they drop.
	Duration = 45,
	BleedRate = 1.2, -- health a second

	RescueHoldDuration = 2.5,
	RescueDistance = 9,
	StunDuration = 1.5, -- how long they lie there once they are off it
}
