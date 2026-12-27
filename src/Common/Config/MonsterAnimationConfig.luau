return {
	-- The asset id of each published animation. An uploaded copy does not change when its clip is edited, so
	-- publish the clip again and put the new id here. While one is 0, Studio plays the clip saved in the rig
	-- or in Assets/Animations instead; a live game cannot.
	AssetIds = {
		Idle = 99285496210752,
		Walk = 117550158397737,
		Run = 97900379749588,
		Jump = 79608074289894,
		Fall = 135068746749147,
		Landing = 128043326152171,
		CrouchIdle = 75611518641290,
		CrouchWalk = 114225998661984,
		DragWalk = 97554574673817,

		-- Everyone uses the ones above. With Monster in front, only the monster does.
		MonsterCrouchIdle = 133769571512319,
		MonsterCrouchWalk = 109410346112198,
		MonsterDragWalk = 128049201615908,
		MonsterFall = 97528632858904,
		MonsterIdle = 93620560003798,
		MonsterJump = 71802114318446,
		MonsterLanding = 86966715030991,
		MonsterRun = 128954723051085,
		MonsterSilentIdle = 81540106018558,
		MonsterSilentWalk = 106165602303506,
		MonsterThrow = 101367292274145,
		MonsterWalk = 129305765418311,

		-- Named after a move, these play once when the monster does it, except that CarryHold and DragHold
		-- repeat while it holds someone. Rush and new kills work the same way once they have one.
		Attack = 95864622164883,
		Bite = 130953543350871,
		Carry = 107307815395164,
		CarryHold = 83421082297254,
		CheesePull = 72518648351526,
		ChestPunch = 70557493013094,
		ChestStomp = 78263335347030,
		Club = 125695940140929,
		Dismantle = 81818663604110,
		Drag = 130333374343669,
		DragHold = 103259665329912,
		Eject = 108286637583711,
		Grapple = 87942325864773,
		GroundSlam = 136207903590464,
		HeadCrush = 93619659879987,
		HeadRip = 86854895374043,
		HeadStomp = 85809899453926,
		NeckSnap = 87813462632329,
		Rip = 137865507989049,
		ShakeOff = 134837597262853,
		Skewer = 94483672507536,
		SkewerHold = 98205656343329,
		SlamDive = 80951149564929,
		SlamLand = 91969394016147,
		SpikeAttack = 90853376218956,
		SpikeBehead = 123139963041256,
		SpikeCarve = 126192241660680,
		SpikeImpale = 136607512360888,
		SpikeIn = 116543472215385,
		SpikeOut = 123008584250245,
		SpikeSkewer = 83671286833147,
		SpikeSplit = 118590549576080,
		Staggered = 120052101264477,
		Stunned = 94841867470637,
		TearInHalf = 117858885943750,
		Throw = 135509919004015,
		Toppled = 90510810757136,
		Trapped = 109221051794830,

		-- What players do when they fight back.
		Cling = 108326902236246,
		ClingEyes = 95684070418712,
		ItemThrow = 131723365920915,
		TrapPlace = 95572964691296,
		WeaponSwing = 114298485928010,
	},
	RigName = "AnimationRig", -- in Workspace, with the animations in its AnimSaves

	-- How many studs a second each one covers at normal speed. It plays faster or slower to match the
	-- ground, within the limits. If feet slide, lower the number.
	-- Names work as above.
	GroundSpeeds = { Walk = 14, Run = 22, MonsterRun = 32, MonsterSilentWalk = 6, CrouchWalk = 7, DragWalk = 14 } :: { [string]: number },
	PlaybackLimits = NumberRange.new(0.6, 1.8),

	FadeTime = 0.15,
	LandingDuration = 0.45,
}
