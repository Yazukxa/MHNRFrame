local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local BleedOutConfig = Framework.Common.BleedOutConfig
local Tags = Framework.Common.Tags

local DOWNED_ATTRIBUTE = "IsBleedingOut"
local ENDS_AT_ATTRIBUTE = "BleedOutEndsAt"
local HELD_ATTRIBUTE = "HeldMode"
local PINNED_ATTRIBUTE = "IsPinned"
local KILL_ATTRIBUTE = "IsBeingKilled"
local UPDATE_INTERVAL = 0.25
local BLOOD_AMOUNT = 0.2

-- Damage goes through here. Running out of health puts a victim down to bleed out rather than
-- killing them, unless they are down already or the hit is far more than they could take.
local BleedOutService = {
	Damaged = Framework.Signal.new() :: Types.Signal<Model, number>, -- a hit they lived through, and its damage
	Downed = Framework.Signal.new() :: Types.Signal<Model>,
	Revived = Framework.Signal.new() :: Types.Signal<Model, Player>,
}

type Patient = {
	Humanoid: Humanoid,
	Trove: Types.Trove,
	NextBloodAt: number,
	-- Seconds left and in total, once they are down.
	TimeLeft: number?,
	Duration: number,
	-- Health lost a second, and for how long, from a wound that has not put them down.
	WoundRate: number,
	WoundTimeLeft: number,
}

local patients: { [Model]: Patient } = {}

local function forget(character: Model)
	local patient = patients[character]
	if not patient then
		return
	end
	patients[character] = nil
	patient.Trove:Clean()
	character:SetAttribute(DOWNED_ATTRIBUTE, nil)
	character:SetAttribute(ENDS_AT_ATTRIBUTE, nil)
end

local function getPatient(character: Model, humanoid: Humanoid): Patient
	local existingPatient = patients[character]
	if existingPatient then
		return existingPatient
	end
	local patient: Patient = {
		Humanoid = humanoid,
		Trove = Framework.Trove.new(),
		NextBloodAt = 0,
		TimeLeft = nil,
		Duration = BleedOutConfig.Duration,
		WoundRate = 0,
		WoundTimeLeft = 0,
	}
	patients[character] = patient
	patient.Trove:Connect(humanoid.Died, function()
		forget(character)
	end)
	patient.Trove:Connect(character.AncestryChanged, function()
		if not character:IsDescendantOf(Workspace) then
			forget(character)
		end
	end)
	return patient
end

local function showTimeLeft(character: Model, patient: Patient)
	character:SetAttribute(ENDS_AT_ATTRIBUTE, Workspace:GetServerTimeNow() + (patient.TimeLeft or 0))
end

local function onReviveTriggered(character: Model, player: Player)
	local helper = player.Character
	if
		helper
		and helper ~= character
		and helper:HasTag(Tags.Victim)
		and not BleedOutService:IsDowned(helper)
		and not helper:GetAttribute(HELD_ATTRIBUTE)
	then
		BleedOutService:Revive(character, player)
	end
end

local function addRevivePrompt(character: Model, trove: Types.Trove)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then
		return
	end
	local prompt = trove:Add(Instance.new("ProximityPrompt"))
	prompt.ActionText = "Stop the bleeding"
	prompt.HoldDuration = BleedOutConfig.ReviveHoldDuration
	prompt.MaxActivationDistance = BleedOutConfig.ReviveDistance
	prompt.RequiresLineOfSight = false
	trove:Connect(prompt.Triggered, function(player: Player)
		onReviveTriggered(character, player)
	end)
	prompt.Parent = torso
	prompt:AddTag(Tags.RevivePrompt)
end

local function updatePatient(character: Model, patient: Patient, deltaTime: number)
	local humanoid = patient.Humanoid
	local now = Workspace:GetServerTimeNow()
	if now >= patient.NextBloodAt then
		patient.NextBloodAt = now + BleedOutConfig.BloodInterval
		Framework.Services.GoreService:Bleed(character, BLOOD_AMOUNT)
	end

	local timeLeft = patient.TimeLeft
	if timeLeft then
		timeLeft -= deltaTime
		patient.TimeLeft = timeLeft
		-- Set rather than taken away, so healing over time cannot outrun it.
		humanoid.Health = humanoid.MaxHealth
			* BleedOutConfig.DownedHealth
			* math.clamp(timeLeft / patient.Duration, 0, 1)
		return
	end

	local damage = patient.WoundRate * math.min(deltaTime, patient.WoundTimeLeft)
	patient.WoundTimeLeft -= deltaTime
	if damage >= humanoid.Health then
		BleedOutService:Down(character)
		return
	end
	humanoid.Health -= damage
	if patient.WoundTimeLeft <= 0 then
		forget(character)
	end
end

function BleedOutService:IsDowned(character: Model): boolean
	return character:GetAttribute(DOWNED_ATTRIBUTE) == true
end

function BleedOutService:Down(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or self:IsDowned(character) then
		return false
	end
	local patient = getPatient(character, humanoid)
	patient.TimeLeft = patient.Duration
	humanoid.Health = humanoid.MaxHealth * BleedOutConfig.DownedHealth
	character:SetAttribute(DOWNED_ATTRIBUTE, true)
	showTimeLeft(character, patient)

	Framework.Modules.Ragdoll.Enable(character)
	addRevivePrompt(character, patient.Trove)
	self.Downed:Fire(character)
	return true
end

-- Puts them down if they are not already, and leaves them less time.
function BleedOutService:LoseLimb(character: Model)
	self:Down(character)
	local patient = patients[character]
	if patient and patient.TimeLeft then
		patient.TimeLeft *= BleedOutConfig.LostLimbMultiplier
		showTimeLeft(character, patient)
	end
end

function BleedOutService:Wound(character: Model, healthPerSecond: number, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or self:IsDowned(character) then
		return
	end
	local patient = getPatient(character, humanoid)
	patient.WoundRate = math.max(patient.WoundRate, healthPerSecond)
	patient.WoundTimeLeft = duration
end

-- Returns whether this killed them.
function BleedOutService:Damage(character: Model, amount: number): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:FindFirstChildOfClass("ForceField") then
		return false
	end
	if self:IsDowned(character) or amount - humanoid.Health >= BleedOutConfig.OverkillDamage then
		humanoid.Health = 0
		return true
	end
	if amount >= humanoid.Health then
		self:Down(character)
	else
		humanoid.Health -= amount
	end
	self.Damaged:Fire(character, amount)
	return false
end

function BleedOutService:Revive(character: Model, helper: Player): boolean
	local patient = patients[character]
	if
		not patient
		or not self:IsDowned(character)
		or patient.Humanoid.Health <= 0
		or character:GetAttribute(HELD_ATTRIBUTE)
		or character:GetAttribute(KILL_ATTRIBUTE)
		or character:GetAttribute(PINNED_ATTRIBUTE)
	then
		return false
	end
	local humanoid = patient.Humanoid
	forget(character)
	humanoid.Health = humanoid.MaxHealth * BleedOutConfig.RevivedHealth
	Framework.Modules.Ragdoll.Disable(character)
	Framework.Modules.Ragdoll.SetOwner(character, Players:GetPlayerFromCharacter(character))
	self.Revived:Fire(character, helper)
	return true
end

function BleedOutService:Start()
	local elapsedTime = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsedTime += deltaTime
		if elapsedTime < UPDATE_INTERVAL then
			return
		end
		for character, patient in table.clone(patients) do
			updatePatient(character, patient, elapsedTime)
		end
		elapsedTime = 0
	end)
end

return BleedOutService
