return {
	Name = "monster",
	Description = "Makes players the monster, or turns them back.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "players", Name = "targets", Description = "Who to change." },
		{ Type = "boolean", Name = "isMonster", Description = "false turns them back.", Default = true },
	},
}
