return {
	-- A Folder with this name, in Server/Assets or in Workspace. It holds:
	--   Limbs  stumps left on the body, named LeftArmBurst..., RightLegBurst... and so on
	--   Torso  torn open torsos that take the place of the normal one
	--   Head   torn up heads
	--   GFX    small loose chunks, with a Head folder of chunks for heads
	-- Limbs and Torso models each have a Middle part the size of the R6 body part they line up with.
	PackName = "Gibs",
	HalvedTorsoName = "TorsoBurstLower2", -- the one with its lower half gone, kept for that
	-- Roblox will not load the blood textures on these torsos, so in game they borrow another one's.
	-- Empty the list once the pack has textures that load.
	BrokenBloodTorsos = { "TorsoBurstLower2", "TorsoBurstLowerL1", "TorsoBurstLowerR1" },
	BloodSourceTorso = "TorsoBurstUpperL1",

	ChunksPerLimb = 4,
	LaunchSpeed = 30,
	Lifetime = 30,
	MaxGibs = 90,
	WoundDuration = 0.4,
	BleedDuration = 6,
}
