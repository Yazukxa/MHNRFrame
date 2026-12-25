local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local AtmosphereConfig = Framework.Common.AtmosphereConfig
local Tags = Framework.Common.Tags

local ROOF_SPREAD = 5
local ROOF_RAYS_NEEDED = 4
local WALL_RAY_COUNT = 8
local WALL_RAYS_NEEDED = 5
local ROOF_OFFSETS = {
	Vector3.zero,
	Vector3.new(ROOF_SPREAD, 0, 0),
	Vector3.new(-ROOF_SPREAD, 0, 0),
	Vector3.new(0, 0, ROOF_SPREAD),
	Vector3.new(0, 0, -ROOF_SPREAD),
}

-- Works out where the player is on a map this code knows nothing about.
local Surroundings = {}

local function isInside(zone: Instance, position: Vector3): boolean
	if not zone:IsA("BasePart") then
		return false
	end
	local localPosition = zone.CFrame:PointToObjectSpace(position)
	local halfSize = zone.Size / 2
	return math.abs(localPosition.X) <= halfSize.X
		and math.abs(localPosition.Y) <= halfSize.Y
		and math.abs(localPosition.Z) <= halfSize.Z
end

local function createRaycastParams(): RaycastParams
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(characters, character)
		end
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = characters
	-- Leaves are usually walk-through, and a canopy is not a roof.
	raycastParams.RespectCanCollide = true
	return raycastParams
end

function Surroundings.IsIndoors(position: Vector3): boolean
	local zones = CollectionService:GetTagged(Tags.IndoorZone)
	if #zones > 0 then
		for _, zone in zones do
			if isInside(zone, position) then
				return true
			end
		end
		return false
	end

	local raycastParams = createRaycastParams()
	local roofHits = 0
	for _, offset in ROOF_OFFSETS do
		if Workspace:Raycast(position + offset, Vector3.yAxis * AtmosphereConfig.RoofHeight, raycastParams) then
			roofHits += 1
		end
	end
	if roofHits < ROOF_RAYS_NEEDED then
		return false
	end

	local wallHits = 0
	for index = 1, WALL_RAY_COUNT do
		local angle = index / WALL_RAY_COUNT * math.pi * 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle)) * AtmosphereConfig.WallDistance
		if Workspace:Raycast(position, direction, raycastParams) then
			wallHits += 1
		end
	end
	return wallHits >= WALL_RAYS_NEEDED
end

-- The distance feels longer while the monster crouches. It is infinite when no monster is around.
function Surroundings.GetMonsterDistance(position: Vector3): number
	local closestDistance = math.huge
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local humanoid = monster:FindFirstChildOfClass("Humanoid")
		if not monster:IsA("Model") or not monster:IsDescendantOf(Workspace) or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local distance = (monster:GetPivot().Position - position).Magnitude
		if monster:GetAttribute("IsCrouching") then
			distance /= AtmosphereConfig.CrouchedDistanceMultiplier
		end
		closestDistance = math.min(closestDistance, distance)
	end
	return closestDistance
end

return Surroundings
