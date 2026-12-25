local CollectionService = game:GetService("CollectionService")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local DoorConfig = Framework.Common.DoorConfig
local Tags = Framework.Common.Tags

local SETTINGS = DoorConfig.Monster
local BLOWS = { Attack = SETTINGS.HitDelay, SpikeAttack = SETTINGS.HitDelay, Club = SETTINGS.HitDelay, SlamLand = 0 }
local RUSH_INTERVAL = 0.1

-- How the monster gets through doors, and through what survivors put in front of them.
local BarricadeService = {}

local function getForward(body: Types.MonsterBody): Vector3
	local look = body.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	return if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
end

-- The closest shut door the monster faces.
local function findDoor(body: Types.MonsterBody, forward: Vector3): Model?
	local position = body.RootPart.Position
	for _, door in Framework.Services.DoorService:GetShutDoors(position, SETTINGS.Reach) do
		local offset = (door.Doorway.Position - position) * Vector3.new(1, 0, 1)
		if offset.Magnitude < 1 or forward:Dot(offset.Unit) >= math.cos(math.rad(SETTINGS.ReachAngle)) then
			return door.Model
		end
	end
	return nil
end

-- The closest piece of furniture that stands across an open doorway, for when the door itself is no obstacle.
local function findPiece(body: Types.MonsterBody, forward: Vector3): Model?
	local position = body.RootPart.Position
	local closestPiece, closestDistance = nil, SETTINGS.Reach
	for _, model in CollectionService:GetTagged(Tags.Door) do
		if not model:IsA("Model") then
			continue
		end
		local door = Framework.Services.DoorService:GetDoor(model)
		if not door or not door.IsOpen or (door.Doorway.Position - position).Magnitude > SETTINGS.Reach then
			continue
		end
		for _, piece in Framework.Services.DoorService:GetBlockers(model) do
			local offset = (piece:GetPivot().Position - position) * Vector3.new(1, 0, 1)
			local isFaced = offset.Magnitude < 1 or forward:Dot(offset.Unit) >= math.cos(math.rad(SETTINGS.ReachAngle))
			if isFaced and offset.Magnitude < closestDistance then
				closestPiece, closestDistance = piece, offset.Magnitude
			end
		end
	end
	return closestPiece
end

local function strike(body: Types.MonsterBody, hits: number): boolean
	if body.IsStunned or body.Humanoid.Health <= 0 then
		return false
	end
	local DoorService = Framework.Services.DoorService
	local FurnitureService = Framework.Services.FurnitureService
	local forward = getForward(body)
	local door = findDoor(body, forward)
	if not door then
		local piece = findPiece(body, forward)
		if piece then
			FurnitureService:Hit(piece, hits, forward)
		end
		return piece ~= nil
	end
	local isHolding = false
	local blockers = DoorService:GetBlockers(door)
	for _, piece in blockers do
		if not FurnitureService:Hit(piece, hits, forward) then
			isHolding = true
		end
	end
	if not isHolding then
		DoorService:Burst(door, #blockers > 0)
	end
	return true
end

-- A rush counts once, on the first thing it runs into.
local function rush(body: Types.MonsterBody)
	while body.IsRushing do
		if strike(body, SETTINGS.RushHits) then
			return
		end
		task.wait(RUSH_INTERVAL)
	end
end

local function onMonsterAdded(monster: Instance)
	local body = Framework.Services.MonsterService:GetBodyOf(monster :: Model)
	if not body then
		return
	end
	body.Performed:Connect(function(moveName: string)
		local delay = (BLOWS :: { [string]: number })[moveName]
		if delay then
			task.delay(delay, strike, body, 1)
		elseif moveName == "Rush" then
			task.spawn(rush, body)
		end
	end)
end

-- Whether a door or a barricade the monster could hit stands between it and somewhere.
function BarricadeService:IsInTheWay(body: Types.MonsterBody, target: Vector3): boolean
	local offset = (target - body.RootPart.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude < 1 or Framework.Services.FightService:HasClearPath(body.RootPart.Position, target) then
		return false
	end
	local direction = offset.Unit
	return findDoor(body, direction) ~= nil or findPiece(body, direction) ~= nil
end

function BarricadeService:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Monster):Connect(onMonsterAdded)
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		onMonsterAdded(monster)
	end
end

return BarricadeService
