return {
	Name = "spawnMonster",
	Description = "Spawns a test monster in front of you, to fight back against. It grabs you but never kills.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "boolean", Name = "hunts", Description = "false makes it stand still.", Default = true },
	},
}
