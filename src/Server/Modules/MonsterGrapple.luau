local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local MonsterConfig = Framework.Common.MonsterConfig

local FLESH_COLOR = Color3.fromRGB(110, 18, 18)
local SEGMENTS = 14
local WHIP_CURVE = 7
local PULL_LIFT = 0.12

-- A tendril of flesh from the monster's hand. It reels people in, or hauls the monster to a wall.
local MonsterGrapple = {}

local function addAttachment(parent: BasePart, offset: CFrame, trove: Types.Trove): Attachment
	local attachment = trove:Add(Instance.new("Attachment"))
	attachment.CFrame = offset
	attachment.Parent = parent
	return attachment
end

local function addTendril(from: Attachment, to: Attachment, trove: Types.Trove)
	local beam = trove:Add(Instance.new("Beam"))
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(FLESH_COLOR)
	beam.Transparency = NumberSequence.new(0)
	beam.LightInfluence = 1
	beam.FaceCamera = true
	beam.Segments = SEGMENTS
	beam.Width0 = 0.7
	beam.Width1 = 0.3
	beam.CurveSize0 = (math.random() - 0.5) * WHIP_CURVE
	beam.CurveSize1 = (math.random() - 0.5) * WHIP_CURVE
	beam.Parent = from
end

local function setVelocity(attachment: Attachment, velocity: Vector3, trove: Types.Trove): LinearVelocity
	local constraint = trove:Add(Instance.new("LinearVelocity"))
	constraint.Attachment0 = attachment
	constraint.MaxForce = math.huge
	constraint.VectorVelocity = velocity
	constraint.Parent = attachment.Parent
	return constraint
end

-- Runs until onArrived, which gets whether it worked. Whatever ends the trove early stops the pull.
function MonsterGrapple.PullTarget(
	hand: BasePart,
	handOffset: CFrame,
	torso: BasePart,
	trove: Types.Trove,
	onArrived: (hasArrived: boolean) -> ()
)
	local handAttachment = addAttachment(hand, handOffset, trove)
	local torsoAttachment = addAttachment(torso, CFrame.identity, trove)
	addTendril(handAttachment, torsoAttachment, trove)
	local pull = setVelocity(torsoAttachment, Vector3.zero, trove)

	local endsAt = os.clock() + MonsterConfig.GrappleMaxPullTime
	trove:Connect(RunService.Heartbeat, function()
		local offset = handAttachment.WorldPosition - torso.Position
		if offset.Magnitude < MonsterConfig.GrappleArriveDistance then
			onArrived(true)
		elseif os.clock() > endsAt or not torso:IsDescendantOf(Workspace) then
			onArrived(false)
		else
			pull.VectorVelocity = (offset.Unit + Vector3.yAxis * PULL_LIFT) * MonsterConfig.GrapplePullSpeed
		end
	end)
end

-- The monster's own player simulates it, and the constraint works there too.
function MonsterGrapple.PullTo(
	hand: BasePart,
	handOffset: CFrame,
	rootPart: BasePart,
	position: Vector3,
	trove: Types.Trove,
	onArrived: () -> ()
)
	local anchor = trove:Add(Instance.new("Part"))
	anchor.Name = "GrapplePoint"
	anchor.Size = Vector3.one / 10
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = Workspace
	addTendril(addAttachment(hand, handOffset, trove), addAttachment(anchor, CFrame.identity, trove), trove)

	local offset = position - rootPart.Position
	local rootAttachment = addAttachment(rootPart, CFrame.identity, trove)
	local pull = setVelocity(rootAttachment, offset.Unit * MonsterConfig.GrappleHaulSpeed, trove)
	local endsAt = os.clock() + offset.Magnitude / MonsterConfig.GrappleHaulSpeed + 0.3
	trove:Connect(RunService.Heartbeat, function()
		local remaining = position - rootPart.Position
		if remaining.Magnitude < MonsterConfig.GrappleStopDistance or os.clock() > endsAt then
			onArrived()
		else
			pull.VectorVelocity = remaining.Unit * MonsterConfig.GrappleHaulSpeed
		end
	end)
end

return MonsterGrapple
