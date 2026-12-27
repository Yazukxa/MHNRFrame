return {
	Name = "testVoice",
	Description = "Turns a voice effect on for players and lets them hear themselves, or turns both off.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "players", Name = "targets", Description = "Whose voice." },
		{ Type = "string", Name = "effect", Description = "A name from VoiceConfig, such as Monster or Muffled." },
		{ Type = "boolean", Name = "isOn", Description = "false turns it off.", Default = true },
	},
}
