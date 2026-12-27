# MHNRFrame

One `MainModule` that holds the whole game. Pure Luau, no dependencies, no `--!strict`.

Full documentation: [yazukxa.github.io/MHNRFrame](https://yazukxa.github.io/MHNRFrame/)

`MainModule` sits in **ServerScriptService** next to `Loader`, the one script that starts it:

```lua
local Framework = require(script.Parent.MainModule)

Framework.Start()
```

Nothing else to wire up. The module does nothing until that runs.

## Layout

```
ServerScriptService
├── Loader                     starts the module
└── MainModule                 the framework, and the thing every script requires
    ├── Core                   framework internals, leave alone
    ├── Types                  global types for the whole game
    ├── Index                  what each Framework.X.Y is, for autocomplete
    ├── Common                 everything both sides use
    │   ├── Config             AdminConfig, AnimationConfig, DataConfig, PreloadConfig
    │   ├── Data               PlayerDataTemplate
    │   ├── Enums
    │   └── Shared
    │       ├── Assets         instances every player gets
    │       │   ├── Animations
    │       │   ├── VFX
    │       │   ├── Sounds
    │       │   ├── Models
    │       │   └── UI
    │       ├── Handlers       AnimationHandler, SoundHandler
    │       ├── Classes        StateMachine
    │       └── Util           AdminUtil
    ├── Packages               third-party libraries
    ├── Environment            things that belong in Roblox's own containers
    │   ├── StarterGui
    │   └── StarterPlayerScripts   ClientLoader, boots the client
    ├── Client
    │   ├── Controllers        CmdrController, DataController, PreloadController, VFXController
    │   └── Modules            client-only helpers
    │       └── UI
    └── Server
        ├── Assets             instances only the server gets
        ├── Commands           your own Cmdr commands
        ├── Packages           server-only libraries: Cmdr, ProfileStore
        ├── Services           AnimationService, CmdrService, DataService, VFXService
        └── Modules            server-only helpers and classes
```

When the server starts, the framework copies itself into `ReplicatedStorage.MainModule` **without the `Server` folder**. That copy is what clients run. Anything under `Server` never leaves the server; everything else is visible to players, so keep secrets under `Server`.

At the same moment, everything in `Environment/StarterGui` and `Environment/StarterPlayerScripts` is moved into the real StarterGui and StarterPlayerScripts.

`Assets` is moved into that copy rather than duplicated, so always reach it through `Framework.Assets`, never by path.

Subfolders are fine anywhere. Folders are searched, so `Common/Config/AnimationConfig` is still `Framework.Common.AnimationConfig`. Names must be unique inside a bucket. A ModuleScript's own children are private to it and are not picked up.

`Shared` sits inside `Common` but is its own bucket: modules under `Common/Shared` are `Framework.Shared.Name`, everything else under `Common` is `Framework.Common.Name`. Modules inside `Assets` are never picked up.

## The one line

Every module starts with this, wherever it sits:

```lua
local Framework = require(script:FindFirstAncestor("MainModule"))
```

`require(script.Parent.Parent.Parent)` works too if you prefer counting parents. Types through the first form are confirmed in VS Code (luau-lsp). If Studio's own editor does not autocomplete through it, use the parents form there.

A server Script outside the MainModule:

```lua
local Framework = require(game.ServerScriptService.MainModule)
Framework.WaitForStart()
```

A LocalScript outside the MainModule:

```lua
local Framework = require(game.ReplicatedStorage:WaitForChild("MainModule"))
Framework.WaitForStart()
```

`WaitForStart` returns once every `Start` has been kicked off. `Framework.IsServer` and `Framework.IsClient` tell a shared module which side it is on.

## Reaching things

| Access | Side | Loaded |
| --- | --- | --- |
| `Framework.Services.Name` | server | at boot |
| `Framework.Controllers.Name` | client | at boot |
| `Framework.Modules.Name` | each side has its own | at boot |
| `Framework.Shared.Name` | both | first use |
| `Framework.Common.Name` | both | first use |
| `Framework.Packages.Name` | both, plus `Server/Packages` on the server | first use |
| `Framework.Server.Name` | client | at boot, the network view of a service |
| `Framework.Assets` | both | the `Common/Shared/Assets` folder, also `Framework.Shared.Assets` |
| `Framework.GetAsset(category, name)` | both | one asset, found by name or path |
| `Framework.ServerAssets` | server | the `Server/Assets` folder, `nil` on the client |

Inside a function these are always safe. At the top of a file they also work, with one exception: a module that is still waiting on something at the top of its own file cannot be handed over half-loaded, and the error names it. Modules load before Services and Controllers, and those load alphabetically, so this only bites when one controller grabs a later, slower controller at the top of its file. Read it inside `Init` or `Start` instead.

Asking for a module name that does not exist is an error, not `nil`.

## Environment

`Environment` holds whatever has to end up in one of Roblox's own containers. It has two folders, and their names say where the contents go:

- `Environment/StarterGui` goes to StarterGui: ScreenGuis and anything else every player's PlayerGui should get.
- `Environment/StarterPlayerScripts` goes to StarterPlayerScripts: LocalScripts that run once per player. The client loader lives here.

The move happens the instant the server starts, before any player has joined. If something with the same name is already in the real container, the one from `Environment` replaces it, so a custom `PlayerModule` here wins over Roblox's default one.

Like assets, these are made in Studio and Rojo leaves them alone. Two things to know:

- A ScreenGui only shows in the Studio viewport while it sits in the real StarterGui. Drag it there to edit it, drag it back when you are done.
- A script in here is not inside the MainModule once the game is running, so it reaches the framework the way an outside script does: `require(game.ReplicatedStorage:WaitForChild("MainModule"))`, then `Framework.WaitForStart()`.

## Admin commands

Cmdr is installed. Press **F2** in game to open the console.

Only the user ids in `Common/Config/AdminConfig` can use it. For everyone else the console never opens, and the server refuses every command they send regardless.

```lua
return {
	ActivationKeys = { Enum.KeyCode.F2 },
	Admins = {
		157330543, -- blair
		89656671, -- Mitiosss
		115173677, -- wacky
	},
}
```

`Framework.Shared.AdminUtil.IsAdmin(player)` answers the same question anywhere else in the game.

All of Cmdr's built-in commands are registered: `kick`, `ban`, `kill`, `teleport`, `respawn`, `announce` and the rest. Type `help` in the console for the list.

Your own commands go in `Server/Commands`, two modules each, the way Cmdr expects: `Name` describes the command and `NameServer` does the work. The description is sent to clients; the `Server` half is not.

## Assets

Assets are made in Studio, not in files. Rojo leaves everything inside the asset folders alone, so anything you or the team drop in there stays.

Animations, sounds and effects are found by name in their folder, so nothing needs registering:

```lua
AnimationHandler.Play(character, "Punch")
SoundHandler.Play("Hit")
VFXService:Play("HitSpark", character)
```

Folders inside a category are only for organising. If the same name exists twice, give the path instead, and the error tells you which:

```lua
AnimationHandler.Play(character, "Sword/Idle")
AnimationHandler.Play(character, "Fist/Idle")
```

For anything else, `Framework.GetAsset` does the same lookup in any category, and `Framework.Assets` is the folder itself:

```lua
local sword = Framework.GetAsset("Models", "Sword"):Clone()
local hud = Framework.Assets.UI.Hud
local dummy = Framework.ServerAssets.Dummy:Clone()
```

A missing name is an error that says what it looked for and where.

### VFX templates

Put a template in `Common/Shared/Assets/VFX`. It can be an **Attachment**, a **BasePart** or a **Model**.

| Attribute | On | Meaning |
| --- | --- | --- |
| `EmitCount` | ParticleEmitter | burst this many particles when played |
| `EmitDelay` | ParticleEmitter | wait this long before the burst |
| `Duration` | the template | how long emitters, beams, trails and lights that are switched on stay on |

Sounds inside a template play with it. The effect cleans itself up once its particles and sounds have finished.

## Animation

`AnimationService` sets the Workspace attribute `RbxLegacyAnimationBlending` when the server initialises. `Common/Config/AnimationConfig` holds the switch, on by default:

```lua
return {
	LegacyBlending = true,
}
```

`AnimationHandler` plays animations on any character, on either side. It takes the name of an `Animation` in `Assets/Animations`, or the `Animation` itself, and keeps one track per animation per character.

```lua
local AnimationHandler = Framework.Shared.AnimationHandler

local track = AnimationHandler.Play(character, "Punch")
AnimationHandler.Play(character, "Idle", { Looped = true, FadeTime = 0 })
AnimationHandler.Stop(character, "Punch")
AnimationHandler.StopAll(character)
AnimationHandler.IsPlaying(character, "Punch")
AnimationHandler.GetTrack(character, "Punch")
AnimationHandler.Preload(character, { "Punch", "Kick" })
```

Options: `FadeTime`, `Weight`, `Speed`, `Priority`, `Looped`.

`Preload` loads tracks onto one character ahead of time. An Animator holds 256 tracks at most, so preload what that character uses, not everything.

## Sound

```lua
local SoundHandler = Framework.Shared.SoundHandler

SoundHandler.Play("Click")
SoundHandler.Play("Hit", character.PrimaryPart, { Volume = 0.5 })
SoundHandler.PlayAt("Explosion", position)
```

It takes the name of a `Sound` in `Assets/Sounds`, or the `Sound` itself. No parent means it plays for the listener with no position. A sound that is not looped removes itself when it ends. Options: `Volume`, `PlaybackSpeed`, `Looped`, `TimePosition`.

## VFX

On the server, for everyone:

```lua
local VFXService = Framework.Services.VFXService

VFXService:Play("HitSpark", character)
VFXService:Play("Explosion", CFrame.new(0, 5, 0))
VFXService:PlayFor({ player }, "LevelUp", character)
VFXService:PlayExcept(attacker, "Slash", character, { Offset = CFrame.new(0, 0, -2) })
```

On the client, for that player only:

```lua
local effect = Framework.Controllers.VFXController:Play("Slash", character)
```

The target is a `CFrame`, a `Vector3`, a part, an attachment or a model. Given an instance the effect follows it; pass `Follow = false` to leave it where it started. A character is followed at its root part. Options: `Offset`, `Duration`, `Follow`.

Send a character, not a `Player`. An effect aimed at something the client has not streamed in is skipped.

## Preloading

`PreloadController` loads these in the background as soon as the client starts:

- every `Animation` in `Assets/Animations`
- every `Sound` in `Assets/Sounds` and inside `Assets/VFX`

```lua
local PreloadController = Framework.Controllers.PreloadController

PreloadController.Progressed:Connect(function(loadedCount: number, totalCount: number) end)
PreloadController:WaitUntilComplete()
PreloadController:Queue({ instance, instance })
```

`Common/Config/PreloadConfig` switches animations and sounds on or off and sets the batch size.

## StateMachine

`Framework.Shared.StateMachine` works for anything on either side:

```lua
local StateMachine = Framework.Shared.StateMachine

local machine = StateMachine.new({
	Closed = {},
	Open = {
		Enter = function(door: Model, previousStateName: string?) end,
		Exit = function(door: Model, nextStateName: string?) end,
	},
}, door)

machine:Transition("Open")
machine.Current
machine.Changed:Connect(function(stateName: string, previousStateName: string?) end)
machine:Destroy()
```

The second argument is handed to every `Enter` and `Exit`. Both are optional. Moving to the state it is already in does nothing, a state name that does not exist is an error, and `Destroy` exits the current state.

## Player data

`DataService` saves player data with ProfileStore: one session per player, locked to the server they are on, saved automatically and again when they leave or the server shuts down.

**The table goes in `Common/Data/PlayerDataTemplate`.** It is empty right now. Whatever you put there is what a new player starts with, and anything you add later is filled in for existing players when they join. `Types.PlayerData` follows that table by itself, so its keys autocomplete everywhere.

Only plain values: numbers, strings, booleans and tables of those. No Instances, Vector3, CFrame or Color3, and no list with gaps.

On the server:

```lua
local DataService = Framework.Services.DataService

local data = DataService:GetData(player)
local data = DataService:WaitForData(player)

DataService:Get(player, "Stats.Level")
DataService:Set(player, "Stats.Level", 5)
DataService:Increment(player, "Coins", 25)
DataService:Update(player, "Inventory", function(inventory)
	table.insert(inventory, "Sword")
	return inventory
end)

DataService.Loaded:Connect(function(player: Player, data: Types.PlayerData) end)
DataService.Changed:Connect(function(player: Player, keys: { string | number }, value: any) end)
```

`GetData` is `nil` until the player's data has loaded and after they leave. `WaitForData` waits for it and gives `nil` if the player leaves first. `Set`, `Update` and `Increment` do nothing for a player with no data and say so: `false`, `nil`, `nil`.

Change data through `Set`, `Update` or `Increment`. They tell the client. If you edit the table directly, call `DataService:Sync(player)` afterwards to resend everything.

A path is `"Stats.Level"`, or a list of keys when one of them is a number or contains a dot: `{ "Inventory", 1 }`.

On the client, each player has a live copy of their own data and nobody else's:

```lua
local DataController = Framework.Controllers.DataController

local data = DataController:GetData()
DataController:Get("Stats.Level")
DataController:Observe("Coins", function(coins: number) end)
DataController.Changed:Connect(function(keys: { string | number }, value: any) end)
```

`GetData` waits until the data has arrived. `Observe` runs straight away with the current value, then again whenever that value, something inside it, or something it sits inside changes. The client copy is read-only: changing it does nothing on the server.

`Common/Config/DataConfig` has the DataStore name and key prefix. Changing either after launch points every player at a fresh, empty save.

In Studio, data only saves if **Enable Studio Access to API Services** is on for the place. With it off, ProfileStore keeps everything in memory for that play session and prints one line saying so.

`DataService:GetProfile(player)` is the raw ProfileStore profile for anything not covered here.

## Other data and config

Other data modules go in `Common/Data`, settings in `Common/Config`, enum tables in `Common/Enums`. Add a module to `Index` to get autocomplete on its names.

## Writing a service

`Server/Services/VFXService` is a complete one to copy from. The shape:

```lua
local Framework = require(script:FindFirstAncestor("MainModule"))

local Service = {
	Dependencies = { "OtherService" },
	Client = {
		Changed = Framework.RemoteSignal(),
		Value = Framework.RemoteProperty(0),
	},
}

function Service:Init() end

function Service:Start() end

function Service.Client:Request(player: Player, value: any): boolean
	if typeof(value) ~= "number" then
		return false
	end
	return self.Server:Handle(player, value)
end

return Service
```

A service is a plain table. Its name is the ModuleScript's name. `Init`, `Start`, `Dependencies` and `Client` are all optional. Controllers are the same thing on the client, without `Client`; `Client/Controllers/VFXController` is a complete one.

## Boot order

1. `Modules` are required.
2. `Services` (server) or `Controllers` (client) are required, alphabetically.
3. `Init` runs on each, one at a time. Anything named in `Dependencies` goes first.
4. The server publishes every `Client` table. The client waits for that before step 1.
5. `Start` runs on each, all at once.

`Init` and `Start` only run on Services and Controllers. Modules are never called, so a class in `Modules` or `Shared` can have its own `Start` or `Init` methods.

A broken `Init` stops the boot. A broken `Start` only stops that one service.

## Client and server

Whatever a service puts in `Client` is what the client sees under `Framework.Server.ServiceName`.

| In the `Client` table | Server side | Client side |
| --- | --- | --- |
| a function | `function Service.Client:Name(player, ...)` | `Service:Name(...)`, waits for the result |
| `Framework.RemoteSignal()` | `:Fire(player, ...)` `:FireAll(...)` `:FireExcept(player, ...)` `:FireList(players, ...)` `:Connect(function(player, ...))` | `:Fire(...)` `:Connect(function(...))` `:Once` `:Wait` |
| `Framework.RemoteProperty(value)` | `:Set(value)` `:SetFor(player, value)` `:Get()` `:GetFor(player)` `:ClearFor(player)` | `:Get()` `:Observe(function(value))` `.Changed` |

`Framework.RemoteSignal(true)` makes an unreliable signal for things sent every frame.

`self.Server` inside a `Client` method is the service itself.

Arguments from the client are whatever the client decided to send. Type them `any` and check them before use.

`Set` replaces the value for everyone and drops per-player values. `SetFor` gives one player their own value.

## Global types

Two files, both at the top of the MainModule.

**`Types`** is where every shared type lives. Any script can use them:

```lua
local Types = require(script:FindFirstAncestor("MainModule").Types)

local options: Types.VFXOptions = { Duration = 2 }
```

Already in there: `Signal<T...>`, `Connection`, `Trove`, `RemoteSignal<T...>`, `RemoteProperty<T>`, `ClientRemoteSignal<T...>`, `ClientRemoteProperty<T>`, `PlayerData`, `DataPath`, `DataService`, `DataController`, `State<Context>`, `StateMachine<Context>`, `AnimationSource`, `AnimationOptions`, `AnimationHandler`, `SoundSource`, `SoundOptions`, `SoundHandler`, `VFXTarget`, `VFXOptions`, `VFXService`, `VFXController`, `PreloadController`.

**`Index`** says what each `Framework.X.Y` is. Names listed there get autocomplete and checking; everything else stays loose and never errors.

```lua
export type Services = {
	VFXService: Types.VFXService,
	[string]: any,
}

export type Common = {
	AnimationConfig: typeof(require(script.Parent.Common.Config.AnimationConfig)),
	[string]: any,
}
```

Two ways to list something:

- `typeof(require(...))` for a module that does not require the framework. That is the data and config in `Common`. Those modules may still require `Types`.
- A type written in `Types` for a module that does require the framework, which is every service, controller and handler. Using `typeof(require(...))` on those sends the type checker in a circle and it gives up.

Without `--!strict`, a value you do not annotate is loose in the checker even when autocomplete shows its type.

## Classes and instance variables

Classes are ordinary Luau. Put them in `Common/Shared/Classes` or `Modules`, declare the instance type in `Types`, and every script sees the fields.

```lua
export type Enemy = {
	Health: number,
	Model: Model,
	TakeDamage: (self: Enemy, amount: number) -> (),
}
```

```lua
local Types = require(script:FindFirstAncestor("MainModule").Types)

local Enemy = {}
Enemy.__index = Enemy

function Enemy.new(model: Model): Types.Enemy
	local self = setmetatable({
		Health = 100,
		Model = model,
	}, Enemy)
	return self :: any
end

function Enemy:TakeDamage(amount: number)
	self.Health -= amount
end

return Enemy
```

Instance references at the top of a file are fine too. Anything loaded at boot may wait while it loads:

```lua
local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local ScreenGui = PlayerGui:WaitForChild("Hud") :: ScreenGui
local CoinsLabel = ScreenGui:WaitForChild("Coins") :: TextLabel
```

## Players and characters

```lua
Framework.OnPlayerAdded(function(player: Player, trove: Types.Trove) end)
Framework.OnPlayerRemoving(function(player: Player) end)
Framework.OnCharacterAdded(function(character: Model, player: Player, trove: Types.Trove) end)
Framework.GetPlayerTrove(player)
Framework.GetCharacterTrove(character)
```

Players and characters that already exist are passed in straight away. The player trove is cleaned when the player leaves, the character trove when the character is removed.

On the client `OnPlayerAdded` covers everyone, `OnCharacterAdded` covers only your own character.

## Signal and Trove

```lua
local changed: Types.Signal<number> = Framework.Signal.new()
local connection = changed:Connect(function(value: number) end)
changed:Once(function(value: number) end)
changed:Fire(5)
local value = changed:Wait()
connection:Disconnect()
changed:DisconnectAll()
```

```lua
local trove = Framework.Trove.new()
trove:Add(instance)
trove:Add(function() end)
trove:Add(object, "MethodName")
trove:Connect(signal, callback)
local child = trove:Extend()
trove:AttachToInstance(instance)
trove:Remove(object)
trove:Clean()
```

A trove cleans up Instances, connections, functions, threads, and any table with `Destroy`, `Disconnect` or `Clean`.

## The monster

A player is the monster. An admin can try it from the console (**F2**):

| Command | What it does |
| --- | --- |
| `monster me` | makes you the monster, until `monster me false` |
| `spawnDummy 3` | stands three test dummies in front of you; they come back after dying |
| `clearDummies` | removes them |

| Input | Gamepad | Action |
| --- | --- | --- |
| Left mouse | R2 | hit; with someone in hand, swing them into everyone in front |
| E | X | pick up and carry; while dragging, switch to carrying; with the spike out, run them through and carry them on it |
| Q | Y | grab by the leg and drag; while carrying, switch to dragging |
| Right mouse | L2 | throw whoever is held high into the air, the way the camera looks; the landing kills them. Whoever is on the spike is fired off it instead, and pinned to what they hit |
| R | R1 | tear a limb off whoever is held; they bleed out from it |
| V | D-pad right | kill whoever is held, or whoever is bleeding out in front, with a random kill move |
| T | D-pad left | grow the left hand into a spike, or put it away |
| G | B | let go |
| Left Shift | L3 | burst of speed |
| H | R3 | whip out a tendril: it reels in whoever is near the aim, or hauls the monster to a wall |
| B | L1 | leap and slam the ground, which throws everyone near it |
| Z | Select | silent mode, on and off: no footsteps and no warnings, but slower; it ends with the first attack or grab |
| C | D-pad down | crouch, on and off |

Speeds, damage, reach and cooldowns are in `Common/Config/MonsterConfig`. Everyone else holds **Left Shift** (L3 on a controller) to run, which gives their character the attribute `IsRunning`. `Common/Config/SurvivorConfig` has their speeds, and their size next to the monster. To slow someone down for a while, set the attribute `SpeedMultiplier` on their character rather than changing `WalkSpeed`. A rig named `Monster` in `Server/Assets` becomes the monster's body; without one, the player's avatar is rebuilt as R6 and scaled up. The server decides every hit and grab.

```lua
Framework.Services.MonsterService:SetMonster(player, true)
Framework.Services.DummyService:Spawn(CFrame.new(0, 0, 0))
```

`Server/Modules/MonsterBody` holds the abilities and only knows about a character, so an AI can use the same ones: `MonsterBody.new(rig)`, then `:Grab("Drag")`, `:Throw(direction)` and the rest.

### Pinning

`PinService` nails someone to a wall, a floor or a ceiling. They hang there bleeding until another player holds the **Pull them free** prompt, or until the spike gives way after 45 seconds. While it lasts, their character has the attributes `IsPinned` and `PinEndsAt`. `Common/Config/PinConfig` has the numbers.

To try the rescue alone, run `pinDummy`, which spawns a dummy and fires it the way you are looking, then pull it free.

### Ragdolls

`Server/Modules/Ragdoll` works on any character, R6 or R15. Hits, stabs and rushes knock victims over, and so does landing from too high. `Common/Config/RagdollConfig` sets how loose bodies are and how long they twitch after death.

```lua
Framework.Modules.Ragdoll.EnableFor(character, 2) -- limp, then gets up
Framework.Modules.Ragdoll.Launch(character, Vector3.new(0, 60, 0), 2)
```

### Bleeding out

A hit that takes a victim's last health puts them down instead of killing them. They have 30 seconds, less for each lost limb, and another player can hold the prompt on them to stop the bleeding. Hitting someone who is down, or one hit far past their health, kills. Spike wounds also bleed for a while. `Common/Config/BleedOutConfig` has the numbers.

Deal damage through `Framework.Services.BleedOutService:Damage(character, amount)` to get this. A character has the attributes `IsBleedingOut` and `BleedOutEndsAt` while down, for UI.

### Head trauma

Every hit a survivor lives through adds to the `BrainDamage` attribute on their character, from 0 to 1 and gone when they are fine. It breaks up their voice for everyone who hears it, and wears off slowly once they have not been hit for a while. A respawn clears it. `Common/Config/BrainDamageConfig` says how much a hit does and how long recovery takes, and `Scramble` in `VoiceConfig` how it sounds.

`headTrauma me 60` in the console gives you 60% of it and `headTrauma me 0` cures it. `testVoice me HeadTrauma` lets you hear the voice at its worst.

```lua
Framework.Services.BrainDamageService:Hurt(character, 40)
```

### Kill moves

`Common/Config/KillConfig` lists every kill: who it works on, whether it needs the spike, how long it takes, and what happens at which moment. The first hit is the one that kills. Copy an entry to add one. `HeldUntil` on a hit hangs the torn off piece from the left hand until then, and the effect `Blood` draws more blood without a new wound.

`CheesePull` stretches the victim between both hands until they snap. Letting go (**G**) before that leaves them alive, slower and with a stretched waist. `Common/Config/StretchConfig` has the numbers, and the character has the attribute `IsStretching` while pulled and `IsStretched` afterwards.

A part named `HandSpike` in `Server/Assets`, pointing down, replaces the plain spike.

### Playing as a survivor

Survivors are in third person, except inside a hiding place. They swing and throw at whatever is under the mouse, or in the middle of the screen on a gamepad or a phone. The monster is locked in first person, and sees its own body and arms. `Common/Config/CameraConfig` has a switch for each, and how far back the camera can go. Nobody has a name or health bar over their head.

Text chat is hidden for everyone: the window, the input bar and the bubbles. Voice chat still works. `Common/Config/ChatConfig` turns it back on. Cmdr's `announce` writes to the chat, so its messages are not seen while it is hidden.

What holds them back is in `Common/Config/SurvivorConfig`:

- **Stamina** runs out after 7 seconds of running, and swinging a weapon or hopping on costs some too. Once it is empty they cannot run until about a third is back. A thin line at the bottom of the screen shows it.
- **Hurt** survivors slow down below 60% and again below 30% of their health.
- **Carrying** a weapon or a bear trap slows them a little. They hold one item at a time.

For effects and UI, the character has the attributes `Stamina` (0 to 1), `IsExhausted` and `HurtLevel` (1 or 2). To make something else tiring, call `SurvivorService:Spend(character, amount)`; it returns false when they are too tired.

### Fighting back

Survivors can slow, blind and stop the monster for a while. Nothing here kills it, and after a stun it cannot be stunned again for a few seconds, except by a victim breaking free. All the numbers are in `Common/Config/FightConfig`.

| Input | Gamepad | Action |
| --- | --- | --- |
| Q | Y | hop on a monster in reach, or let go |
| Space, mashed | A | hold on while riding, or break free of its hand; the monster shakes riders off with it |
| E | X | pick up a weapon, flare or bear trap |
| Left mouse | R2 | swing, throw or set down what they carry |
| G | B | drop it; a used weapon breaks |

- **Hopping on:** up to four at once. Each one slows the monster, the first covers its eyes, and three hanging on long enough pull it down. It shakes them off by mashing Space or rushing, and can pluck off anyone whose grip is nearly gone.
- **Breaking free:** works while carried or dragged. Riders and weapon hits help whoever is held.
- **Weapons:** each hit slows the monster, and two in quick succession stun it. They break after three hits. They work from its back and from inside its hand.
- **Flares:** blind a monster that faces them and slow one close by. Used in its hand or on its back, a flare goes in its face.
- **Bear traps:** hold the first monster to step in one, and leave it limping.

Put items on the map by tagging a part or model `Weapon`, `Flare` or `BearTrap` in Studio. Something taken comes back after a while. An Attachment named `Grip` inside sets where the hand holds it, with its Y axis along the item.

To try it alone, use the console (**F2**):

| Command | What it does |
| --- | --- |
| `spawnMonster` | a test monster that chases and grabs you, but never kills; `spawnMonster false` stands still |
| `clearMonster` | removes it |
| `fightItems` | puts a weapon, a flare and a bear trap in front of you |
| `climbDummies 3` | makes dummies hop on you if you are the monster, or on the closest monster; run `spawnDummy 3` first |

Anything else that stops the monster should go through `FightService:Stun(body, seconds, animationName)`, which respects the pause between stuns.

### Doors and barricades

Players open and shut doors with **E**, and the monster with **F** (D-pad up). A door the monster walks into while it rushes, carries or drags someone bursts open by itself.

Survivors can push large furniture: **E** takes hold, it stays in front of them and turns with them, and **E** again lets go. A piece standing in front of a door, on either side, keeps it from moving. The monster gets through by hitting it or rushing at it. After `HitsToBreak` hits the furniture breaks, the door flies open, and the piece comes back to its place later.

All the numbers are in `Common/Config/DoorConfig`. To try it alone, block a door, stand behind it, and run `spawnMonster` from the other side.

| Tag | On | What it needs |
| --- | --- | --- |
| `Door` | a door model, placed shut | its pivot on the hinge; the attribute `OpenAngle` in degrees, negative to swing the other way; a part named `Leaf`; `StartsOpen` if it should |
| `Pushable` | a furniture model | nothing else; what stands on top of it, in the same folder, moves with it |

### Animations

`Common/Config/MonsterAnimationConfig` lists the movement animations, for R6 players and the monster alike: `Idle`, `Walk`, `Run` (also the monster's burst of speed), `Jump`, `Fall`, `Landing`, `CrouchIdle`, `CrouchWalk` and `DragWalk`, plus `Throw`. One with `Monster` in front, such as `MonsterWalk`, is the monster's own version. An animation named after another move (`Attack`, `SpikeAttack`, `SpikeOut`, `SpikeIn`, `Carry`, `Drag`, `Rip`, `Rush` or any kill in `KillConfig`) plays when the monster does it, and `CarryHold` and `DragHold` loop while it holds someone. `Assets/Animations/MonsterDefaults` fills in for any the rig does not have. All of them are published to the group that owns the game, and their asset ids are in that config. After editing one, publish it to the group again and update its id. With the id at 0, Studio plays the saved copy instead; a live game cannot.

### Gore

`Common/Config/GoreConfig` sets the `Level`: `Full`, `Light` (a little blood, nothing comes off) or `Off`. Full needs an 18+ rating on Roblox.

Each player's own machine draws the blood with [BloodEngine](https://github.com/rotntake/BloodEngine) (MIT), which is in `Packages/BloodEngine` with its PBR splatters. Droplets stick to whatever they hit, characters included, and gather into pools, and a bleeding body leaves a trail when it is dragged. `GoreConfig` says how much blood there is, and `Common/Config/BloodConfig` how it looks and how long it stays. To spill some, call `GoreService:Bleed(character, amount, direction)` on the server or `GoreController:Bleed(part, amount, duration, direction)` on a client, with an amount from 0 to 1.

A player's sight fades while they bleed out. `Common/Config/BleedOutConfig` sets how.

`Common/Config/GibConfig` names the gib pack and says how it is laid out. It is looked for in `Server/Assets`, then in Workspace, and moved out of Workspace when the game starts. Scripts in it are removed. A lost limb leaves a stump from `Limbs`, a lost head becomes one from `Head`, some kills open the torso with one from `Torso`, and chunks from `GFX` fly off. The pack fits R6 bodies; an R15 one still loses limbs, but gets no stump or torn torso.

## Sound effects

`Common/Config/SoundConfig` has every sound effect in the game and says what sets each one off: `Moves` when the monster starts something, `Hits` when it connects, `Wounds` when a body is torn up, and `Cues` with the clips themselves. A cue picks one of its clips at random and can set off others with it, which is how a torn limb gets its tear, crack and drip. Copy an entry to add one. A new kill needs nothing: its wounds already have sounds, and `Kill` covers the start of it.

`Gore` in the same file sets the bass, grit and loudness that every flesh and bone sound goes through, and `Hush` sets how far the outdoors drops away after a kill.

To use your own sound, put a `Sound` with the cue's name in `Assets/Sounds`, or a folder with that name and a few Sounds in it. Those play instead.

```lua
Framework.Services.SoundEffectService:Play("HeadTorn", character) -- on the server, for everyone
Framework.Controllers.SoundEffectController:Play("BoneSnap", part) -- on the client, for that player
```

To hear one alone, run `testSound HeadTorn` in the console (**F2**).

The server only announces what clients cannot see. `MonsterSoundController` plays the monster's footsteps, jumps and breathing, and `VictimSoundController` plays screams, choking and bodies hitting the floor, on test dummies too.

The clips are Pro Sound Effects recordings from Roblox's Creator Store, which any experience may use.

## Atmosphere

A night in the forest, made on each player's own screen while the game runs. It never changes the Lighting saved in the place, and turning it off puts everything back.

- **Night, fog and colour:** low moonlight, drifting fog and drained colour. The monster sees better in the dark.
- **Sound:** wind that gusts, insects, owls, branches snapping, and a house that creaks. Indoors, the outside goes muffled.
- **Dread:** as the monster nears, the insects stop first. Then come a low drone and a heartbeat, and colour drains away. A crouching monster gives much less warning, and a silent one gives none: the warnings fade as if it had walked away.
- **Camera:** steady. `HasCameraSway` adds a slight sway and step, stronger with dread.

`atmosphere false` in the console turns it off for everyone, and `atmosphere true` turns it back on. `Common/Config/AtmosphereConfig` has a switch for each part and every number. To light the map by hand, set `HasLighting` to `false` and the rest keeps working.

### Seeing someone die

A survivor who sees a death goes into shock for about seven seconds: blurred sight, drained colour, dark edges, deadened hearing, a pounding heart and panicked breathing. The closer it was, the worse it is. A death close behind them counts for less, and one behind a wall not at all. The monster is never shocked. The camera does not move.

To see it alone, stay a survivor, run `spawnDummy`, then `killDummies`, and close the console. `Common/Config/ShockConfig` has the settings.

### Scares

`ScareController` runs on each survivor's own machine and decides when something happens. It waits a different time after each scare, sometimes seconds and sometimes minutes. It never repeats the last few, wears out the ones that have played most, and saves the big ones for when tension has built up. While the real monster is near, it does nothing. A silent monster counts as not being there, so neither a scare nor the lack of one gives it away.

| Scare | What happens |
| --- | --- |
| `HouseDoor` | a door nobody is near creaks open or slams, for everyone |
| `Lights` | the lights go out one after the other, towards the player, for everyone |
| `Lightning` | far off, with the thunder a few seconds later, for everyone |
| `StepsOverhead` | someone walks across the floor above and stops right over you |
| `StepsBehind` | steps that walk when you walk, and stop one step late |
| `StepsOutside` | while hiding: steps come up to the door, wait, and leave |
| `Knock`, `Thud`, `Whisper` | from a shut door, from another room, and right behind you |
| `FalseDread` | the drone and the heartbeat, with no monster |
| `Flashlight` | yours goes out |
| `Glimpse` | a figure in the monster's shape at the edge of sight, gone when you look straight at it |
| `BehindYou` | steps and a whisper, and sometimes a figure when you turn round |
| `ColdSpot` | the room turns cold and blue, and breath shows |
| `FogBank`, `Hush`, `EyesInTrees`, `TwigSnap`, `BirdsBurst`, `DistantScream` | in the forest |
| `Reveal` | the real monster comes into view: a hard sting, and your sight snaps in on it; never random |
| `Catch` | your view is pulled to the monster's face as it grabs you; never random |

In the console (**F2**), `scare Glimpse` plays one on you after three seconds, `scare Lights me 0` at once, and `scares false` turns the random ones off. `Common/Config/ScareConfig` has every weight and number. To add one, give it an entry there and a function of the same name in `Client/Modules/Scares`.

### How the monster looks

Everyone else's screen darkens the monster's avatar, gives it pale eyes and makes its head twitch. The monster does not see this on itself. Its eyes shut in silent mode. The figures in the scares get the same eyes. `Common/Config/MonsterLookConfig` has the numbers, and `IsEnabled = false` shows the plain avatar.

### Flashlight

Survivors turn it on and off with **T** (D-pad left). Everyone sees the beam, the monster too. It flickers and may die while the monster is close and not silent, and pressing **T** again and again may bring it back early. `Common/Config/FlashlightConfig` has the numbers.

### Hiding

**R** (RB) hides in anything tagged `HidingSpot`, and gets out again. The monster cannot touch someone in there. It has to hold **F** (D-pad up) at the right one, and then they are in its hand. It can hear them breathing from about 22 studs, unless they hold **Space** (A) to hold their breath. That lasts seven seconds, and running out ends in a gasp.

To try it alone: `spawnMonster`, then hide, and it comes to look. As the monster, run `spawnDummy 3` and `hideDummies`, then search for them. `Common/Config/HidingConfig` has the numbers.

### Being tired, hurt or hunted

`SensesController` shows a survivor what state they are in: darkness closing in with each breath, colour draining, blurred distance and dulled hearing. Breath mists in the cold, and dust shows where light falls. A hurt head (the attribute `BrainDamage`, 0 to 1) makes them see others twice, smears colour, rings in their ears and, when bad, blacks out for under half a second. Nothing shakes the camera or puts blood on the screen.

`testSenses Brain 1` shows one for ten seconds; the others are `Tired`, `Hurt` and `Fear`. `Common/Config/SensesConfig` has the numbers.

### Tags for the map

Three tags are for the map. Add them in Studio's Properties window:

| Tag | On | What it does |
| --- | --- | --- |
| `FlickerLight` | a light, or anything with lights inside | flickers and cuts out as the monster comes near |
| `HidingSpot` | a model a person fits in | survivors can hide in it; an Attachment inside named `Hide`, at floor level, sets where they stand and which way they look out |
| `IndoorZone` | invisible parts filling the rooms | says exactly where indoors is; without any, the game looks for a roof and walls |

## Voice

Players' voices go through `VoiceService`, which changes them while something is happening to the speaker:

| Effect | When | Sounds |
| --- | --- | --- |
| `Player` | always, except for the monster | squeaky, like helium |
| `Monster` | they are the monster | deep, rough and carries further |
| `Held` | the monster is carrying or dragging them | shaky |
| `HeadTrauma` | the character has `BrainDamage` | slurred, warped, stuttering and cutting out, worse the higher it is |
| `BleedingOut` | the character has the attribute `IsBleedingOut` | weak, and only heard close by |
| `Muffled` | a hand is over their mouth | hardly any words, and only heard right next to them |
| `Dead` | they are dead, until they respawn | silent |

`Common/Config/VoiceConfig` has the settings of each. An effect turns on with a character attribute, so a new one only needs an entry there with the attribute's name. For anything that is not an attribute:

```lua
Framework.Services.VoiceService:SetEffect(player, "Muffled", true)
```

To hear one alone, run `testVoice me Monster` in the console (**F2**) and talk; `testVoice me Monster false` turns it off.

It takes over from Roblox's default voice, so `VoiceChatService` needs `EnableDefaultVoice` off and `UseAudioApi` set to `Enabled`. Rojo sets both; without Rojo, set them in the Properties window, because scripts are not allowed to. The place needs voice chat switched on under **Experience Settings > Communication**, and only players Roblox lets use voice can talk.

### Mimicry

The monster can pass for a player. **X** turns it on and off: whatever the monster's player says is heard from the monster two seconds later with the same `Player` effect as everyone else, instead of the monster's. They hear it too, and match it to someone by ear with **=** (higher) and **-** (lower). The pitch is kept for next time, and it ends when they stop being the monster.

This shifts the speaker's own voice; it does not copy anyone's. Roblox lets no game record a voice, or read its frequencies to match them automatically. `Mimic` in `VoiceConfig` has the delay (up to 5 seconds) and the pitch limits. The player has the attributes `IsMimicking` and `MimicPitch`, for UI.

## Covering someone's mouth

Hold **F** (D-pad up) near another player to put a hand over their mouth, and let go to stop. The holder is pulled along behind the victim, who walks slower and breaks free by pressing jump ten times. It also ends if either is grabbed, knocked down or killed. The monster covers the mouth of whoever it is carrying or dragging. Works on test dummies.

`Common/Config/MuffleConfig` has the reach, speeds and struggle. The animations are `MuffleHold` and `Muffled`, found the same way as the monster's. While it lasts, the characters have the attributes `IsMuffling` and `IsMuffled`.

## Getting it into a place

- **Rojo**: `rojo serve`, then Connect in the Studio plugin. The Rojo version in `aftman.toml` has to match the plugin.
- **File**: `rojo build model.project.json --output MHNRFrame.rbxm`, then drag the file into ServerScriptService. It is a folder holding `Loader` and `MainModule` together. It has the code and the empty asset folders, not the assets made in Studio.
- **Asset id**: publish the MainModule as a model, then change the loader's first line to `require(assetId)`.

The MainModule must sit in ServerScriptService or ServerStorage. Anywhere else it refuses to start, because its `Server` folder would be sent to players. `Loader` expects the MainModule right beside it; if you keep the module somewhere else, point the loader's `require` at it. Calling `Start` twice is harmless.

Start it as the server boots, not later. The client loader reaches players through StarterPlayerScripts, which a player only copies when they join.

Rojo owns the scripts while it is connected: edit the files in `src` and `loader`, not the copies in Studio. Do not move or rename the `src` folder while `rojo serve` is running, it crashes the server and you have to reconnect.

## Checking the code

```
rojo sourcemap default.project.json --output sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json --defs=globalTypes.d.luau --flag:LuauSolverV2=false --ignore="**/Packages/**" src loader
selene src loader
```

`globalTypes.d.luau` is the Roblox API definition file from the luau-lsp repository. It is not committed.

## Third-party code

Both are unmodified copies in `Server/Packages`. Everything else in `src` is written for this project.

- **ProfileStore** by loleris (MAD STUDIO), from github.com/MadStudioRoblox/ProfileStore at commit `45c9847`. Apache-2.0.
- **Cmdr** v1.13.1 by evaera, from github.com/evaera/Cmdr at commit `abd8564`. MIT.

Both licences ask that their text travels with the code. That only matters if the MainModule is ever handed out or published as a model; the texts are in each project's repository.

Cmdr is written with newer Luau syntax than the pinned tools understand, which is one reason `Packages` is skipped by the type check and lint. An editor may underline its files; that is the editor being behind, not a problem in the game.
