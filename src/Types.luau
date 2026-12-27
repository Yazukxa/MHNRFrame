local CoreTypes = require(script.Parent.Core.Types)

export type Connection = CoreTypes.Connection
export type Signal<T...> = CoreTypes.Signal<T...>
export type Trove = CoreTypes.Trove
export type RemoteSignal<T...> = CoreTypes.RemoteSignal<T...>
export type RemoteProperty<Value> = CoreTypes.RemoteProperty<Value>
export type ClientRemoteSignal<T...> = CoreTypes.ClientRemoteSignal<T...>
export type ClientRemoteProperty<Value> = CoreTypes.ClientRemoteProperty<Value>

export type State<Context> = {
	Enter: ((context: Context, previousStateName: string?) -> ())?,
	Exit: ((context: Context, nextStateName: string?) -> ())?,
}

export type StateMachine<Context> = {
	Current: string?,
	Context: Context,
	Changed: Signal<string, string?>,
	Transition: (self: StateMachine<Context>, stateName: string) -> (),
	Destroy: (self: StateMachine<Context>) -> (),
}

export type StateMachineClass = {
	new: <Context>(states: { [string]: State<Context> }, context: Context) -> StateMachine<Context>,
}

export type AnimationSource = string | Animation

export type AnimationOptions = {
	FadeTime: number?,
	Weight: number?,
	Speed: number?,
	Priority: Enum.AnimationPriority?,
	Looped: boolean?,
}

export type AnimationHandler = {
	GetAnimation: (source: AnimationSource) -> Animation,
	GetTrack: (character: Model, source: AnimationSource) -> AnimationTrack?,
	Play: (character: Model, source: AnimationSource, options: AnimationOptions?) -> AnimationTrack?,
	Stop: (character: Model, source: AnimationSource, fadeTime: number?) -> (),
	StopAll: (character: Model, fadeTime: number?) -> (),
	IsPlaying: (character: Model, source: AnimationSource) -> boolean,
	Preload: (character: Model, sources: { AnimationSource }) -> (),
}

export type SoundSource = string | Sound

export type SoundOptions = {
	Volume: number?,
	PlaybackSpeed: number?,
	Looped: boolean?,
	TimePosition: number?,
}

export type SoundHandler = {
	GetSound: (source: SoundSource) -> Sound,
	Play: (source: SoundSource, parent: Instance?, options: SoundOptions?) -> Sound,
	PlayAt: (source: SoundSource, position: Vector3, options: SoundOptions?) -> Sound,
}

export type SoundClip = {
	Id: number,
	From: number,
	To: number,
	Volume: number,
}

export type SoundCue = {
	Volume: number?,
	Distance: number?,
	Speed: NumberRange?,
	Rise: number?,
	Gap: number?,
	Clips: { SoundClip }?,
	IsFading: boolean?,
	IsGore: boolean?,
	Also: { [string]: any }?, -- cue name to a delay, or a list of them
}

export type SoundEffectService = {
	Play: (self: SoundEffectService, cueName: string, target: Model | BasePart) -> (),
	PlayMove: (self: SoundEffectService, character: Model, moveName: string) -> (),
	PlayHit: (self: SoundEffectService, character: Model, moveName: string) -> (),
	PlayWound: (self: SoundEffectService, target: Model | BasePart, woundName: string) -> (),
}

export type SoundEffectController = {
	Play: (self: SoundEffectController, cueName: string, parent: BasePart?, volumeScale: number?) -> Sound?,
	PlayIfReady: (self: SoundEffectController, cueName: string, parent: BasePart?, volumeScale: number?) -> Sound?,
	Repeat: (self: SoundEffectController, interval: NumberRange, callback: () -> boolean) -> thread,
}

export type VFXTarget = CFrame | Vector3 | BasePart | Attachment | Model

export type VFXOptions = {
	Offset: CFrame?,
	Duration: number?,
	Follow: boolean?,
}

export type VFXService = {
	Play: (self: VFXService, effectName: string, target: VFXTarget, options: VFXOptions?) -> (),
	PlayFor: (
		self: VFXService,
		players: { Player },
		effectName: string,
		target: VFXTarget,
		options: VFXOptions?
	) -> (),
	PlayExcept: (
		self: VFXService,
		ignoredPlayer: Player,
		effectName: string,
		target: VFXTarget,
		options: VFXOptions?
	) -> (),
}

export type VFXController = {
	Play: (self: VFXController, effectName: string, target: VFXTarget, options: VFXOptions?) -> Instance,
}

export type PlayerData = typeof(require(script.Parent.Common.Data.PlayerDataTemplate))

export type DataPath = string | { string | number }

export type DataService = {
	Loaded: Signal<Player, PlayerData>,
	Changed: Signal<Player, { string | number }, any>,
	GetProfile: (self: DataService, player: Player) -> any,
	GetData: (self: DataService, player: Player) -> PlayerData?,
	WaitForData: (self: DataService, player: Player) -> PlayerData?,
	Get: (self: DataService, player: Player, path: DataPath) -> any,
	Set: (self: DataService, player: Player, path: DataPath, value: any) -> boolean,
	Update: (self: DataService, player: Player, path: DataPath, callback: (value: any) -> any) -> any,
	Increment: (self: DataService, player: Player, path: DataPath, amount: number) -> number?,
	Sync: (self: DataService, player: Player) -> (),
}

export type DataController = {
	IsLoaded: boolean,
	Loaded: Signal<PlayerData>,
	Changed: Signal<{ string | number }, any>,
	GetData: (self: DataController) -> PlayerData,
	Get: (self: DataController, path: DataPath) -> any,
	Observe: (self: DataController, path: DataPath, callback: (value: any) -> ()) -> Connection,
}

export type PreloadController = {
	LoadedCount: number,
	TotalCount: number,
	IsComplete: boolean,
	Progressed: Signal<number, number>,
	Completed: Signal<>,
	Queue: (self: PreloadController, assets: { Instance }) -> (),
	WaitUntilComplete: (self: PreloadController) -> (),
}

export type ScareController = {
	GetMood: (self: ScareController) -> { [string]: number },
	GetFlash: (self: ScareController) -> number,
	Play: (self: ScareController, name: string) -> (),
	Stop: (self: ScareController) -> (),
}

export type RevealController = {
	GetLevel: (self: RevealController) -> number,
	Play: (self: RevealController, strength: number) -> (),
	Preview: (self: RevealController) -> (),
}

export type CatchScareController = {
	Preview: (self: CatchScareController) -> (),
}

export type GoreController = {
	Bleed: (self: GoreController, part: BasePart, amount: number, duration: number, direction: Vector3?) -> (),
}

export type MonsterHold = {
	Character: Model,
	Mode: string,
	Grip: BasePart,
	Trove: Trove,
}

export type MonsterBody = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Owner: Player?,
	Held: MonsterHold?,
	IsRushing: boolean,
	IsCrouching: boolean,
	IsKilling: boolean,
	IsStunned: boolean,
	IsSilent: boolean,
	Spike: BasePart?,
	Performed: Signal<string>,
	Connected: Signal<string, Model>,
	Shook: Signal<string>,
	SetSlow: (self: MonsterBody, slowName: string, multiplier: number?) -> (),
	CanAct: (self: MonsterBody) -> boolean,
	Stun: (self: MonsterBody, duration: number, moveName: string?) -> boolean,
	ToggleSpike: (self: MonsterBody) -> boolean,
	Kill: (self: MonsterBody, wantedKillName: string?) -> boolean,
	Rush: (self: MonsterBody) -> boolean,
	SetCrouching: (self: MonsterBody, isCrouching: boolean) -> boolean,
	Attack: (self: MonsterBody) -> boolean,
	Grab: (self: MonsterBody, mode: string) -> boolean,
	Take: (self: MonsterBody, target: Model) -> boolean,
	Release: (self: MonsterBody, stunDuration: number?) -> boolean,
	Throw: (self: MonsterBody, direction: Vector3) -> boolean,
	Skewer: (self: MonsterBody) -> boolean,
	Eject: (self: MonsterBody, direction: Vector3) -> boolean,
	Grapple: (self: MonsterBody, direction: Vector3) -> boolean,
	Slam: (self: MonsterBody) -> boolean,
	Club: (self: MonsterBody) -> boolean,
	SetSilent: (self: MonsterBody, isSilent: boolean) -> boolean,
	Rip: (self: MonsterBody) -> boolean,
	Destroy: (self: MonsterBody) -> (),
}

export type MonsterService = {
	SetMonster: (self: MonsterService, player: Player, isMonster: boolean) -> (),
	IsMonster: (self: MonsterService, player: Player) -> boolean,
	GetBody: (self: MonsterService, player: Player) -> MonsterBody?,
	AddBody: (self: MonsterService, character: Model, owner: Player?) -> MonsterBody,
	RemoveBody: (self: MonsterService, character: Model) -> (),
	GetBodyOf: (self: MonsterService, character: Model) -> MonsterBody?,
	GetHolder: (self: MonsterService, character: Model) -> MonsterBody?,
}

export type FightService = {
	IsAbleBodied: (self: FightService, character: Model) -> boolean,
	IsFree: (self: FightService, character: Model) -> boolean,
	FindMonster: (
		self: FightService,
		position: Vector3,
		reach: number,
		filter: ((torso: BasePart) -> boolean)?
	) -> MonsterBody?,
	HasClearPath: (self: FightService, from: Vector3, to: Vector3, ignoredInstance: Instance?) -> boolean,
	Animate: (self: FightService, character: Model, animationName: string) -> (),
	Stun: (self: FightService, body: MonsterBody, duration: number, moveName: string) -> boolean,
	Stagger: (self: FightService, body: MonsterBody, multiplier: number, duration: number) -> (),
	Blind: (self: FightService, body: MonsterBody, duration: number) -> (),
	Strike: (self: FightService, body: MonsterBody, direction: Vector3) -> (),
	AddStruggle: (self: FightService, character: Model, amount: number) -> boolean,
}

export type ClimbService = {
	CountRiders: (self: ClimbService, monster: Model) -> number,
	GetMount: (self: ClimbService, character: Model) -> MonsterBody?,
	GetLoosestRider: (self: ClimbService, monster: Model) -> Model?,
	HopOn: (self: ClimbService, character: Model, wantedBody: MonsterBody?) -> boolean,
	LetGo: (self: ClimbService, character: Model) -> boolean,
	ThrowOff: (self: ClimbService, character: Model) -> boolean,
	Shake: (self: ClimbService, body: MonsterBody) -> (),
	HoldOn: (self: ClimbService, character: Model) -> (),
}

export type FightItemService = {
	Give: (self: FightItemService, character: Model, kind: string, mapItem: PVInstance?) -> boolean,
	Place: (self: FightItemService, item: PVInstance, kind: string, cframe: CFrame) -> (),
	Drop: (self: FightItemService, character: Model) -> boolean,
	Use: (self: FightItemService, character: Model, direction: Vector3) -> boolean,
}

export type TestMonsterService = {
	Spawn: (self: TestMonsterService, groundCFrame: CFrame, hunts: boolean) -> Model,
	Clear: (self: TestMonsterService) -> boolean,
}

export type GoreService = {
	Bleed: (self: GoreService, character: Model, amount: number, direction: Vector3?, partName: string?) -> (),
	Fling: (self: GoreService, character: Model, count: number, direction: Vector3, partName: string?) -> (),
	BurstTorso: (self: GoreService, character: Model) -> boolean,
	Halve: (self: GoreService, character: Model) -> boolean,
	CrushHead: (self: GoreService, character: Model) -> boolean,
	Dismember: (self: GoreService, character: Model, limbName: string, hasNoStump: boolean?) -> (boolean, BasePart?),
	DismemberRandom: (
		self: GoreService,
		character: Model,
		count: number,
		protectedPart: BasePart?
	) -> (number, BasePart?),
}

export type BleedOutService = {
	Damaged: Signal<Model, number>,
	Downed: Signal<Model>,
	Revived: Signal<Model, Player>,
	IsDowned: (self: BleedOutService, character: Model) -> boolean,
	Down: (self: BleedOutService, character: Model) -> boolean,
	LoseLimb: (self: BleedOutService, character: Model) -> (),
	Wound: (self: BleedOutService, character: Model, healthPerSecond: number, duration: number) -> (),
	Damage: (self: BleedOutService, character: Model, amount: number) -> boolean,
	Revive: (self: BleedOutService, character: Model, helper: Player) -> boolean,
}

export type BrainDamageService = {
	Get: (self: BrainDamageService, character: Model) -> number,
	Set: (self: BrainDamageService, character: Model, severity: number) -> (),
	Hurt: (self: BrainDamageService, character: Model, damage: number) -> (),
}

export type VoiceService = {
	SetEffect: (self: VoiceService, player: Player, effectName: string, isOn: boolean) -> (),
	HasEffect: (self: VoiceService, effectName: string) -> boolean,
	SetMimicking: (self: VoiceService, player: Player, isMimicking: boolean) -> boolean,
	SetMimicPitch: (self: VoiceService, player: Player, pitch: number) -> (),
	SetHearsSelf: (self: VoiceService, player: Player, hearsSelf: boolean) -> (),
}

export type HidingService = {
	Hide: (self: HidingService, character: Model, spot: Model) -> boolean,
	Leave: (self: HidingService, character: Model, exit: CFrame?) -> boolean,
	Search: (self: HidingService, spot: Model, body: MonsterBody) -> boolean,
	IsHiding: (self: HidingService, character: Model) -> boolean,
	IsOccupied: (self: HidingService, spot: Model) -> boolean,
	FindOccupied: (self: HidingService, position: Vector3, distance: number) -> Model?,
	GetFront: (self: HidingService, spot: Model, distance: number) -> Vector3,
}

export type FlashlightService = {
	Fail: (self: FlashlightService, player: Player) -> boolean,
}

export type ScareService = {
	HauntDoor: (self: ScareService, position: Vector3) -> boolean,
	KillLights: (self: ScareService, position: Vector3) -> (),
	TestSense: (self: ScareService, player: Player, name: string, level: number) -> (),
	Trigger: (self: ScareService, player: Player, name: string) -> (),
}

export type MuffleService = {
	Muffle: (self: MuffleService, player: Player) -> boolean,
	Stop: (self: MuffleService, player: Player) -> boolean,
}

export type PinService = {
	Pin: (
		self: PinService,
		character: Model,
		surface: BasePart,
		position: Vector3,
		normal: Vector3,
		direction: Vector3
	) -> boolean,
	Shoot: (self: PinService, character: Model, origin: Vector3, direction: Vector3) -> (),
	Free: (self: PinService, character: Model) -> boolean,
	IsPinned: (self: PinService, character: Model) -> boolean,
}

export type SurvivorService = {
	Spend: (self: SurvivorService, character: Model, amount: number) -> boolean,
}

export type DummyService = {
	Spawn: (self: DummyService, groundCFrame: CFrame) -> Model?,
	Climb: (self: DummyService, body: MonsterBody, wantedCount: number) -> number,
	Kill: (self: DummyService) -> (),
	Clear: (self: DummyService) -> number,
}

return {}
