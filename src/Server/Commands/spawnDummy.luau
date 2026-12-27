return {
	Name = "spawnDummy",
	Description = "Spawns test dummies in front of you.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "positiveInteger", Name = "count", Description = "How many.", Default = 1 },
	},
}
