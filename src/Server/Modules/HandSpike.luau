local TweenService = game:GetService("TweenService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterConfig = Framework.Common.MonsterConfig

local HandSpike = {}

local HAND_NAMES = { "LeftHand", "Left Arm" }
local DEFAULT_COLOR = Color3.fromRGB(65, 20, 20)
local BLADE_THICKNESS = 0.45

-- Two wedges back to back, tapering to a point. Stands in until there is a model for it.
local function createDefaultSpike(): BasePart
	local length = MonsterConfig.SpikeLength
	local spike = Instance.new("Part")
	spike.Size = Vector3.new(BLADE_THICKNESS, length, BLADE_THICKNESS)
	spike.Transparency = 1
	for side = -1, 1, 2 do
		local wedge = Instance.new("WedgePart")
		wedge.Size = Vector3.new(BLADE_THICKNESS, length, BLADE_THICKNESS / 2)
		wedge.CFrame = spike.CFrame
			* CFrame.new(0, 0, side * BLADE_THICKNESS / 4)
			* CFrame.Angles(0, if side > 0 then math.pi else 0, math.pi)
		wedge.Color = DEFAULT_COLOR
		wedge.Material = Enum.Material.Slate
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = spike
		weld.Part1 = wedge
		weld.Parent = wedge
		wedge.Parent = spike
	end
	return spike
end

local function getSpike(): BasePart
	local template = Framework.ServerAssets:FindFirstChild(MonsterConfig.SpikeModelName)
	if template and template:IsA("BasePart") then
		return template:Clone()
	end
	return createDefaultSpike()
end

local function setPhysics(part: BasePart, collisionGroup: string)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CollisionGroup = collisionGroup
end

-- Points down its own -Y, and touches nothing.
function HandSpike.Create(collisionGroup: string?): BasePart
	local spike = getSpike()
	spike.Name = "HandSpike"
	setPhysics(spike, collisionGroup or "Default")
	for _, descendant in spike:GetDescendants() do
		if descendant:IsA("BasePart") then
			setPhysics(descendant, collisionGroup or "Default")
		end
	end
	return spike
end

-- Grows out of the left hand, so the right one is still free to hold someone.
function HandSpike.Grow(character: Model): BasePart?
	local hand: BasePart? = nil
	for _, handName in HAND_NAMES do
		hand = hand or character:FindFirstChild(handName) :: BasePart?
	end
	if not hand then
		return nil
	end

	local spike = HandSpike.Create(hand.CollisionGroup)
	local handBottom = -hand.Size.Y / 2
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = spike
	weld.C0 = CFrame.new(0, handBottom + spike.Size.Y / 2, 0)
	weld.Parent = spike
	spike.Parent = hand
	TweenService:Create(weld, TweenInfo.new(MonsterConfig.SpikeGrowDuration, Enum.EasingStyle.Back), {
		C0 = CFrame.new(0, handBottom - spike.Size.Y / 2, 0),
	}):Play()
	return spike
end

return HandSpike
