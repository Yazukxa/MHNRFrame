local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local AtmosphereConfig = Framework.Common.AtmosphereConfig
local SoundHandler = Framework.Shared.SoundHandler

local EVENT_PITCH_SPREAD = 0.08
local EVENT_HEIGHT = 8
local EVENT_ROLL_OFF_START = 15
local EVENT_ROLL_OFF_END = 220

export type Mood = {
	Indoors: number, -- 0 outside, 1 inside
	Dread: number, -- 0 to 1
	Silence: number, -- 0 with the forest alive, 1 with it holding its breath
	Gust: number, -- 0 to 1
	HasHeartbeat: boolean,
}

-- The sounds of the place itself, heard by this player only.
local AmbienceMixer = {}
AmbienceMixer.__index = AmbienceMixer

local function lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

local function createLoop(name: string, soundId: string, parent: Instance): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = parent
	sound:Play()
	return sound
end

local function pickNextTime(interval: NumberRange): number
	return os.clock() + lerp(interval.Min, interval.Max, math.random())
end

function AmbienceMixer.new(trove: Types.Trove)
	local outdoorGroup = trove:Add(Instance.new("SoundGroup"))
	outdoorGroup.Name = "OutdoorAmbience"
	outdoorGroup.Volume = 1
	outdoorGroup.Parent = SoundService
	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = 0
	equalizer.MidGain = 0
	equalizer.HighGain = 0
	equalizer.Parent = outdoorGroup

	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "Ambience"
	folder.Parent = SoundService

	local self = setmetatable({
		Beds = {} :: { [string]: Sound },
		Equalizer = equalizer,
		OutdoorGroup = outdoorGroup,
		Drone = nil :: Sound?,
		Folder = folder,
		NextBeatTime = 0,
		NextEventTime = 0,
	}, AmbienceMixer)

	if AtmosphereConfig.HasAmbience then
		for name, bed in AtmosphereConfig.Beds :: { [string]: any } do
			local sound = createLoop(name, bed.SoundId, folder)
			if bed.Outdoor > 0 then
				sound.SoundGroup = outdoorGroup
			end
			self.Beds[name] = sound
		end
		self.NextEventTime = pickNextTime(AtmosphereConfig.Events.Outdoor.Interval)
	end
	if AtmosphereConfig.HasDread then
		self.Drone = createLoop("Drone", AtmosphereConfig.Drone.SoundId, folder)
	end
	return self
end

function AmbienceMixer.PlayEvent(self, position: Vector3, isIndoors: boolean)
	local events = if isIndoors then AtmosphereConfig.Events.Indoor else AtmosphereConfig.Events.Outdoor
	local angle = math.random() * math.pi * 2
	local distance = lerp(events.Distance.Min, events.Distance.Max, math.random())
	local offset = Vector3.new(math.cos(angle) * distance, EVENT_HEIGHT, math.sin(angle) * distance)

	local source = Instance.new("Sound")
	source.Name = "AmbientEvent"
	source.SoundId = events.SoundIds[math.random(#events.SoundIds)]
	source.RollOffMode = Enum.RollOffMode.InverseTapered
	source.RollOffMinDistance = EVENT_ROLL_OFF_START
	source.RollOffMaxDistance = EVENT_ROLL_OFF_END
	SoundHandler.PlayAt(source, position + offset, {
		Volume = events.Volume,
		PlaybackSpeed = 1 + (math.random() * 2 - 1) * EVENT_PITCH_SPREAD,
	})
	source:Destroy()
end

function AmbienceMixer.Thump(self, volume: number)
	local heartbeat = AtmosphereConfig.Heartbeat
	local sound = Instance.new("Sound")
	sound.Name = "Heartbeat"
	sound.SoundId = heartbeat.SoundId
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = heartbeat.Region
	SoundHandler.Play(sound, self.Folder, { Volume = volume, PlaybackSpeed = heartbeat.PlaybackSpeed })
	sound:Destroy()
end

function AmbienceMixer.UpdateHeartbeat(self, dread: number)
	local heartbeat = AtmosphereConfig.Heartbeat
	local strength = math.clamp((dread - heartbeat.StartsAt) / (1 - heartbeat.StartsAt), 0, 1)
	local now = os.clock()
	if strength <= 0 or now < self.NextBeatTime then
		return
	end
	self.NextBeatTime = now + 60 / lerp(heartbeat.BeatsPerMinute.Min, heartbeat.BeatsPerMinute.Max, strength)

	local volume = heartbeat.Volume * strength
	self:Thump(volume)
	task.delay(heartbeat.ThumpGap, function()
		if self.Folder.Parent then
			self:Thump(volume * heartbeat.SecondThumpVolume)
		end
	end)
end

function AmbienceMixer.Update(self, mood: Mood)
	for name, bed in AtmosphereConfig.Beds :: { [string]: any } do
		local sound = self.Beds[name]
		if not sound then
			continue
		end
		local volume = lerp(bed.Outdoor, bed.Indoor, mood.Indoors)
		if bed.StopsForMonster then
			volume *= 1 - mood.Silence
		end
		if bed.FollowsGusts then
			volume *= lerp(0.5, 1.3, mood.Gust)
		end
		sound.Volume = volume
	end
	self.Equalizer.HighGain = AtmosphereConfig.IndoorMuffle * mood.Indoors

	if self.Drone then
		self.Drone.Volume = AtmosphereConfig.Drone.Volume * mood.Dread
	end
	if AtmosphereConfig.HasDread and mood.HasHeartbeat then
		self:UpdateHeartbeat(math.max(mood.Dread, Framework.Controllers.ShockController:GetLevel()))
	end

	if not AtmosphereConfig.HasAmbience or os.clock() < self.NextEventTime then
		return
	end
	local isIndoors = mood.Indoors > 0.5
	local events = if isIndoors then AtmosphereConfig.Events.Indoor else AtmosphereConfig.Events.Outdoor
	self.NextEventTime = pickNextTime(events.Interval)
	local camera = Workspace.CurrentCamera
	if camera and mood.Silence < 0.2 then
		self:PlayEvent(camera.CFrame.Position, isIndoors)
	end
end

return AmbienceMixer
