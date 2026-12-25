-- Every setting of BloodEngine is explained in Packages/BloodEngine/Settings.
local TWEENS = {
	Landed = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Decay = TweenInfo.new(4, Enum.EasingStyle.Linear),
	Expand = TweenInfo.new(0.6, Enum.EasingStyle.Cubic),
}

return {
	Engine = {
		FolderName = "BloodEffects",
		Type = "Decal", -- the PBR splatters
		Limit = 600, -- on screen at once, counting drops in the air
		DropletColor = Color3.fromRGB(125, 6, 6),
		DefaultSize = { 0.5, 1.6 },
		DefaultTransparency = { 0, 0.1 },
		StartingSize = Vector3.new(0.1, 0.01, 0.1),
		ScaleDown = false,
		RandomOffset = false,
		SplashByVelocity = false,
		SplashAmount = { 2, 5 },
		Distance = 0.5,
		ExpanseDivider = 3,
		MaximumSize = 4.5,
		DecayDelay = { 25, 40 },
		Tweens = TWEENS,
	},
	-- On top of the settings above.
	Pool = {
		DropletVelocity = { 1, 1.5 },
		Expansion = false,
		DecayDelay = { 40, 50 },
		Tweens = {
			Landed = TweenInfo.new(7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			Decay = TWEENS.Decay,
			Expand = TWEENS.Expand,
		},
	},
	Smear = {
		DropletVelocity = { 1, 1.5 },
		Expansion = false,
		DefaultSize = { 1.2, 2 },
		SplashAmount = { 0, 0 },
		Trail = false,
	},
	-- Splatters in Packages/BloodEngine/Assets/Images that Roblox will not load.
	BrokenImages = { "1", "4", "7", "8", "9", "14" },
	PatchesPerPool = 3,
	LandingVolume = 0.08, -- each drop makes a sound, and there are a lot of them
}
