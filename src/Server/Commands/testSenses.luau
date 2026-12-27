return {
	Name = "testSenses",
	Description = "Shows what being tired, hurt or brain damaged looks like, on your own screen, for ten seconds.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "string", Name = "name", Description = "Tired, Hurt, Fear or Brain." },
		{ Type = "number", Name = "level", Description = "From 0 to 1.", Default = 1 },
	},
}
