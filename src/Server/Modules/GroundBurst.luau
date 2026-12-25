local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GroundBurst = {}

local SLAB_COUNT = 14
local DURATION = 4
local SINK_DURATION = 1.2
local RAY_HEIGHT = 4
local DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local function addDust(position: Vector3, color: Color3, radius: number)
	local anchor = Instance.new("Part")
	anchor.Name = "GroundDust"
	anchor.Size = Vector3.new(radius, 0.2, radius)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = DUST_TEXTURE
	emitter.Color = ColorSequence.new(color)
	emitter.LightInfluence = 1
	emitter.Lifetime = NumberRange.new(0.8, 1.8)
	emitter.Rate = 220
	emitter.Speed = NumberRange.new(6, 22)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(80, 80)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new(2, 7)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = anchor
	anchor.Parent = Workspace
	task.delay(0.25, function()
		emitter.Enabled = false
	end)
	Debris:AddItem(anchor, DURATION)
end

-- Slabs of whatever the ground is made of, thrown up in a ring. They sink back in after a few seconds.
function GroundBurst.Play(ground: RaycastResult, radius: number, raycastParams: RaycastParams)
	local surface = ground.Instance
	local color = if surface:IsA("Terrain")
		then Workspace.Terrain:GetMaterialColor(ground.Material)
		else (surface :: BasePart).Color
	addDust(ground.Position, color, radius)

	for index = 1, SLAB_COUNT do
		local angle = index / SLAB_COUNT * math.pi * 2 + math.random() * 0.3
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local distance = radius * (0.35 + math.random() * 0.25)
		local spot = Workspace:Raycast(
			ground.Position + direction * distance + Vector3.yAxis * RAY_HEIGHT,
			Vector3.new(0, -RAY_HEIGHT * 2, 0),
			raycastParams
		)
		if not spot then
			continue
		end
		local size = Vector3.new(1.5 + math.random() * 2, 0.8 + math.random(), 1.5 + math.random() * 2)
		local slab = Instance.new("Part")
		slab.Name = "GroundSlab"
		slab.Size = size
		slab.Color = color
		slab.Material = if spot.Material == Enum.Material.Water then Enum.Material.Rock else spot.Material
		slab.Anchored = true
		slab.CanCollide = false
		slab.CanQuery = false
		slab.CanTouch = false
		slab.CFrame = CFrame.lookAt(spot.Position, spot.Position + direction)
			* CFrame.Angles(math.rad(20 + math.random() * 30), 0, math.rad(math.random(-15, 15)))
		slab.Parent = Workspace
		TweenService:Create(
			slab,
			TweenInfo.new(
				SINK_DURATION,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In,
				0,
				false,
				DURATION - SINK_DURATION
			),
			{
				CFrame = slab.CFrame - Vector3.yAxis * size.Magnitude,
			}
		):Play()
		Debris:AddItem(slab, DURATION)
	end
end

return GroundBurst
