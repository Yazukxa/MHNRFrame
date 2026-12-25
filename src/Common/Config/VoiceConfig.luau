return {
	Range = 70, -- how many studs away a normal voice fades out
	FullVolumeDistance = 6,
	MidRange = NumberRange.new(500, 2000), -- in hertz; what LowGain, MidGain and HighGain split the voice at

	-- The monster passing for a player. It talks, and this many seconds later it is heard from its body
	-- sounding like a player instead. Roblox lets no game record or measure a voice, so the monster's player
	-- sets the pitch by ear.
	Mimic = {
		Delay = 2, -- 0 to 5; 0 is live
		HearsSelf = true, -- the monster's player hears it too, to match the pitch
		StartPitch = 1, -- on top of the Player effect's
		PitchStep = 0.05,
		MinPitch = 0.7,
		MaxPitch = 1.4,
	},

	-- What head trauma does to a voice, at its worst. Milder trauma does less of each.
	Scramble = {
		PitchDrop = 0.25, -- slurred and heavy
		PitchWobble = 0.35, -- how far the pitch wanders off either way
		WobbleSpeed = 1.6,
		StuttersPerSecond = 1.1, -- the last moment repeats over itself
		StutterLength = NumberRange.new(0.25, 0.7),
		StutterInterval = 0.09,
		StutterFeedback = 0.8,
		DropoutsPerSecond = 1.6, -- the voice cuts out
		DropoutLength = NumberRange.new(0.08, 0.4),
	},

	-- An effect is on while the speaker's character has its Attribute, or while VoiceService:SetEffect has it on.
	-- Several can be on at once. Their pitches multiply; where two set anything else, the one further down wins.
	--
	-- Pitch 0.5 to 2, Distortion 0 to 1, LowGain, MidGain and HighGain in decibels (-80 to 10),
	-- TremoloDepth 0 to 1 and TremoloFrequency 0.1 to 20 (shaking), ReverbLevel in decibels (-80 to 20),
	-- ReverbTime in seconds, Volume 0 to 10, Range in studs. Scramble 0 to 1
	-- is how much of the above it does, times the attribute when that is a number. IsAlwaysOn
	-- needs no attribute, Replaces turns that effect off while this one is on, and IsOffInMimicry turns it
	-- off while mimicking.
	Effects = {
		{
			Name = "Player", -- everyone but the monster: squeaky, like helium
			IsAlwaysOn = true,
			Pitch = 1.4,
			LowGain = -10,
			HighGain = 3,
		},
		{
			Name = "Monster",
			Attribute = "IsMonsterModel",
			Replaces = "Player",
			IsOffInMimicry = true,
			Pitch = 0.6,
			Distortion = 0.35,
			LowGain = 6,
			ReverbLevel = -12,
			ReverbTime = 1.8,
			Range = 120,
		},
		{
			Name = "Held", -- carried or dragged by the monster
			Attribute = "HeldMode",
			Pitch = 1.06,
			TremoloDepth = 0.45,
			TremoloFrequency = 7,
		},
		{
			Name = "HeadTrauma",
			Attribute = "BrainDamage",
			Scramble = 1,
			Distortion = 0.15,
			HighGain = -12,
			TremoloDepth = 0.3,
			TremoloFrequency = 3,
		},
		{
			Name = "BleedingOut",
			Attribute = "IsBleedingOut",
			Pitch = 0.94,
			HighGain = -18,
			TremoloDepth = 0.6,
			TremoloFrequency = 1.5,
			Volume = 0.6,
			Range = 40,
		},
		{
			Name = "Muffled",
			Attribute = "IsMuffled",
			LowGain = 0,
			MidGain = -20,
			HighGain = -60,
			Volume = 0.8,
			Range = 18,
		},
		{
			Name = "Dead",
			Attribute = "IsDead",
			Volume = 0,
		},
	},
}
