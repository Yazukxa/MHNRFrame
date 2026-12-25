return {
	Name = "headTrauma",
	Description = "Gives players head trauma, as if the monster had hit them.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "players", Name = "targets", Description = "Who to hurt." },
		{ Type = "number", Name = "percent", Description = "How bad, from 0 (cured) to 100.", Default = 100 },
	},
}
