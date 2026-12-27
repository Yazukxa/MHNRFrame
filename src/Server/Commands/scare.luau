return {
	Name = "scare",
	Description = "Plays one scare now, on you or on others.",
	Group = "DefaultAdmin",
	Args = {
		{
			Type = "string",
			Name = "name",
			Description = "HouseDoor, Lights, StepsOverhead, StepsBehind, StepsOutside, Knock, Thud, Whisper, FalseDread, Flashlight, Glimpse, BehindYou, Reveal, Catch, Lightning, ColdSpot, FogBank, Hush, EyesInTrees, TwigSnap, BirdsBurst or DistantScream.",
		},
		{ Type = "players", Name = "targets", Description = "Who to scare.", Default = "me" },
		{ Type = "number", Name = "delay", Description = "Seconds to wait first.", Default = 3 },
	},
}
