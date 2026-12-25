local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Blood = Framework.Modules.Blood
local GoreConfig = Framework.Common.GoreConfig
local Tags = Framework.Common.Tags

local GoreService = Framework.Server.GoreService

local MIST_LIFETIME = 0.7
local PULSE_INTERVAL = 0.42
local POOL_MIN_AMOUNT = 0.4
local SPRAY_SPREAD = 0.45
local JET_SPREAD = 0.2
local SMEAR_DISTANCE = 1.2

local GoreController = {
	Dependencies = { "ImpactController" },
}

local lastSmears: { [Model]: Vector3 } = {}

local function emitMist(part: BasePart, amount: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BloodMist"
	emitter.Enabled = false
	emitter.Texture = GoreConfig.MistTexture
	emitter.Color = ColorSequence.new(GoreConfig.BloodColor)
	emitter.LightInfluence = 1
	emitter.Lifetime = NumberRange.new(MIST_LIFETIME / 2, MIST_LIFETIME)
	emitter.Speed = NumberRange.new(2, 9)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -8, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new(0.4 + amount * 0.6, 1.2 + amount * 1.6)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = part
	emitter:Emit(math.ceil(GoreConfig.MistParticles * amount))
	Debris:AddItem(emitter, MIST_LIFETIME)
end

-- The whole body, so that none of the blood lands inside it.
local function getSource(part: BasePart): Instance
	return if part.Parent and part.Parent:IsA("Model") then part.Parent else part
end

-- direction is where the blood is knocked towards. Without one it goes every way.
function GoreController:Bleed(part: BasePart, amount: number, duration: number, direction: Vector3?)
	local bloodAmount = GoreConfig.Levels[GoreConfig.Level].BloodAmount * amount
	if bloodAmount <= 0 then
		return
	end

	Framework.Controllers.ImpactController:Hit(part.Position, bloodAmount)
	emitMist(part, bloodAmount)
	Blood.Spray(
		part.Position,
		if direction then direction + Vector3.yAxis * 0.2 else Vector3.yAxis,
		math.ceil(GoreConfig.BurstDroplets * bloodAmount),
		GoreConfig.SpraySpeed,
		if direction then SPRAY_SPREAD else 1,
		getSource(part)
	)
	if bloodAmount >= POOL_MIN_AMOUNT then
		Blood.Pool(part.Position, GoreConfig.PoolDiameter * bloodAmount, getSource(part))
	end

	-- An open wound goes on pumping, weaker each time, from the same side of the part as it turns.
	local localDirection = part.CFrame:VectorToObjectSpace(direction or Vector3.yAxis)
	local pulseCount = math.floor(duration / PULSE_INTERVAL)
	for pulse = 1, pulseCount do
		task.wait(PULSE_INTERVAL)
		if not part:IsDescendantOf(Workspace) then
			return
		end
		local pressure = 1 - pulse / (pulseCount + 1)
		Blood.Spray(
			part.Position,
			part.CFrame:VectorToWorldSpace(localDirection),
			math.ceil(GoreConfig.PulseDroplets * bloodAmount * pressure),
			GoreConfig.SpraySpeed * (0.3 + 0.5 * pressure),
			JET_SPREAD,
			getSource(part)
		)
	end
	if pulseCount > 0 then
		Blood.Pool(part.Position, GoreConfig.PoolDiameter * 0.7 * bloodAmount, getSource(part))
	end
end

local function getSmearPart(character: Model): BasePart?
	if character:GetAttribute("HeldMode") ~= "Drag" then
		return nil
	end
	if not character:GetAttribute("IsBleedingOut") and not character:HasTag(Tags.Corpse) then
		return nil
	end
	return (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: any
end

local function updateSmears()
	local dragged: { [Model]: boolean } = {}
	for _, tagName in { Tags.Victim, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			local part = getSmearPart(character)
			local ground = if part then Blood.FindGround(part.Position, character) else nil
			if not ground then
				continue
			end
			dragged[character] = true
			local lastSmear = lastSmears[character]
			local distance = if lastSmear then (ground.Position - lastSmear).Magnitude else math.huge
			if distance < SMEAR_DISTANCE then
				continue
			end
			Blood.Smear(ground.Position + Vector3.yAxis, character)
			lastSmears[character] = ground.Position
		end
	end
	for character in lastSmears do
		if not dragged[character] then
			lastSmears[character] = nil
		end
	end
end

function GoreController:Start()
	-- The part is nil when it is somewhere this player has not streamed in.
	GoreService.Bled:Connect(function(part: BasePart?, amount: number, duration: number, direction: Vector3?)
		if part then
			self:Bleed(part, amount, duration, direction)
		end
	end)
	if GoreConfig.Levels[GoreConfig.Level].HasStains then
		Blood.Load()
		RunService.Heartbeat:Connect(updateSmears)
	end
end

return GoreController
