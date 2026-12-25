-- Hiding places, and how the monster gets people out of them. Tag a model HidingSpot to make one.
return {
	PromptDistance = 7,
	SearchHoldTime = 1, -- seconds the monster holds its prompt
	SearchCooldown = 1.5, -- for one spot
	LeaveCooldown = 1, -- before the same person can hide again

	BreathDuration = 7, -- seconds a held breath lasts
	BreathRecovery = 1.4, -- seconds of it that come back each second
	GaspPenalty = 3, -- seconds before another breath can be held, after running out
	BreathInterval = NumberRange.new(2.6, 4.2), -- between breaths the monster can hear

	SlatCount = 11, -- what the one hiding sees through
	SlatDarkness = 0.03, -- how see-through a slat is

	-- How the spawnMonster one looks for people.
	TestMonster = {
		NoticeDistance = 45,
		StopDistance = 7,
		InspectTime = NumberRange.new(3, 6),
		SearchChance = 0.4,
		GiveUpTime = 20,
	},
}
