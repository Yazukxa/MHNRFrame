-- What seeing someone die does to a survivor. Nothing here moves the camera.
return {
	IsEnabled = true,
	Duration = 7, -- seconds until it has worn off

	Distance = 70, -- how far away a death can still be a shock
	FullDistance = 12, -- as close as it gets
	WeakestSeen = 0.35, -- of full shock, for a death seen from the far end of Distance
	BehindStrength = 0.55, -- of what it would have been, for a death nearby but out of view
	BehindDistance = 25,
	RepeatStrength = 0.2, -- added for a death seen while still in shock from the last

	Blur = 20,
	Saturation = -0.75,
	Brightness = -0.06,
	Contrast = 0.12,
	EdgeDarkness = 0.92, -- how dark the edges of the screen go, from 0 to 1
	EdgeSize = 0.42, -- of the screen, from each side

	-- Decibels taken out of every other sound effect.
	MuffleHigh = -32,
	MuffleMid = -12,
	BreathUntil = 0.15, -- the panicked breathing stops once the shock is this weak
}
