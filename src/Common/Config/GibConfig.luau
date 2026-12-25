return {
	-- A Folder with this name, in Server/Assets or in Workspace. It holds:
	--   Limbs  stumps left on the body, named LeftArmBurst..., RightLegBurst... and so on
	--   Torso  torn open torsos that take the place of the normal one
	--   Head   torn up heads
	--   GFX    small loose chunks, with a Head folder of chunks for heads
	-- Limbs and Torso models each have a Middle part the size of the R6 body part they line up with.
	PackName = "Gibs",
	HalvedTorsoName = "TorsoBurstLower2", -- the one with its lower half gone, kept for that
	ChunksPerLimb = 3,
	LaunchSpeed = 30,
	Lifetime = 30,
	MaxGibs = 60,
	WoundDuration = 0.4,
	BleedDuration = 6,
}
