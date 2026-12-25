local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local RagdollConfig = Framework.Common.RagdollConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local REPLACED_SOUNDS = { "Died" }
local LIMB_NAMES = {
	["Left Arm"] = true,
	["Right Arm"] = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
}
local MIN_HURT_DAMAGE = 8 -- less is blood loss, which does not make anyone cry out
local SAMPLE_INTERVAL = 0.1
local BODY_FALL_COOLDOWN = 0.5
local MIN_DRAG_SPEED = 3
-- The server ruins a head just after the death it goes with.
local LAST_BREATH_DELAY = 0.15

-- Everyone the monster can hurt: their screams, and their bodies hitting the floor.
local VictimSoundController = {}

type Victim = {
	Character: Model,
	Humanoid: Humanoid,
	Cry: Sound?,
	StretchSounds: { Sound },
	IsPanting: boolean,
	PreviousSpeed: number,
	LastFallAt: number,
}

local victims: { [Instance]: Victim } = {}

local function getTorso(character: Model): BasePart?
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	return if torso and torso:IsA("BasePart") then torso else nil
end

local function stopCry(victim: Victim)
	if victim.Cry then
		victim.Cry:Destroy()
		victim.Cry = nil
	end
end

-- One voice each. An urgent cry cuts off the last one, and any other waits for it to finish.
local function cry(victim: Victim, cueName: string, isUrgent: boolean?)
	local character = victim.Character
	local head = character:FindFirstChild("Head")
	if not head or character:GetAttribute("IsHeadCrushed") then
		return
	end
	if not isUrgent and victim.Cry and victim.Cry.IsPlaying then
		return
	end
	stopCry(victim)
	local sound = Framework.Controllers.SoundEffectController:Play(cueName, head)
	victim.Cry = sound
	if sound and character:GetAttribute("IsMuffled") then
		local equalizer = Instance.new("EqualizerSoundEffect")
		equalizer.HighGain = SoundConfig.MuffledHighGain
		equalizer.MidGain = SoundConfig.MuffledMidGain
		equalizer.LowGain = 0
		equalizer.Parent = sound
	end
end

local function isAlive(victim: Victim): boolean
	return victims[victim.Character] == victim and victim.Humanoid.Health > 0
end

local function onHealthChanged(victim: Victim, previousHealth: number, health: number)
	if previousHealth <= 0 then
		return
	end
	if health <= 0 then
		stopCry(victim)
		task.delay(LAST_BREATH_DELAY, cry, victim, "VictimDie")
	elseif previousHealth - health >= MIN_HURT_DAMAGE then
		cry(victim, "VictimHurt")
	end
end

local function onHeldChanged(victim: Victim)
	local SoundEffectController = Framework.Controllers.SoundEffectController
	local character = victim.Character
	local mode = character:GetAttribute("HeldMode")
	if mode and isAlive(victim) then
		cry(victim, "VictimScream", true)
	end
	if mode ~= "Drag" then
		return
	end
	SoundEffectController:Repeat(SoundConfig.Intervals.BodyDrag, function()
		local torso = getTorso(character)
		if character:GetAttribute("HeldMode") ~= "Drag" or not torso or not victims[character] then
			return false
		end
		if torso.AssemblyLinearVelocity.Magnitude > MIN_DRAG_SPEED then
			SoundEffectController:Play("BodyDrag", torso)
		end
		return true
	end)
end

local function onDownedChanged(victim: Victim)
	local character = victim.Character
	if not isAlive(victim) then
		return
	end
	if not character:GetAttribute("IsBleedingOut") then
		cry(victim, "VictimRelief", true)
		return
	end
	cry(victim, "VictimAgony", true)
	Framework.Controllers.SoundEffectController:Repeat(SoundConfig.Intervals.VictimChoke, function()
		if not isAlive(victim) or not character:GetAttribute("IsBleedingOut") then
			return false
		end
		cry(victim, if math.random() < 0.5 then "VictimChoke" else "VictimGasp")
		return true
	end)
end

-- Nailed to a wall or floor, and too weak to scream.
local function onPinnedChanged(victim: Victim)
	local character = victim.Character
	if not character:GetAttribute("IsPinned") or not isAlive(victim) then
		return
	end
	cry(victim, "VictimAgony", true)
	Framework.Controllers.SoundEffectController:Repeat(SoundConfig.Intervals.PinnedGroan, function()
		if not character:GetAttribute("IsPinned") or not isAlive(victim) then
			return false
		end
		cry(victim, if math.random() < 0.7 then "VictimGroan" else "VictimGasp")
		return true
	end)
end

-- Out of breath, but only once they have been running for a moment.
local function onRunningChanged(victim: Victim)
	local character = victim.Character
	if not character:GetAttribute("IsRunning") or victim.IsPanting then
		return
	end
	victim.IsPanting = true
	task.wait(SoundConfig.Intervals.RunBreath.Min)
	Framework.Controllers.SoundEffectController:Repeat(SoundConfig.Intervals.RunBreath, function()
		if not character:GetAttribute("IsRunning") or not isAlive(victim) then
			victim.IsPanting = false
			return false
		end
		-- ExhaustedBreath takes over from here.
		if not character:GetAttribute("IsExhausted") then
			cry(victim, "RunBreath")
		end
		return true
	end)
end

-- Lasts as long as they are being pulled apart, because the monster can let go early.
local function onStretchingChanged(victim: Victim)
	for _, sound in victim.StretchSounds do
		sound:Destroy()
	end
	table.clear(victim.StretchSounds)
	if not victim.Character:GetAttribute("IsStretching") then
		return
	end
	for _, cueName in { "FleshStretch", "BoneStrain" } do
		local sound = Framework.Controllers.SoundEffectController:Play(cueName, getTorso(victim.Character))
		if sound then
			table.insert(victim.StretchSounds, sound)
		end
	end
end

local function onMuffledChanged(victim: Victim)
	local SoundEffectController = Framework.Controllers.SoundEffectController
	local character = victim.Character
	if not isAlive(victim) then
		return
	end
	if not character:GetAttribute("IsMuffled") then
		cry(victim, "VictimRelief", true)
		return
	end
	local function isMuffled(): boolean
		return isAlive(victim) and character:GetAttribute("IsMuffled") == true
	end
	SoundEffectController:Play("MuffleGrab", getTorso(character))
	SoundEffectController:Repeat(SoundConfig.Intervals.ClothStruggle, function()
		if not isMuffled() then
			return false
		end
		SoundEffectController:Play("ClothStruggle", getTorso(character))
		return true
	end)
	SoundEffectController:Repeat(SoundConfig.Intervals.MuffledCry, function()
		if not isMuffled() then
			return false
		end
		cry(victim, if math.random() < 0.5 then "VictimScream" else "VictimHurt")
		return true
	end)
end

-- Compared over a moment rather than a frame, because bodies other machines simulate arrive in steps.
local function checkForFall(victim: Victim)
	local character = victim.Character
	local torso = getTorso(character)
	local speed = if torso then torso.AssemblyLinearVelocity.Magnitude else 0
	local speedLoss = victim.PreviousSpeed - speed
	victim.PreviousSpeed = speed
	if
		torso
		and speedLoss >= SoundConfig.BodyFallMinSpeedLoss
		-- A hard landing is what knocks them over, so it comes before they go limp.
		and (character:GetAttribute("IsRagdolled") or speedLoss >= RagdollConfig.FallSpeed / 2)
		and not character:GetAttribute("HeldMode")
		and os.clock() - victim.LastFallAt > BODY_FALL_COOLDOWN
	then
		victim.LastFallAt = os.clock()
		Framework.Controllers.SoundEffectController:Play("BodyFall", torso)
	end
end

local function watch(character: Instance)
	if victims[character] or not character:IsA("Model") then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or victims[character] or not character:IsDescendantOf(Workspace) then
		return
	end
	local victim: Victim = {
		Character = character,
		Humanoid = humanoid,
		Cry = nil,
		StretchSounds = {},
		IsPanting = false,
		PreviousSpeed = 0,
		LastFallAt = 0,
	}
	victims[character] = victim

	local previousHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health: number)
		local lastHealth = previousHealth
		previousHealth = health
		onHealthChanged(victim, lastHealth, health)
	end)
	character:GetAttributeChangedSignal("HeldMode"):Connect(function()
		onHeldChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsBleedingOut"):Connect(function()
		onDownedChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsMuffled"):Connect(function()
		onMuffledChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsPinned"):Connect(function()
		onPinnedChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsRunning"):Connect(function()
		onRunningChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsStretching"):Connect(function()
		onStretchingChanged(victim)
	end)
	character:GetAttributeChangedSignal("IsBeingKilled"):Connect(function()
		if not character:GetAttribute("IsBeingKilled") or not isAlive(victim) then
			return
		end
		cry(victim, "VictimAgony", true)
		-- They go on screaming until the hit that ends it.
		Framework.Controllers.SoundEffectController:Repeat(SoundConfig.Intervals.KillScream, function()
			if not character:GetAttribute("IsBeingKilled") or not isAlive(victim) then
				return false
			end
			cry(victim, if math.random() < 0.5 then "VictimAgony" else "VictimScream")
			return true
		end)
	end)
	character.ChildRemoved:Connect(function(child: Instance)
		if LIMB_NAMES[child.Name] and isAlive(victim) and character:IsDescendantOf(Workspace) then
			cry(victim, "VictimAgony", true)
		end
	end)
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(Workspace) then
			victims[character] = nil
		end
	end)
	Framework.Modules.DefaultSounds.Silence(character, REPLACED_SOUNDS)
end

function VictimSoundController:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Victim):Connect(watch)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		task.spawn(watch, character)
	end
	local elapsedTime = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsedTime += deltaTime
		if elapsedTime < SAMPLE_INTERVAL then
			return
		end
		elapsedTime = 0
		for _, victim in victims do
			checkForFall(victim)
		end
	end)
end

return VictimSoundController
