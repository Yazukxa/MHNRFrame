return {
	Name = "climbDummies",
	Description = "Makes dummies hop on you if you are the monster, or on the closest monster.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "positiveInteger", Name = "count", Description = "How many, up to 4.", Default = 3 },
	},
}
