local Types = require(script.Parent.Types)

export type Services = {
	BleedOutService: Types.BleedOutService,
	BrainDamageService: Types.BrainDamageService,
	DataService: Types.DataService,
	DummyService: Types.DummyService,
	ClimbService: Types.ClimbService,
	FightItemService: Types.FightItemService,
	FightService: Types.FightService,
	FlashlightService: Types.FlashlightService,
	GoreService: Types.GoreService,
	HidingService: Types.HidingService,
	MonsterService: Types.MonsterService,
	MuffleService: Types.MuffleService,
	PinService: Types.PinService,
	ScareService: Types.ScareService,
	SoundEffectService: Types.SoundEffectService,
	SurvivorService: Types.SurvivorService,
	TestMonsterService: Types.TestMonsterService,
	VFXService: Types.VFXService,
	VoiceService: Types.VoiceService,
	[string]: any,
}

export type Controllers = {
	CatchScareController: Types.CatchScareController,
	DataController: Types.DataController,
	GoreController: Types.GoreController,
	PreloadController: Types.PreloadController,
	RevealController: Types.RevealController,
	ScareController: Types.ScareController,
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
	CameraConfig: typeof(require(script.Parent.Common.Config.CameraConfig)),
	ChatConfig: typeof(require(script.Parent.Common.Config.ChatConfig)),
	DataConfig: typeof(require(script.Parent.Common.Config.DataConfig)),
	BleedOutConfig: typeof(require(script.Parent.Common.Config.BleedOutConfig)),
	BrainDamageConfig: typeof(require(script.Parent.Common.Config.BrainDamageConfig)),
	DummyConfig: typeof(require(script.Parent.Common.Config.DummyConfig)),
	FightConfig: typeof(require(script.Parent.Common.Config.FightConfig)),
	FlashlightConfig: typeof(require(script.Parent.Common.Config.FlashlightConfig)),
	GibConfig: typeof(require(script.Parent.Common.Config.GibConfig)),
	GoreConfig: typeof(require(script.Parent.Common.Config.GoreConfig)),
	HidingConfig: typeof(require(script.Parent.Common.Config.HidingConfig)),
	KillConfig: typeof(require(script.Parent.Common.Config.KillConfig)),
	MonsterAnimationConfig: typeof(require(script.Parent.Common.Config.MonsterAnimationConfig)),
	MonsterLookConfig: typeof(require(script.Parent.Common.Config.MonsterLookConfig)),
	MonsterConfig: typeof(require(script.Parent.Common.Config.MonsterConfig)),
	MuffleConfig: typeof(require(script.Parent.Common.Config.MuffleConfig)),
	PinConfig: typeof(require(script.Parent.Common.Config.PinConfig)),
	PreloadConfig: typeof(require(script.Parent.Common.Config.PreloadConfig)),
	ScareConfig: typeof(require(script.Parent.Common.Config.ScareConfig)),
	SensesConfig: typeof(require(script.Parent.Common.Config.SensesConfig)),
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
	ClimbService: {
		HopRequested: Types.ClientRemoteSignal<>,
	},
	FightService: {
		Struggled: Types.ClientRemoteSignal<>,
		Animated: Types.ClientRemoteSignal<string>,
	},
	FightItemService: {
		UseRequested: Types.ClientRemoteSignal<Vector3?>,
		DropRequested: Types.ClientRemoteSignal<>,
	},
	FlashlightService: {
		ToggleRequested: Types.ClientRemoteSignal<>,
	},
	HidingService: {
		LeaveRequested: Types.ClientRemoteSignal<>,
		BreathRequested: Types.ClientRemoteSignal<boolean>,
		Hid: Types.ClientRemoteSignal<Model?>,
	},
	ScareService: {
		HouseRequested: Types.ClientRemoteSignal<string>,
		Triggered: Types.ClientRemoteSignal<string>,
		LightsDied: Types.ClientRemoteSignal<Vector3, number>,
		LightningStruck: Types.ClientRemoteSignal<number>,
		SenseTested: Types.ClientRemoteSignal<string, number>,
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
