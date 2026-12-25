local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local BloodConfig = Framework.Common.BloodConfig
local GoreConfig = Framework.Common.GoreConfig
local Tags = Framework.Common.Tags

-- Blood that flies, sticks to whatever it lands on and gathers into pools. BloodEngine does the work, with
-- its PBR textures. This decides how much, which way, and what it passes through.
local Blood = {}

local LOOSE_GIBS_NAME = "LooseGibs"
local FILTER_LIFETIME = 0.5
local GROUND_DISTANCE = 14

local engine: any = nil
local sharedFilter: { Instance } = {}
local filterExpiresAt = 0

local function getEngine(): any
	if engine then
		return engine
	end
	local package = script:FindFirstAncestor("MainModule").Packages.BloodEngine
	for _, sound in package.Assets.Sounds.End:GetChildren() do
		sound.Volume = BloodConfig.LandingVolume
	end
	-- BloodEngine lists its images as it loads, so this comes first.
	for _, imageName in BloodConfig.BrokenImages do
		local image = package.Assets.Images:FindFirstChild(imageName)
		if image then
			image:Destroy()
		end
	end
	engine = Framework.Packages.BloodEngine.new(table.clone(BloodConfig.Engine))
	return engine
end

-- Invisible parts, which would otherwise catch blood in the air.
local function getSharedFilter(): { Instance }
	if os.clock() < filterExpiresAt then
		return sharedFilter
	end
	filterExpiresAt = os.clock() + FILTER_LIFETIME
	sharedFilter = CollectionService:GetTagged(Tags.IndoorZone)
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			local rootPart = character:FindFirstChild("HumanoidRootPart")
			if rootPart then
				table.insert(sharedFilter, rootPart)
			end
		end
	end
	table.insert(sharedFilter, Workspace:FindFirstChild(LOOSE_GIBS_NAME))
	return sharedFilter
end

local function getFilter(source: Instance?): { Instance }
	local filter = table.clone(getSharedFilter())
	if source then
		table.insert(filter, source)
	end
	return filter
end

local function hasStains(): boolean
	return GoreConfig.Levels[GoreConfig.Level].HasStains
end

function Blood.Load()
	if hasStains() then
		getEngine()
	end
end

-- spread is 0 for a jet and 1 for every way at once. The blood passes through source, the body it comes from.
function Blood.Spray(
	position: Vector3,
	direction: Vector3,
	count: number,
	speed: number,
	spread: number,
	source: Instance?
)
	if not hasStains() then
		return
	end
	local data = {
		Filter = getFilter(source),
		-- BloodEngine works in tens of studs a second.
		DropletVelocity = { speed * 0.3 / 10, speed * 1.2 / 10 },
	}
	for _ = 1, count do
		local heading = direction * (1 - spread) + Random.new():NextUnitVector() * spread
		getEngine():Emit(position, heading, data)
	end
end

-- Spreads slowly over the ground below, in a few overlapping patches.
function Blood.Pool(position: Vector3, diameter: number, source: Instance?)
	if not hasStains() then
		return
	end
	local data = table.clone(BloodConfig.Pool) :: { [string]: any }
	data.Filter = getFilter(source)
	data.DefaultSize = { diameter * 0.5, diameter * 0.8 }
	for _ = 1, BloodConfig.PatchesPerPool do
		local offset = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * diameter * 0.6
		getEngine():Emit(position + offset, -Vector3.yAxis, data)
	end
end

-- One mark of the trail a dragged body leaves.
function Blood.Smear(position: Vector3, source: Instance?)
	if not hasStains() then
		return
	end
	local data = table.clone(BloodConfig.Smear) :: { [string]: any }
	data.Filter = getFilter(source)
	getEngine():Emit(position, -Vector3.yAxis, data)
end

function Blood.FindGround(position: Vector3, source: Instance?): RaycastResult?
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = getFilter(source)
	return Workspace:Raycast(position, Vector3.new(0, -GROUND_DISTANCE, 0), raycastParams)
end

return Blood
