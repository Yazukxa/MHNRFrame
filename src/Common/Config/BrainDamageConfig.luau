return {
	MinDamage = 10, -- weaker hits do nothing to the head
	SeverityPerDamage = 0.011, -- 0 is fine and 1 is the worst it gets; hits add up
	MaxSeverity = 1,

	RecoveryDelay = 12, -- seconds after the last hit before it starts wearing off
	RecoveryDuration = 150, -- seconds from the worst to fine
}
