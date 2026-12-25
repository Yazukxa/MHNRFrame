local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GoreConfig = Framework.Common.GoreConfig
local Tags = Framework.Common.Tags

local GoreService = Framework.Server.GoreService

local PARTICLE_LIFETIME = 1.2
local STAIN_DISTANCE = 14
local STAIN_THICKNESS = 0.05
local STAIN_INTERVAL = 0.4
local BLEED_RATE = 25

local GoreController = {}

local stains: { BasePart } = {}
local stainsFolder: Folder = nil :: any

local function createEmitter(part: BasePart): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Blood"
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(GoreConfig.BloodColor)
	emitter.LightInfluence = 1
	emitter.Lifetime = NumberRange.new(PARTICLE_LIFETIME / 2, PARTICLE_LIFETIME)
	emitter.Speed = NumberRange.new(6, 18)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -Workspace.Gravity / 4, 0)
	emitter.Size = NumberSequence.new(0.5, 0.1)
	emitter.Parent = part
	return emitter
end

local function getRaycastParams(): RaycastParams
	local ignoredInstances: { Instance } = { stainsFolder }
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = ignoredInstances
	return raycastParams
end

local function addStain(position: Vector3, diameter: number)
	local offset = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
	local result = Workspace:Raycast(position + offset, Vector3.new(0, -STAIN_DISTANCE, 0), getRaycastParams())
	-- A moving part would leave its stain hanging in the air.
	if not result or not (result.Instance :: BasePart).Anchored then
		return
	end

	local stain = Instance.new("Part")
	stain.Name = "BloodStain"
	stain.Shape = Enum.PartType.Cylinder
	stain.Size = Vector3.new(STAIN_THICKNESS, diameter, diameter)
	stain.CFrame = CFrame.lookAlong(result.Position, result.Normal) * CFrame.Angles(0, math.rad(90), 0)
	stain.Color = GoreConfig.BloodColor
	stain.Material = Enum.Material.SmoothPlastic
	stain.Reflectance = 0.1
	stain.Anchored = true
	stain.CanCollide = false
	stain.CanTouch = false
	stain.CanQuery = false
	stain.CastShadow = false
	stain.Parent = stainsFolder

	table.insert(stains, stain)
	if #stains > GoreConfig.MaxStains then
		local oldestStain = table.remove(stains, 1) :: BasePart
		oldestStain:Destroy()
	end
	Debris:AddItem(stain, GoreConfig.StainLifetime)
end

function GoreController:Bleed(part: BasePart, amount: number, duration: number)
	local level = GoreConfig.Levels[GoreConfig.Level]
	local bloodAmount = level.BloodAmount * amount
	if bloodAmount <= 0 then
		return
	end

	local emitter = createEmitter(part)
	emitter:Emit(math.ceil(GoreConfig.BurstParticles * bloodAmount))
	emitter.Rate = BLEED_RATE * bloodAmount
	emitter.Enabled = duration > 0
	Debris:AddItem(emitter, duration + PARTICLE_LIFETIME)
	task.delay(duration, function()
		emitter.Enabled = false
	end)

	if not level.HasStains then
		return
	end
	addStain(part.Position, 1 + 3 * bloodAmount)
	for _ = 1, math.floor(duration / STAIN_INTERVAL) do
		task.wait(STAIN_INTERVAL)
		if not part:IsDescendantOf(Workspace) then
			return
		end
		addStain(part.Position, 0.5 + math.random())
	end
end

function GoreController:Init()
	stainsFolder = Instance.new("Folder")
	stainsFolder.Name = "BloodStains"
	stainsFolder.Parent = Workspace
end

function GoreController:Start()
	-- The part is nil when it is somewhere this player has not streamed in.
	GoreService.Bled:Connect(function(part: BasePart?, amount: number, duration: number)
		if part then
			self:Bleed(part, amount, duration)
		end
	end)
end

return GoreController
