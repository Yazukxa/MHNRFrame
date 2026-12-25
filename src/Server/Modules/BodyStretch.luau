local RunService = game:GetService("RunService")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local GoreConfig = Framework.Common.GoreConfig
local StretchConfig = Framework.Common.StretchConfig

-- Pulls an R6 body out like melted cheese: the legs come away from the torso on a sheet of flesh.
-- Whoever is let go before it snaps stays that way.
local BodyStretch = {}

local STRETCHING_ATTRIBUTE = "IsStretching"
local STRETCHED_ATTRIBUTE = "IsStretched"
local LENGTH_ATTRIBUTE = "StretchLength"
local OFFSET_ATTRIBUTE = "StretchOffset"
local LEG_NAMES = { "Left Leg", "Right Leg" }
local LAYERS = {
	{ Width = 1, ZOffset = 0, IsSkin = true },
	{ Width = 0.55, ZOffset = 0.05, IsSkin = false },
}

type Leg = {
	Part: BasePart,
	Hip: Motor6D,
}

local function findHip(character: Model, torso: BasePart, leg: BasePart): Motor6D?
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 == torso and joint.Part1 == leg then
			return joint
		end
	end
	return nil
end

local function createAttachment(part: BasePart, position: Vector3, trove: Types.Trove): Attachment
	local attachment = trove:Add(Instance.new("Attachment"))
	attachment.Position = position
	attachment.Parent = part
	return attachment
end

local function createSheet(torso: BasePart, leg: BasePart)
	local sheet = Framework.Trove.new()
	local side = if leg.Name == "Left Leg" then -1 else 1
	local top = createAttachment(torso, Vector3.new(side * torso.Size.X / 4, -torso.Size.Y / 2, 0), sheet)
	local bottom = createAttachment(leg, Vector3.new(0, leg.Size.Y / 2, 0), sheet)

	local widths: { [Beam]: number } = {}
	for _, layer in LAYERS do
		local beam = sheet:Add(Instance.new("Beam"))
		beam.Name = "FleshSheet"
		beam.Attachment0 = top
		beam.Attachment1 = bottom
		beam.Color = ColorSequence.new(if layer.IsSkin then torso.Color else GoreConfig.BloodColor)
		beam.Transparency = NumberSequence.new(0)
		beam.LightInfluence = 1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.ZOffset = layer.ZOffset
		beam.Parent = leg
		widths[beam] = leg.Size.X * layer.Width
	end

	sheet:Connect(RunService.Heartbeat, function()
		-- A leg that is torn off, or a body that is gone, takes its sheet with it.
		if leg.Parent == nil or leg.Parent ~= torso.Parent then
			sheet:Clean()
			return
		end
		local length = (top.WorldPosition - bottom.WorldPosition).Magnitude
		local thinning = math.max(StretchConfig.MinWidth, 1 / (1 + length / leg.Size.Y))
		for beam, width in widths do
			beam.Width0 = width * (1 + thinning) / 2
			beam.Width1 = width * thinning
		end
	end)
end

local function setLegCollisions(leg: BasePart, trove: Types.Trove)
	local couldCollide = leg.CanCollide
	leg.CanCollide = false
	trove:Add(function()
		leg.CanCollide = couldCollide
	end)
end

-- Lowers the hip for good, so ragdolls and animations both follow the longer waist.
local function lengthenHip(leg: Leg, wantedOffset: number): number
	local previousOffset = (leg.Hip:GetAttribute(OFFSET_ATTRIBUTE) or 0) :: number
	local offset = math.clamp(wantedOffset, previousOffset, StretchConfig.MaxKeptLength)
	local change = CFrame.new(0, previousOffset - offset, 0)
	leg.Hip:SetAttribute(OFFSET_ATTRIBUTE, offset)
	leg.Hip.C0 = change * leg.Hip.C0
	local socket = leg.Part:FindFirstChild("RagdollSocket")
	if socket and socket:IsA("BallSocketConstraint") and socket.Attachment0 then
		socket.Attachment0.CFrame = change * socket.Attachment0.CFrame
	end
	return offset
end

local function keepStretched(character: Model, humanoid: Humanoid, torso: BasePart, legs: { Leg })
	local previousLength = (character:GetAttribute(LENGTH_ATTRIBUTE) or 0) :: number
	local shortestLength = math.huge
	for _, leg in legs do
		local top = (torso.CFrame * CFrame.new(0, -torso.Size.Y / 2, 0)).Position
		local bottom = (leg.Part.CFrame * CFrame.new(0, leg.Part.Size.Y / 2, 0)).Position
		local length = (top - bottom).Magnitude * StretchConfig.KeptShare
		-- One leg ends up longer than the other.
		shortestLength = math.min(shortestLength, lengthenHip(leg, length * (0.75 + math.random() * 0.5)))
	end
	humanoid.HipHeight += shortestLength - previousLength
	character:SetAttribute(LENGTH_ATTRIBUTE, shortestLength)
	if not character:GetAttribute(STRETCHED_ATTRIBUTE) then
		humanoid.WalkSpeed *= StretchConfig.WalkSpeedMultiplier
		character:SetAttribute(STRETCHED_ATTRIBUTE, true)
	end
end

local function getLegs(character: Model): { Leg }?
	local torso = character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local legs: { Leg } = {}
	for _, legName in LEG_NAMES do
		local part = character:FindFirstChild(legName)
		local hip = if part and part:IsA("BasePart") then findHip(character, torso, part) else nil
		if not hip then
			return nil
		end
		table.insert(legs, { Part = part :: BasePart, Hip = hip })
	end
	return legs
end

function BodyStretch.CanStretch(character: Model): boolean
	return getLegs(character) ~= nil
end

-- Hangs the legs from the hand and leaves the torso where it is. They have to be ragdolled. Clean the trove
-- to let go: the living stay stretched, by as much as they were pulled.
function BodyStretch.Start(character: Model, hand: BasePart, handOffset: CFrame): Types.Trove?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local legs = getLegs(character)
	if not humanoid or not legs then
		return nil
	end
	local torso = character:FindFirstChild("Torso") :: BasePart
	local trove = Framework.Trove.new()
	character:SetAttribute(STRETCHING_ATTRIBUTE, true)

	-- Added first, so it is cleaned last, with everything else already let go.
	trove:Add(function()
		character:SetAttribute(STRETCHING_ATTRIBUTE, nil)
		if humanoid.Health > 0 and character.Parent then
			keepStretched(character, humanoid, torso, legs)
		end
	end)
	for _, leg in legs do
		if not leg.Part:FindFirstChild("FleshSheet") then
			createSheet(torso, leg.Part)
		end
		setLegCollisions(leg.Part, trove)
		local ragdollSocket = leg.Part:FindFirstChild("RagdollSocket")
		if ragdollSocket and ragdollSocket:IsA("BallSocketConstraint") then
			ragdollSocket.Enabled = false
			trove:Add(function()
				ragdollSocket.Enabled = true
			end)
		end
		local handAttachment = createAttachment(hand, handOffset.Position, trove)
		local legAttachment = createAttachment(leg.Part, Vector3.new(0, leg.Part.Size.Y / 2, 0), trove)
		local socket = trove:Add(Instance.new("BallSocketConstraint"))
		socket.Attachment0 = handAttachment
		socket.Attachment1 = legAttachment
		socket.Parent = leg.Part
	end
	return trove
end

return BodyStretch
