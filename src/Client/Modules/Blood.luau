local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GoreConfig = Framework.Common.GoreConfig
local Tags = Framework.Common.Tags

type Droplet = {
	Part: BasePart,
	Velocity: Vector3,
	Size: number,
	TimeLeft: number,
}

-- Blood that flies, lands on whatever it hits, runs down walls, gathers into pools and dries.
local Blood = {}

local FOLDER_NAME = "BloodEffects"
local DROPLET_LIFETIME = 3
local PARAMS_LIFETIME = 0.5
local GROUND_DISTANCE = 14
local STAIN_THICKNESS = 0.06
local FADE_DURATION = 6
local WET_REFLECTANCE = 0.18
local WALL_MAX_NORMAL_Y = 0.35
local DRIP_MIN_SIZE = 0.22
local DRIP_CHANCE = 0.35

local folder: Folder? = nil
local droplets: { Droplet } = {}
local spareParts: { BasePart } = {}
local stains: { BasePart } = {}
local stepConnection: RBXScriptConnection? = nil
local raycastParams: RaycastParams? = nil
local raycastParamsExpireAt = 0

local function getFolder(): Folder
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = Workspace
		folder = newFolder
	end
	return folder :: Folder
end

local function getRaycastParams(): RaycastParams
	if raycastParams and os.clock() < raycastParamsExpireAt then
		return raycastParams
	end
	local ignoredInstances: { Instance } = { getFolder() }
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end
	local newParams = RaycastParams.new()
	newParams.FilterType = Enum.RaycastFilterType.Exclude
	newParams.FilterDescendantsInstances = ignoredInstances
	raycastParams = newParams
	raycastParamsExpireAt = os.clock() + PARAMS_LIFETIME
	return newParams
end

local function randomUnit(): Vector3
	return Random.new():NextUnitVector()
end

-- A sphere mesh stretches with its part, so one shape does for droplets, stains, drips and pools.
local function createPart(): BasePart
	local part = Instance.new("Part")
	part.Name = "Blood"
	part.Material = Enum.Material.SmoothPlastic
	part.Color = GoreConfig.BloodColor
	part.Reflectance = WET_REFLECTANCE
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Lies flat on the surface. The long side follows direction where it can.
local function getSurfaceCFrame(position: Vector3, normal: Vector3, direction: Vector3): CFrame
	local along = direction - normal * direction:Dot(normal)
	if along.Magnitude < 0.01 then
		along = randomUnit():Cross(normal)
	end
	if along.Magnitude < 0.01 then
		along = normal:Cross(Vector3.xAxis + Vector3.zAxis / 2)
	end
	along = along.Unit
	return CFrame.fromMatrix(position, normal:Cross(along), normal, along)
end

local function addStain(cframe: CFrame, size: Vector3): BasePart
	local stain = createPart()
	stain.Size = size
	stain.CFrame = cframe
	stain.Parent = getFolder()

	table.insert(stains, stain)
	if #stains > GoreConfig.MaxStains then
		local oldestStain = table.remove(stains, 1) :: BasePart
		oldestStain:Destroy()
	end
	TweenService:Create(stain, TweenInfo.new(GoreConfig.DryDuration, Enum.EasingStyle.Linear), {
		Color = GoreConfig.DriedBloodColor,
		Reflectance = 0,
	}):Play()
	local fadeInfo = TweenInfo.new(
		FADE_DURATION,
		Enum.EasingStyle.Linear,
		Enum.EasingDirection.Out,
		0,
		false,
		math.max(0, GoreConfig.StainLifetime - FADE_DURATION)
	)
	TweenService:Create(stain, fadeInfo, { Transparency = 1 }):Play()
	Debris:AddItem(stain, GoreConfig.StainLifetime)
	return stain
end

local function hasStains(): boolean
	return GoreConfig.Levels[GoreConfig.Level].HasStains
end

-- A moving part would leave its stain hanging in the air.
local function canStain(result: RaycastResult?): boolean
	return result ~= nil and (result.Instance :: BasePart).Anchored
end

local function runDown(position: Vector3, normal: Vector3, width: number)
	local length = width * (4 + math.random() * 10)
	local thickness = STAIN_THICKNESS * 1.3
	local drip = addStain(getSurfaceCFrame(position, normal, -Vector3.yAxis), Vector3.new(width, thickness, width))
	local down = drip.CFrame.LookVector * -1
	TweenService
		:Create(drip, TweenInfo.new(1.5 + math.random() * 3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(width, thickness, length),
			CFrame = drip.CFrame + down * (length - width) / 2,
		})
		:Play()
end

local function splat(result: RaycastResult, velocity: Vector3, size: number)
	local normal = result.Normal
	local speedAlong = (velocity - normal * velocity:Dot(normal)).Magnitude
	-- Blood landing at a slant leaves a longer mark.
	local width = size * (1.6 + math.random() * 1.6)
	local length = width * math.clamp(1 + speedAlong / 20, 1, 3.5)
	addStain(getSurfaceCFrame(result.Position, normal, velocity), Vector3.new(width, STAIN_THICKNESS, length))
	if math.abs(normal.Y) < WALL_MAX_NORMAL_Y and size > DRIP_MIN_SIZE and math.random() < DRIP_CHANCE then
		runDown(result.Position, normal, size * 0.5)
	end
end

local function moveDroplet(droplet: Droplet, position: Vector3)
	local speed = droplet.Velocity.Magnitude
	local length = droplet.Size * math.clamp(1 + speed / 18, 1, 4)
	droplet.Part.Size = Vector3.new(droplet.Size, droplet.Size, length)
	droplet.Part.CFrame = if speed > 0.1
		then CFrame.lookAlong(
			position,
			droplet.Velocity.Unit,
			if math.abs(droplet.Velocity.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		)
		else CFrame.new(position)
end

local function removeDroplet(index: number)
	local droplet = droplets[index]
	droplet.Part.Parent = nil
	table.insert(spareParts, droplet.Part)
	droplets[index] = droplets[#droplets]
	droplets[#droplets] = nil
end

local function step(deltaTime: number)
	local params = getRaycastParams()
	for index = #droplets, 1, -1 do
		local droplet = droplets[index]
		local position = droplet.Part.Position
		droplet.Velocity -= Vector3.new(0, GoreConfig.DropletGravity * deltaTime, 0)
		droplet.TimeLeft -= deltaTime
		local offset = droplet.Velocity * deltaTime
		local result = Workspace:Raycast(position, offset, params)
		if result or droplet.TimeLeft <= 0 then
			if result and canStain(result) and hasStains() then
				splat(result, droplet.Velocity, droplet.Size)
			end
			removeDroplet(index)
		else
			moveDroplet(droplet, position + offset)
		end
	end
	if #droplets == 0 and stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
end

-- spread is 0 for a jet and 1 for every way at once.
function Blood.Spray(position: Vector3, direction: Vector3, count: number, speed: number, spread: number)
	for _ = 1, math.min(count, GoreConfig.MaxDroplets - #droplets) do
		local part = table.remove(spareParts) or createPart()
		local heading = direction * (1 - spread) + randomUnit() * spread
		local droplet = {
			Part = part,
			Velocity = heading * speed * (0.4 + math.random() * 0.8),
			-- Mostly fine drops, with a few heavy ones.
			Size = 0.08 + math.random() ^ 3 * 0.32,
			TimeLeft = DROPLET_LIFETIME,
		}
		moveDroplet(droplet, position)
		part.Parent = getFolder()
		table.insert(droplets, droplet)
	end
	if #droplets > 0 and not stepConnection then
		stepConnection = RunService.Heartbeat:Connect(step)
	end
end

function Blood.FindGround(position: Vector3): RaycastResult?
	local result = Workspace:Raycast(position, Vector3.new(0, -GROUND_DISTANCE, 0), getRaycastParams())
	return if canStain(result) then result else nil
end

-- Spreads slowly over the ground below, out from the middle and unevenly.
function Blood.Pool(position: Vector3, diameter: number, duration: number)
	if not hasStains() then
		return
	end
	local lobeCount = 3 + math.random(3)
	for lobe = 1, lobeCount do
		local angle = lobe / lobeCount * math.pi * 2 + math.random()
		local distance = if lobe == 1 then 0 else diameter * (0.2 + math.random() * 0.2)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		local result = Blood.FindGround(position + offset)
		if not result then
			continue
		end
		local width = diameter * (if lobe == 1 then 0.8 else 0.35 + math.random() * 0.3)
		local size = Vector3.new(width, STAIN_THICKNESS + math.random() * 0.03, width * (0.75 + math.random() * 0.4))
		local stain = addStain(
			getSurfaceCFrame(result.Position, result.Normal, randomUnit()),
			Vector3.new(size.X * 0.15, STAIN_THICKNESS, size.Z * 0.15)
		)
		TweenService:Create(
			stain,
			TweenInfo.new(duration * (0.7 + math.random() * 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = size }
		):Play()
	end
end

-- One stroke of a trail along the ground, between two hits from FindGround.
function Blood.Smear(from: RaycastResult, to: RaycastResult, width: number)
	if not hasStains() then
		return
	end
	local offset = to.Position - from.Position
	local strokeWidth = width * (0.6 + math.random() * 0.6)
	local sideways = offset:Cross(to.Normal)
	local drift = if sideways.Magnitude > 0.01
		then sideways.Unit * (math.random() - 0.5) * width * 0.4
		else Vector3.zero
	addStain(
		getSurfaceCFrame(from.Position + offset / 2 + drift, to.Normal, offset),
		Vector3.new(strokeWidth, STAIN_THICKNESS, offset.Magnitude * 1.7)
	)
end

return Blood
