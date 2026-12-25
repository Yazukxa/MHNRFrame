local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local BleedOutConfig = Framework.Common.BleedOutConfig
local SoundConfig = Framework.Common.SoundConfig
local SoundHandler = Framework.Shared.SoundHandler

local GROUP_NAME = "SoundEffects"
local GORE_GROUP_NAME = "Gore"
local OUTDOOR_GROUP_NAME = "OutdoorAmbience"
local GIBS_FOLDER_NAME = "LooseGibs"
local FULL_VOLUME_DISTANCE = 8
local DRIP_AMOUNT = 0.25 -- blood up to this much drips, and a full burst spurts
local GIB_FALL_SPEED = 8
local GIB_WATCH_DURATION = 4
local HEARTBEAT_GAP = 0.2
local CLEAN_UP_DELAY = 0.5
local SLOWEST_HEARTBEAT, FASTEST_HEARTBEAT = 1.2, 0.55

-- Plays the cues in SoundConfig. MonsterSoundController and VictimSoundController decide when for
-- anything a character does, and the server says when for the rest.
local SoundEffectController = {}

local soundsByCue: { [string]: { Sound } } = {}
local lastSounds: { [string]: Sound } = {}
local lastPlayedAt: { [string]: number } = {}
local random = Random.new()

local function createSound(cueName: string, cue: Types.SoundCue, clip: Types.SoundClip): Sound
	local sound = Instance.new("Sound")
	sound.Name = cueName
	sound.SoundId = `rbxassetid://{clip.Id}`
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = NumberRange.new(clip.From, clip.To)
	sound.Volume = clip.Volume * (cue.Volume or 1)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = if cue.IsGore then SoundConfig.Gore.FullVolumeDistance else FULL_VOLUME_DISTANCE
	sound.RollOffMaxDistance = cue.Distance or math.huge
	return sound
end

-- Sounds made in Studio come first.
local function loadCue(cueName: string, cue: Types.SoundCue, group: SoundGroup)
	local sounds: { Sound } = {}
	local ownSound = Framework.Assets.Sounds:FindFirstChild(cueName, true)
	if ownSound and ownSound:IsA("Sound") then
		table.insert(sounds, ownSound)
	elseif ownSound then
		for _, descendant in ownSound:GetDescendants() do
			if descendant:IsA("Sound") then
				table.insert(sounds, descendant)
			end
		end
	end

	if #sounds == 0 and cue.Clips then
		local folder = Instance.new("Folder")
		folder.Name = cueName
		for _, clip in cue.Clips do
			local sound = createSound(cueName, cue, clip)
			sound.Parent = folder
			table.insert(sounds, sound)
		end
		folder.Parent = Framework.Assets.Sounds
	end
	for _, sound in sounds do
		sound.SoundGroup = group
	end
	soundsByCue[cueName] = sounds
end

local function pickSound(cueName: string): Sound?
	local sounds = soundsByCue[cueName]
	if #sounds == 0 then
		return nil
	end
	local index = random:NextInteger(1, #sounds)
	if sounds[index] == lastSounds[cueName] then
		index = index % #sounds + 1
	end
	lastSounds[cueName] = sounds[index]
	return sounds[index]
end

-- Returns the cue's own sound, for stopping it early. It is nil when there is none to play.
function SoundEffectController:Play(cueName: string, parent: BasePart?, volumeScale: number?): Sound?
	local cue = SoundConfig.Cues[cueName]
	if not cue then
		error(`"{cueName}" is not in SoundConfig.Cues`, 2)
	end
	-- A sound that goes with this one can come due after its part is gone.
	if parent and not parent:IsDescendantOf(Workspace) then
		return nil
	end
	local now = os.clock()
	if cue.Gap and now - (lastPlayedAt[cueName] or -math.huge) < cue.Gap then
		return nil
	end
	lastPlayedAt[cueName] = now

	for otherCueName, delays in cue.Also or {} do
		for _, delay in if typeof(delays) == "table" then delays else { delays } do
			task.delay(delay, self.Play, self, otherCueName, parent, volumeScale)
		end
	end
	local sound = pickSound(cueName)
	if not sound then
		return nil
	end
	local speed = sound.PlaybackSpeed * (if cue.Speed then random:NextNumber(cue.Speed.Min, cue.Speed.Max) else 1)
	local playingSound = SoundHandler.Play(sound, parent, {
		Volume = sound.Volume * (volumeScale or 1),
		PlaybackSpeed = speed,
	})
	if sound.PlaybackRegionsEnabled then
		local region = sound.PlaybackRegion
		local rise = cue.Rise or 1
		local duration = (region.Max - region.Min) / (speed * (1 + rise) / 2)
		if rise ~= 1 then
			TweenService:Create(playingSound, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
				PlaybackSpeed = speed * rise,
			}):Play()
		end
		if cue.IsFading then
			TweenService:Create(playingSound, TweenInfo.new(duration, Enum.EasingStyle.Quad), { Volume = 0 }):Play()
		end
		Debris:AddItem(playingSound, duration + CLEAN_UP_DELAY)
	end
	return playingSound
end

-- For sounds a place can do without. Quiet when the cue is not in SoundConfig.
function SoundEffectController:PlayIfReady(cueName: string, parent: BasePart?, volumeScale: number?): Sound?
	return if SoundConfig.Cues[cueName] then self:Play(cueName, parent, volumeScale) else nil
end

-- Calls back again and again, at random times within the interval, until it returns false.
function SoundEffectController:Repeat(interval: NumberRange, callback: () -> boolean): thread
	return task.spawn(function()
		while callback() do
			task.wait(random:NextNumber(interval.Min, interval.Max))
		end
	end)
end

local function onBled(part: BasePart?, amount: number, duration: number)
	if not part then
		return
	end
	if duration > 0 or amount >= 1 then
		SoundEffectController:Play("BloodSpurt", part)
	elseif amount <= DRIP_AMOUNT then
		SoundEffectController:Play("BloodDrip", part)
	end
end

-- Splats once, when the gib stops falling.
local function onGibAdded(gib: Instance)
	local part = if gib:IsA("BasePart") then gib else gib:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return
	end
	local endTime = os.clock() + GIB_WATCH_DURATION
	local isFalling = false
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if os.clock() > endTime or not part:IsDescendantOf(Workspace) then
			connection:Disconnect()
			return
		end
		local fallSpeed = -part.AssemblyLinearVelocity.Y
		if fallSpeed > GIB_FALL_SPEED then
			isFalling = true
		elseif isFalling then
			connection:Disconnect()
			SoundEffectController:Play("GibSplat", part)
		end
	end)
end

local function watchGibs()
	local folder = Workspace:WaitForChild(GIBS_FOLDER_NAME, math.huge)
	folder.ChildAdded:Connect(onGibAdded)
	for _, gib in folder:GetChildren() do
		onGibAdded(gib)
	end
end

-- Your own heart, faster the less time you have left to be saved.
local function beatHeart(character: Model)
	while character:GetAttribute("IsBleedingOut") and character:IsDescendantOf(Workspace) do
		SoundEffectController:Play("Heartbeat")
		task.wait(HEARTBEAT_GAP)
		SoundEffectController:Play("Heartbeat", nil, 0.7)
		local endsAt = (character:GetAttribute("BleedOutEndsAt") or 0) :: number
		local timeLeft = (endsAt - Workspace:GetServerTimeNow()) / BleedOutConfig.Duration
		task.wait(math.lerp(FASTEST_HEARTBEAT, SLOWEST_HEARTBEAT, math.clamp(timeLeft, 0, 1)) - HEARTBEAT_GAP)
	end
end

local function createGoreGroup(parent: SoundGroup): SoundGroup
	local settings = SoundConfig.Gore
	local group = Instance.new("SoundGroup")
	group.Name = GORE_GROUP_NAME
	group.Volume = 1

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = settings.LowGain
	equalizer.MidGain = settings.MidGain
	equalizer.HighGain = settings.HighGain
	equalizer.Priority = 3
	equalizer.Parent = group

	local distortion = Instance.new("DistortionSoundEffect")
	distortion.Level = settings.Distortion
	distortion.Priority = 2
	distortion.Parent = group

	local compressor = Instance.new("CompressorSoundEffect")
	compressor.Threshold = settings.Threshold
	compressor.Ratio = settings.Ratio
	compressor.GainMakeup = settings.MakeupGain
	compressor.Attack = 0.005
	compressor.Release = 0.15
	compressor.Priority = 1
	compressor.Parent = group

	group.Parent = parent
	return group
end

-- Gore pushes the outdoors down, so a kill is followed by near silence.
local function hushOutdoors(goreGroup: SoundGroup)
	local function hush(child: Instance)
		if child.Name ~= OUTDOOR_GROUP_NAME or not child:IsA("SoundGroup") then
			return
		end
		local compressor = Instance.new("CompressorSoundEffect")
		compressor.Name = "GoreHush"
		compressor.SideChain = goreGroup
		compressor.Threshold = SoundConfig.Hush.Threshold
		compressor.Ratio = SoundConfig.Hush.Ratio
		compressor.Attack = 0.01
		compressor.Release = SoundConfig.Hush.Release
		compressor.GainMakeup = 0
		compressor.Parent = child
	end
	SoundService.ChildAdded:Connect(hush)
	for _, child in SoundService:GetChildren() do
		hush(child)
	end
end

function SoundEffectController:Init()
	local group = Instance.new("SoundGroup")
	group.Name = GROUP_NAME
	group.Volume = SoundConfig.Volume
	group.Parent = SoundService
	local goreGroup = createGoreGroup(group)
	hushOutdoors(goreGroup)
	for cueName, cue in SoundConfig.Cues do
		loadCue(cueName, cue, if cue.IsGore then goreGroup else group)
	end
end

function SoundEffectController:Start()
	Framework.Server.SoundEffectService.Played:Connect(function(cueName: string, part: BasePart?)
		-- The part is nil when it is somewhere this player has not streamed in.
		if part then
			self:Play(cueName, part)
		end
	end)
	Framework.Server.GoreService.Bled:Connect(onBled)
	task.spawn(watchGibs)
	Framework.OnCharacterAdded(function(character: Model, player: Player, trove: Types.Trove)
		if player ~= Players.LocalPlayer then
			return
		end
		trove:Connect(character:GetAttributeChangedSignal("IsBleedingOut"), function()
			if character:GetAttribute("IsBleedingOut") then
				beatHeart(character)
			end
		end)
	end)
end

return SoundEffectController
