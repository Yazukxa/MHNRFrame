local Types = require(script.Parent.Types)

export type Services = {
	BleedOutService: Types.BleedOutService,
	DataService: Types.DataService,
	DummyService: Types.DummyService,
	GoreService: Types.GoreService,
	MonsterService: Types.MonsterService,
	MuffleService: Types.MuffleService,
	SoundEffectService: Types.SoundEffectService,
	VFXService: Types.VFXService,
	VoiceService: Types.VoiceService,
	[string]: any,
}

export type Controllers = {
	DataController: Types.DataController,
	GoreController: Types.GoreController,
	ImpactController: Types.ImpactController,
	PreloadController: Types.PreloadController,
	SoundEffectController: Types.SoundEffectController,
	VFXController: Types.VFXController,
	[string]: any,
}

export type Modules = {
	[string]: any,
}

export type Assets = {
	Animations: any,
	VFX: any,
	Sounds: any,
	Models: any,
	UI: any,
	[string]: any,
}

export type Shared = {
	Assets: Assets,
	AdminUtil: typeof(require(script.Parent.Common.Shared.Util.AdminUtil)),
	AnimationHandler: Types.AnimationHandler,
	SoundHandler: Types.SoundHandler,
	StateMachine: Types.StateMachineClass,
	[string]: any,
}

export type Common = {
	AdminConfig: typeof(require(script.Parent.Common.Config.AdminConfig)),
	AnimationConfig: typeof(require(script.Parent.Common.Config.AnimationConfig)),
	BloodConfig: typeof(require(script.Parent.Common.Config.BloodConfig)),
	AtmosphereConfig: typeof(require(script.Parent.Common.Config.AtmosphereConfig)),
	DataConfig: typeof(require(script.Parent.Common.Config.DataConfig)),
	BleedOutConfig: typeof(require(script.Parent.Common.Config.BleedOutConfig)),
	DummyConfig: typeof(require(script.Parent.Common.Config.DummyConfig)),
	GibConfig: typeof(require(script.Parent.Common.Config.GibConfig)),
	GoreConfig: typeof(require(script.Parent.Common.Config.GoreConfig)),
	ImpactConfig: typeof(require(script.Parent.Common.Config.ImpactConfig)),
	KillConfig: typeof(require(script.Parent.Common.Config.KillConfig)),
	MonsterAnimationConfig: typeof(require(script.Parent.Common.Config.MonsterAnimationConfig)),
	MonsterConfig: typeof(require(script.Parent.Common.Config.MonsterConfig)),
	MuffleConfig: typeof(require(script.Parent.Common.Config.MuffleConfig)),
	PreloadConfig: typeof(require(script.Parent.Common.Config.PreloadConfig)),
	ShockConfig: typeof(require(script.Parent.Common.Config.ShockConfig)),
	SoundConfig: typeof(require(script.Parent.Common.Config.SoundConfig)),
	RagdollConfig: typeof(require(script.Parent.Common.Config.RagdollConfig)),
	StretchConfig: typeof(require(script.Parent.Common.Config.StretchConfig)),
	SurvivorConfig: typeof(require(script.Parent.Common.Config.SurvivorConfig)),
	Tags: typeof(require(script.Parent.Common.Enums.Tags)),
	VoiceConfig: typeof(require(script.Parent.Common.Config.VoiceConfig)),
	PlayerDataTemplate: Types.PlayerData,
	[string]: any,
}

export type Packages = {
	Cmdr: any,
	ProfileStore: any,
	[string]: any,
}

export type Server = {
	DataService: {
		Data: Types.ClientRemoteProperty<Types.PlayerData?>,
		Changed: Types.ClientRemoteSignal<{ string | number }, any>,
	},
	GoreService: {
		Bled: Types.ClientRemoteSignal<BasePart?, number, number, Vector3?>,
	},
	MonsterService: {
		ActionRequested: Types.ClientRemoteSignal<string, Vector3?>,
		ActionPerformed: Types.ClientRemoteSignal<string>,
	},
	MuffleService: {
		HoldRequested: Types.ClientRemoteSignal<boolean>,
		Struggled: Types.ClientRemoteSignal<>,
		AnimationChanged: Types.ClientRemoteSignal<Model?, string, boolean>,
	},
	SoundEffectService: {
		Played: Types.ClientRemoteSignal<string, BasePart?>,
	},
	SurvivorService: {
		RunRequested: Types.ClientRemoteSignal<boolean>,
	},
	VoiceService: {
		MimicRequested: Types.ClientRemoteSignal<>,
		MimicPitchRequested: Types.ClientRemoteSignal<number>,
	},
	VFXService: {
		Played: Types.ClientRemoteSignal<string, Types.VFXTarget, Types.VFXOptions?>,
	},
	[string]: any,
}

export type ServerAssets = {
	[string]: any,
}

return {}
