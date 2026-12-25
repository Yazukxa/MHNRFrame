return {
	-- The asset id of each animation once it is published, as a number. While one is 0, Studio plays the
	-- copy saved in the rig below instead. A live game cannot do that, so there it does not play.
	AssetIds = {
		Idle = 0,
		Walk = 0,
		Run = 0,
		Jump = 0,
		Fall = 0,
		Landing = 0,
		CrouchIdle = 0,
		CrouchWalk = 0,
		DragWalk = 0,

		-- Everyone uses the ones above. Put Monster in front of a name, such as MonsterWalk, for a version
		-- that only the monster uses.

		-- Named after a move, these play once when the monster does it. Attack, SpikeAttack, SpikeOut,
		-- SpikeIn, Carry, Drag, Rip, Rush and every kill in KillConfig work the same way as soon as there
		-- is an animation with that name.
		Throw = 0,
	},
	RigName = "AnimationRig", -- in Workspace, with the animations in its AnimSaves

	FadeTime = 0.15,
	LandingDuration = 0.45,
}
