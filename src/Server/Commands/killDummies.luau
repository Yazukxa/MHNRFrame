return {
	Name = "killDummies",
	Description = "Kills every test dummy, to see what a death does to those who watch.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "number", Name = "delay", Description = "Seconds to wait first.", Default = 3 },
	},
}
