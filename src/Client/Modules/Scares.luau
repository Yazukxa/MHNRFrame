local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local ScareConfig = Framework.Common.ScareConfig
local Tags = Framework.Common.Tags

local SOUND_LIFETIME = 6
local MIN_WALK_SPEED = 3
local STEP_HEIGHT = 0.3
local GROUND_SEARCH = 12
local GLIMPSE_TRIES = 16
local WALL_GAP = 2.5 -- between the figure and what is behind it
local HEADROOM = 7

export type Situation = {
	Character: Model,
	RootPart: BasePart,
	Camera: Camera,
	Position: Vector3,
	Speed: number,
	IsIndoors: boolean,
	IsHiding: boolean,
	IsAlone: boolean,
	HasFlashlight: boolean,
	Trove: Types.Trove, -- cleaned when the scare is over, or cut short
	SetMood: (name: string, level: number) -> (), -- Dread, Hush, Fog or Cold
}

type Scare = {
	CanPlay: ((situation: Situation) -> boolean)?,
	-- Waits until it is over. False when it could not happen here after all.
	Play: (situation: Situation) -> boolean,
}

local random = Random.new()

local function playAt(cueName: string, position: Vector3, volumeScale: number?)
	local part = Instance.new("Part")
	part.Name = "ScareSound"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Position = position
	part.Parent = Workspace
	Debris:AddItem(part, SOUND_LIFETIME)
	Framework.Controllers.SoundEffectController:PlayIfReady(cueName, part, volumeScale)
end

local function pick(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function flatten(vector: Vector3): Vector3
	local flat = vector * Vector3.new(1, 0, 1)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
end

local function getSpeed(rootPart: BasePart): number
	return (rootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
end

local function getAngle(camera: Camera, position: Vector3): number
	local offset = position - camera.CFrame.Position
	return if offset.Magnitude > 0.1 then math.deg(math.acos(math.clamp(offset.Unit:Dot(camera.CFrame.LookVector), -1, 1))) else 0
end

local function findGround(position: Vector3, raycastParams: RaycastParams): Vector3?
	local ground = Workspace:Raycast(position, Vector3.yAxis * -GROUND_SEARCH, raycastParams)
	if not ground or Workspace:Raycast(ground.Position + Vector3.yAxis * 0.2, Vector3.yAxis * HEADROOM, raycastParams) then
		return nil
	end
	return ground.Position
end

-- Boards indoors, dead leaves outdoors.
local function getStepCue(position: Vector3): string
	return if Framework.Modules.Surroundings.IsIndoors(position) then "HauntStep" else "HauntLeafStep"
end

local function requestHouse(name: string): Scare
	return {
		Play = function(): boolean
			Framework.Server.ScareService.HouseRequested:Fire(name)
			return true
		end,
	}
end

local function isIndoors(situation: Situation): boolean
	return situation.IsIndoors and not situation.IsHiding
end

local function isOutdoors(situation: Situation): boolean
	return not situation.IsIndoors and not situation.IsHiding
end

-- Fades part of the mood in, holds it, and lets it go again.
local function swell(situation: Situation, name: string, fadeTime: number, holdTime: number)
	situation.Trove:Add(function()
		situation.SetMood(name, 0)
	end)
	situation.SetMood(name, 1)
	task.wait(fadeTime + holdTime)
	situation.SetMood(name, 0)
	task.wait(fadeTime)
end

local function getRandomDirection(): Vector3
	local angle = random:NextNumber(0, math.pi * 2)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function createEyes(position: Vector3, target: Vector3): Model
	local eyes = Instance.new("Model")
	eyes.Name = "Eyes"
	for side = -1, 1, 2 do
		local eye = Instance.new("Part")
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * 0.17
		eye.Material = Enum.Material.Neon
		eye.Color = ScareConfig.Eyes.Color
		eye.Anchored = true
		eye.CanCollide = false
		eye.CanTouch = false
		eye.CanQuery = false
		eye.CastShadow = false
		eye.CFrame = CFrame.lookAt(position, target) * CFrame.new(side * 0.26, 0, 0)
		eye.Parent = eyes
	end
	eyes.Parent = Workspace
	return eyes
end

local function blink(eyes: Model, duration: number)
	for _, eye in eyes:GetChildren() do
		(eye :: BasePart).Transparency = 1
	end
	task.wait(duration)
	for _, eye in eyes:GetChildren() do
		(eye :: BasePart).Transparency = 0
	end
end

-- Somewhere at the edge of what they can see, with a clear view of it.
local function findSeenSpot(situation: Situation, settings: { Distance: NumberRange, Angle: NumberRange }): Vector3?
	local raycastParams = Framework.Modules.Surroundings.GetRaycastParams()
	local eye = situation.Camera.CFrame.Position
	local look = flatten(situation.Camera.CFrame.LookVector)
	for _ = 1, GLIMPSE_TRIES do
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local direction = CFrame.Angles(0, math.rad(pick(settings.Angle) * side), 0):VectorToWorldSpace(look)
		local wall = Workspace:Raycast(situation.Position, direction * (settings.Distance.Max + WALL_GAP), raycastParams)
		local distance = (if wall then wall.Distance else settings.Distance.Max + WALL_GAP) - WALL_GAP
		if distance < settings.Distance.Min then
			continue
		end
		if not wall then
			distance = pick(settings.Distance)
		end
		local ground = findGround(situation.Position + direction * distance, raycastParams)
		if ground then
			local chest = ground + Vector3.yAxis * 4
			if not Workspace:Raycast(eye, chest - eye, raycastParams) then
				return ground
			end
		end
	end
	return nil
end

local function walkOverhead(situation: Situation): boolean
	local settings = ScareConfig.Steps
	local position = situation.Position
	local direction = getRandomDirection()
	local height = Vector3.yAxis * (settings.FloorHeight - 3)
	local stepCount = random:NextInteger(5, 8)
	-- It walks until it is right above them, and stops there.
	for index = 1, stepCount do
		local offset = direction * (stepCount - index) * 2.2
		local target = Vector3.new(situation.RootPart.Position.X, position.Y, situation.RootPart.Position.Z)
		playAt("HauntStep", target + offset + height, settings.OverheadVolume)
		task.wait(pick(settings.OverheadInterval))
	end
	if random:NextNumber() < 0.35 then
		task.wait(random:NextNumber(2, 5))
		local start = situation.RootPart.Position + height
		for index = 1, 6 do
			playAt("HauntStep", start - direction * index * 3, settings.OverheadVolume)
			task.wait(0.24)
		end
	end
	return true
end

-- True if they kept walking to the end of it.
local function walkBehind(situation: Situation, stepCount: number): boolean
	local settings = ScareConfig.Steps
	local rootPart = situation.RootPart
	local startLook = flatten(situation.Camera.CFrame.LookVector)
	for index = 1, stepCount do
		task.wait(settings.BehindInterval * random:NextNumber(0.92, 1.08))
		local look = flatten(situation.Camera.CFrame.LookVector)
		if look:Dot(startLook) < 0 then
			return false
		end
		local closeness = 1 - index / stepCount * 0.4
		local behind = rootPart.Position - look * settings.BehindDistance * closeness - Vector3.yAxis * (3 - STEP_HEIGHT)
		playAt(getStepCue(behind), behind, settings.BehindVolume)
		if getSpeed(rootPart) < MIN_WALK_SPEED then
			return false -- that last step came after they stopped
		end
	end
	return true
end

-- One name for each entry of ScareConfig.Scares.
local Scares: { [string]: Scare } = {
	HouseDoor = requestHouse("HouseDoor"),
	Lights = requestHouse("Lights"),
	Flashlight = requestHouse("Flashlight"),
	StepsOverhead = {
		CanPlay = function(situation)
			local above = situation.Position + Vector3.yAxis * ScareConfig.Steps.FloorHeight
			return situation.IsIndoors and Framework.Modules.Surroundings.IsIndoors(above)
		end,
		Play = walkOverhead,
	},
	StepsBehind = {
		CanPlay = function(situation)
			return not situation.IsHiding and situation.IsAlone and situation.Speed > MIN_WALK_SPEED
		end,
		Play = function(situation)
			walkBehind(situation, random:NextInteger(5, 9))
			return true
		end,
	},
	StepsOutside = {
		CanPlay = function(situation)
			return situation.IsHiding
		end,
		Play = function(situation)
			local look = flatten(situation.RootPart.CFrame.LookVector)
			local feet = situation.RootPart.Position - Vector3.yAxis * (3 - STEP_HEIGHT)
			local side = situation.RootPart.CFrame.RightVector * random:NextNumber(-3, 3)
			for distance = 17, 4, -2.2 do
				playAt("HauntStep", feet + look * distance + side, 0.7)
				task.wait(random:NextNumber(0.75, 1))
			end
			task.wait(random:NextNumber(3, 7)) -- it is standing right there
			for distance = 5, 16, 2.6 do
				playAt("HauntStep", feet + look * distance - side, 0.6)
				task.wait(random:NextNumber(0.7, 0.9))
			end
			return true
		end,
	},
	Lightning = requestHouse("Lightning"),
	ColdSpot = {
		CanPlay = function(situation)
			return situation.IsIndoors
		end,
		Play = function(situation)
			local settings = ScareConfig.ColdSpot
			Framework.Controllers.SoundEffectController:PlayIfReady("ColdGust")
			swell(situation, "Cold", settings.FadeTime, pick(settings.Time))
			return true
		end,
	},
	FogBank = {
		CanPlay = isOutdoors,
		Play = function(situation)
			local settings = ScareConfig.FogBank
			swell(situation, "Fog", settings.FadeTime, pick(settings.Time))
			return true
		end,
	},
	Hush = {
		CanPlay = isOutdoors,
		Play = function(situation)
			swell(situation, "Hush", 1, pick(ScareConfig.Hush.Time))
			return true
		end,
	},
	EyesInTrees = {
		CanPlay = isOutdoors,
		Play = function(situation)
			local settings = ScareConfig.Eyes
			local ground = findSeenSpot(situation, settings)
			if not ground then
				return false
			end
			local position = ground + Vector3.yAxis * pick(settings.Height)
			local eyes = situation.Trove:Add(createEyes(position, situation.Position))
			local endsAt = os.clock() + pick(settings.Time)
			local nextBlinkAt = os.clock() + random:NextNumber(1, 2.5)
			while os.clock() < endsAt do
				task.wait(0.05)
				if (situation.RootPart.Position - position).Magnitude < settings.VanishDistance then
					break
				end
				if os.clock() >= nextBlinkAt then
					blink(eyes, 0.13)
					nextBlinkAt = os.clock() + random:NextNumber(1, 3)
				end
			end
			return true
		end,
	},
	TwigSnap = {
		CanPlay = isOutdoors,
		Play = function(situation)
			local position = situation.Position + getRandomDirection() * random:NextNumber(18, 40)
			playAt("TwigSnap", position)
			if random:NextNumber() < 0.5 then
				-- Whatever it was, it is moving.
				task.wait(random:NextNumber(1.2, 3))
				local direction = getRandomDirection()
				for index = 1, random:NextInteger(3, 6) do
					playAt("HauntLeafStep", position + direction * index * 2.2, 0.9)
					task.wait(random:NextNumber(0.5, 0.8))
				end
			end
			return true
		end,
	},
	BirdsBurst = {
		CanPlay = isOutdoors,
		Play = function(situation)
			playAt("BirdsBurst", situation.Position + getRandomDirection() * random:NextNumber(35, 70) + Vector3.yAxis * 18)
			-- Something frightened them.
			swell(situation, "Hush", 1, pick(ScareConfig.Hush.Time) / 2)
			return true
		end,
	},
	DistantScream = {
		CanPlay = isOutdoors,
		Play = function(situation)
			playAt("VictimAgony", situation.Position + getRandomDirection() * random:NextNumber(95, 130), 0.8)
			swell(situation, "Hush", 1, pick(ScareConfig.Hush.Time) / 2)
			return true
		end,
	},
	Knock = {
		CanPlay = isIndoors,
		Play = function(situation)
			local doors = {}
			for _, model in CollectionService:GetTagged(Tags.Door) do
				local leaf = model:FindFirstChild("Leaf")
				if leaf and leaf:IsA("BasePart") and not model:GetAttribute("IsOpen") then
					local distance = (leaf.Position - situation.Position).Magnitude
					if distance > 8 and distance < 32 then
						table.insert(doors, leaf)
					end
				end
			end
			if #doors == 0 then
				return false
			end
			playAt("HauntKnock", doors[random:NextInteger(1, #doors)].Position)
			return true
		end,
	},
	Thud = {
		CanPlay = function(situation)
			return situation.IsIndoors
		end,
		Play = function(situation)
			local floor = Vector3.yAxis * random:NextInteger(-1, 1) * ScareConfig.Steps.FloorHeight
			playAt("HauntThud", situation.Position + getRandomDirection() * random:NextNumber(18, 34) + floor)
			return true
		end,
	},
	Whisper = {
		CanPlay = function(situation)
			return situation.IsAlone and not situation.IsHiding
		end,
		Play = function(situation)
			local camera = situation.Camera.CFrame
			local side = if random:NextNumber() < 0.5 then -1 else 1
			playAt("HauntWhisper", situation.Position + camera.RightVector * side * 1.5 - camera.LookVector * 1.5)
			return true
		end,
	},
	FalseDread = {
		Play = function(situation)
			local settings = ScareConfig.FalseDread
			situation.Trove:Add(function()
				situation.SetMood("Dread", 0)
			end)
			local startedAt = os.clock()
			while os.clock() - startedAt < settings.RiseTime do
				situation.SetMood("Dread", settings.Level * (os.clock() - startedAt) / settings.RiseTime)
				task.wait(0.1)
			end
			task.wait(pick(settings.HoldTime))
			local fallStart = os.clock()
			while os.clock() - fallStart < settings.FallTime do
				situation.SetMood("Dread", settings.Level * (1 - (os.clock() - fallStart) / settings.FallTime))
				task.wait(0.1)
			end
			return true
		end,
	},
	Glimpse = {
		CanPlay = function(situation)
			return not situation.IsHiding
		end,
		Play = function(situation)
			local settings = ScareConfig.Glimpse
			local ground = findSeenSpot(situation, settings)
			local figure = if ground then Framework.Modules.Apparition.new() else nil
			if not ground or not figure then
				return false
			end
			situation.Trove:Add(figure)
			Framework.Modules.Apparition.Place(figure, ground, situation.Position)
			local chest = ground + Vector3.yAxis * 4
			local startedAt = os.clock()
			local seenTime = 0
			local hasStung = false
			while os.clock() - startedAt < settings.MaxTime and seenTime < settings.SeenTime do
				local deltaTime = task.wait()
				if (situation.RootPart.Position - chest).Magnitude < settings.VanishDistance then
					break
				end
				if getAngle(situation.Camera, chest) < settings.SeenAngle then
					seenTime += deltaTime
					if not hasStung then
						hasStung = true
						Framework.Controllers.SoundEffectController:PlayIfReady("GlimpseSting")
					end
				end
			end
			return true
		end,
	},
	BehindYou = {
		CanPlay = function(situation)
			return not situation.IsHiding and situation.IsAlone
		end,
		Play = function(situation)
			local settings = ScareConfig.BehindYou
			local Apparition = Framework.Modules.Apparition
			local startLook = flatten(situation.Camera.CFrame.LookVector)
			for index = 1, 3 do
				local behind = situation.RootPart.Position - startLook * (10 - index * 2) - Vector3.yAxis * (3 - STEP_HEIGHT)
				playAt(getStepCue(behind), behind, ScareConfig.Steps.BehindVolume)
				task.wait(random:NextNumber(0.7, 0.95))
			end
			playAt("HauntWhisper", situation.RootPart.Position - startLook * 2 + Vector3.yAxis)

			local startedAt = os.clock()
			local turnLimit = math.cos(math.rad(settings.TurnAngle))
			while flatten(situation.Camera.CFrame.LookVector):Dot(startLook) > turnLimit do
				if os.clock() - startedAt > settings.WaitTime then
					return true
				end
				task.wait()
			end
			local look = flatten(situation.Camera.CFrame.LookVector)
			local position = situation.RootPart.Position
			local raycastParams = Framework.Modules.Surroundings.GetRaycastParams()
			local wall = Workspace:Raycast(position, look * (settings.Distance + WALL_GAP), raycastParams)
			local distance = if wall then wall.Distance - WALL_GAP else settings.Distance
			local ground = if distance > 4 then findGround(position + look * distance, raycastParams) else nil
			local figure = if ground then Apparition.new() else nil
			if not ground or not figure then
				return true
			end
			situation.Trove:Add(figure)
			local glow = Instance.new("PointLight")
			glow.Range = 9
			glow.Brightness = 0.6
			glow.Parent = figure:FindFirstChild("Head") or figure.PrimaryPart
			Apparition.Place(figure, ground, position)
			Framework.Controllers.SoundEffectController:PlayIfReady("BehindSting")
			task.wait(settings.ShowTime)
			return true
		end,
	},
}

return Scares
