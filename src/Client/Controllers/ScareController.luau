local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local ScareConfig = Framework.Common.ScareConfig
local Tags = Framework.Common.Tags

local ON_ATTRIBUTE = "AreScaresOn" -- on Workspace, set by the scares command; without it the config decides
local MONSTER_ATTRIBUTE = "IsMonster"
local UPDATE_INTERVAL = 0.5
local RETRY_TIME = 1
local THREAT_ATTRIBUTES = { "HeldMode", "IsPinned", "IsBleedingOut", "IsBeingKilled", "IsMuffled", "IsClimbing" }

-- Decides when a survivor gets scared for no reason, and by what. It waits longer or less long each time, keeps
-- quiet while the real monster is after them, and saves the big ones for when they have been on edge a while.
local ScareController = {}

local random = Random.new()
local tension = 0
local nextTime = math.huge
local lastBigTime = -math.huge
-- What a scare does to the air for a while, each from 0 to 1. AtmosphereController and SensesController show it.
local mood = { Dread = 0, Hush = 0, Fog = 0, Cold = 0 }
local flashTimes: { number } = {}
local recentNames: { string } = {}
local playCounts: { [string]: number } = {}
local current: Types.Trove? = nil

local function pick(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function pickCalm(): number
	local total = 0
	for _, stretch in ScareConfig.Calm do
		total += stretch.Weight
	end
	local roll = random:NextNumber(0, total)
	for _, stretch in ScareConfig.Calm do
		roll -= stretch.Weight
		if roll <= 0 then
			return pick(stretch.Seconds) * (1.2 - 0.5 * tension)
		end
	end
	return pick(ScareConfig.Calm[1].Seconds)
end

local function isAlone(character: Model, position: Vector3): boolean
	for _, other in CollectionService:GetTagged(Tags.Victim) do
		if other ~= character and other:IsA("Model") and other:IsDescendantOf(Workspace) then
			if (other:GetPivot().Position - position).Magnitude < ScareConfig.AloneDistance then
				return false
			end
		end
	end
	return true
end

local function getSituation(trove: Types.Trove): any
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if humanoid then humanoid.RootPart else nil
	local camera = Workspace.CurrentCamera
	if
		not character
		or not humanoid
		or not rootPart
		or not camera
		or humanoid.Health <= 0
		or player:GetAttribute(MONSTER_ATTRIBUTE)
	then
		return nil
	end
	local position = rootPart.Position
	return {
		Character = character,
		RootPart = rootPart,
		Camera = camera,
		Position = position,
		Speed = (rootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude,
		IsIndoors = Framework.Modules.Surroundings.IsIndoors(position),
		IsHiding = character:GetAttribute("IsHiding") == true,
		IsAlone = isAlone(character, position),
		HasFlashlight = character:GetAttribute("IsFlashlightOn") == true,
		Trove = trove,
		SetMood = function(name: string, level: number)
			(mood :: any)[name] = level
		end,
	}
end

-- GetMonsterDistance leaves out a silent monster, which must not be given away by the scares stopping.
local function isThreatened(situation: any): boolean
	for _, attributeName in THREAT_ATTRIBUTES do
		if situation.Character:GetAttribute(attributeName) then
			return true
		end
	end
	return Framework.Controllers.ShockController:GetLevel() > 0
		or Framework.Modules.Surroundings.GetMonsterDistance(situation.Position) < ScareConfig.ThreatDistance
end

local function pickScare(situation: any): string?
	local canBeBig = tension >= ScareConfig.BigTension and os.clock() - lastBigTime >= ScareConfig.BigGap
	local names: { string } = {}
	local weights: { number } = {}
	local total = 0
	for name, scare in ScareConfig.Scares do
		local action = Framework.Modules.Scares[name]
		if
			not action
			or scare.Weight <= 0
			or (scare.IsBig and not canBeBig)
			or (name == "Flashlight" and not situation.HasFlashlight)
			or table.find(recentNames, name)
			or (action.CanPlay and not action.CanPlay(situation))
		then
			continue
		end
		local weight = scare.Weight / (1 + (playCounts[name] or 0) * ScareConfig.Wear)
		total += weight
		table.insert(names, name)
		table.insert(weights, weight)
	end
	local roll = random:NextNumber(0, total)
	for index, name in names do
		roll -= weights[index]
		if roll <= 0 then
			return name
		end
	end
	return names[#names]
end

local function setAside(name: string)
	table.insert(recentNames, 1, name)
	recentNames[ScareConfig.Memory + 1] = nil
end

local function remember(name: string)
	setAside(name)
	playCounts[name] = (playCounts[name] or 0) + 1
	local scare = ScareConfig.Scares[name]
	if scare and scare.IsBig then
		lastBigTime = os.clock()
		tension = ScareConfig.TensionAfterBig
	end
end

-- Dread is a false alarm, Hush the forest going quiet, Fog a bank rolling in, Cold a room gone cold.
function ScareController:GetMood(): { [string]: number }
	return mood
end

-- How much lightning there is in the sky right now, from 0 to 1. Two soft swells, never a strobe.
function ScareController:GetFlash(): number
	local settings = ScareConfig.Lightning
	local level = 0
	for index, startedAt in flashTimes do
		local elapsed = os.clock() - startedAt
		if elapsed >= 0 and elapsed < settings.RiseTime + settings.FallTime then
			local rise = math.min(elapsed / settings.RiseTime, 1)
			local fall = 1 - math.max(elapsed - settings.RiseTime, 0) / settings.FallTime
			level = math.max(level, rise * fall * (if index == 1 then 0.6 else 1))
		end
	end
	return level
end

local function strikeLightning(thunderDelay: number)
	local now = os.clock()
	flashTimes = { now, now + ScareConfig.Lightning.SecondFlashDelay }
	task.delay(thunderDelay, function()
		Framework.Controllers.SoundEffectController:PlayIfReady("Thunder")
	end)
end

-- Cuts short whatever is playing.
function ScareController:Stop()
	local trove = current
	if trove then
		current = nil
		trove:Clean()
	end
	mood = { Dread = 0, Hush = 0, Fog = 0, Cold = 0 }
end

-- Plays one now, even if the situation does not suit it.
function ScareController:Play(name: string)
	local action = Framework.Modules.Scares[name]
	if not action then
		return
	end
	self:Stop()
	local trove = Framework.Trove.new()
	local situation = getSituation(trove)
	if not situation then
		return
	end
	current = trove
	trove:Add(task.spawn(function()
		if action.Play(situation) then
			remember(name)
		else
			-- There was no room for it here. Something else gets a turn soon.
			setAside(name)
			nextTime = math.min(nextTime, os.clock() + RETRY_TIME)
		end
		if current == trove then
			current = nil
			-- Cleaning also cancels this thread, so it goes last.
			trove:Clean()
		end
	end))
end

local function isOn(): boolean
	local isTurnedOn = Workspace:GetAttribute(ON_ATTRIBUTE)
	return if isTurnedOn == nil then ScareConfig.IsEnabled else isTurnedOn == true
end

local function update(deltaTime: number)
	if not isOn() then
		return
	end
	local situation = getSituation(Framework.Trove.new())
	if not situation then
		ScareController:Stop()
		return
	end
	local now = os.clock()
	if isThreatened(situation) then
		-- The real thing makes a false one pointless, except that a false alarm may have just come true.
		if current then
			ScareController:Stop()
		end
		nextTime = math.max(nextTime, now + pick(ScareConfig.CalmAfterThreat))
		return
	end

	local growth = deltaTime / ScareConfig.TensionTime
	if situation.IsAlone then
		growth *= ScareConfig.AloneTension
	end
	if not situation.HasFlashlight then
		growth *= ScareConfig.DarkTension
	end
	tension = math.min(tension + growth, 1)
	if current or now < nextTime then
		return
	end
	nextTime = now + pickCalm()
	if random:NextNumber() < ScareConfig.SkipChance then
		return
	end
	local name = pickScare(situation)
	if name then
		ScareController:Play(name)
	end
end

function ScareController:Start()
	local ScareService = Framework.Server.ScareService
	ScareService.LightsDied:Connect(function(position: Vector3, darkTime: number)
		Framework.Modules.LightFlicker.DieTowards(position, darkTime)
	end)
	ScareService.LightningStruck:Connect(strikeLightning)
	ScareService.Triggered:Connect(function(name: string)
		if name == "Catch" then
			Framework.Controllers.CatchScareController:Preview()
		elseif name == "Reveal" then
			Framework.Controllers.RevealController:Preview()
		else
			self:Play(name)
		end
	end)
	Framework.OnCharacterAdded(function(_, player: Player, trove: Types.Trove)
		if player ~= Players.LocalPlayer then
			return
		end
		tension = 0
		nextTime = os.clock() + pick(ScareConfig.StartDelay)
		trove:Add(function()
			self:Stop()
		end)
	end)
	task.spawn(function()
		while true do
			update(task.wait(UPDATE_INTERVAL))
		end
	end)
end

return ScareController
