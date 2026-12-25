return {
	Name = "testSound",
	Description = "Plays a sound effect from you, for everyone to hear.",
	Group = "DefaultAdmin",
	Args = {
		{ Type = "string", Name = "cue", Description = "A name from SoundConfig.Cues, such as HeadTorn." },
	},
}
