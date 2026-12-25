return {
	Range = 70, -- how many studs away a normal voice fades out
	FullVolumeDistance = 6,
	MidRange = NumberRange.new(500, 2000), -- in hertz; what LowGain, MidGain and HighGain split the voice at

	-- An effect is on while the speaker's character has its Attribute, or while VoiceService:SetEffect has it on.
	-- Several can be on at once. Where two set the same thing, the one further down wins.
	--
	-- Pitch 0.5 to 2, Distortion 0 to 1, LowGain, MidGain and HighGain in decibels (-80 to 10),
	-- TremoloDepth 0 to 1 and TremoloFrequency 0.1 to 20 (shaking), ReverbLevel in decibels (-80 to 20),
	-- ReverbTime in seconds, Volume 0 to 10, Range in studs.
	Effects = {
		{
			Name = "Monster",
			Attribute = "IsMonsterModel",
			Pitch = 0.68,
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
