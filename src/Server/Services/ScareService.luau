local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local ScareConfig = Framework.Common.ScareConfig
local Tags = Framework.Common.Tags

local ON_ATTRIBUTE = "AreScaresOn" -- on Workspace, set by the scares command

-- Scares everyone has to agree on. ScareController decides when, and does the ones only one player notices.
local ScareService = {
	Client = {
		HouseRequested = Framework.RemoteSignal(), -- the name of one of SHARED_SCARES
		Triggered = Framework.RemoteSignal(), -- the name of a scare to play now
		LightsDied = Framework.RemoteSignal(), -- the position they die towards, seconds of darkness
		SenseTested = Framework.RemoteSignal(), -- a level of SensesController, and what to hold it at for a while
		LightningStruck = Framework.RemoteSignal(), -- seconds until the thunder
	},
}

local SHARED_SCARES = { HouseDoor = true, Lights = true, Lightning = true, Flashlight = true }

local random = Random.new()
local lastRequestTimes: { [Player]: number } = {}
local lastSharedTime = -math.huge

local function isSurvivorNear(position: Vector3, distance: number): boolean
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		if character:IsA("Model") and character:IsDescendantOf(Workspace) then
			if (character:GetPivot().Position - position).Magnitude < distance then
				return true
			end
		end
	end
	return false
end

local function haunt(name: string, player: Player): boolean
	local character = player.Character
	if name == "Flashlight" then
		return Framework.Services.FlashlightService:Fail(player)
	elseif name == "Lightning" then
		local thunderDelay = ScareConfig.Lightning.ThunderDelay
		ScareService.Client.LightningStruck:FireAll(random:NextNumber(thunderDelay.Min, thunderDelay.Max))
		return true
	elseif not character then
		return false
	elseif name == "HouseDoor" then
		return ScareService:HauntDoor(character:GetPivot().Position)
	elseif name == "Lights" then
		ScareService:KillLights(character:GetPivot().Position)
		return true
	end
	return false
end

-- Moves a door that is near enough to hear and that nobody is standing at.
function ScareService:HauntDoor(position: Vector3): boolean
	local settings = ScareConfig.House
	local doors = {}
	for _, model in CollectionService:GetTagged(Tags.Door) do
		local leaf = model:FindFirstChild("Leaf")
		if not leaf or not leaf:IsA("BasePart") or not leaf:IsDescendantOf(Workspace) then
			continue
		end
		local distance = (leaf.Position - position).Magnitude
		if
			distance >= settings.DoorDistance.Min
			and distance <= settings.DoorDistance.Max
			and not isSurvivorNear(leaf.Position, settings.DoorClearance)
		then
			table.insert(doors, model)
		end
	end
	random:Shuffle(doors)
	for _, model in doors do
		local isSlam = model:GetAttribute("IsOpen") == true and random:NextNumber() < settings.SlamChance
		local duration = if isSlam
			then settings.SlamDuration
			else random:NextNumber(settings.CreakDuration.Min, settings.CreakDuration.Max)
		if Framework.Services.DoorService:Haunt(model, duration, if isSlam then "HauntSlam" else "HauntCreak") then
			return true
		end
	end
	return false
end

function ScareService:KillLights(position: Vector3)
	local darkTime = ScareConfig.Lights.DarkTime
	self.Client.LightsDied:FireAll(position, random:NextNumber(darkTime.Min, darkTime.Max))
end

-- Plays one now, whatever else is going on.
function ScareService:Trigger(player: Player, name: string)
	if SHARED_SCARES[name] then
		haunt(name, player)
	else
		self.Client.Triggered:Fire(player, name)
	end
end

function ScareService:TestSense(player: Player, name: string, level: number)
	self.Client.SenseTested:Fire(player, name, level)
end

local function onHouseRequested(player: Player, name: any)
	local now = os.clock()
	if
		typeof(name) ~= "string"
		or not SHARED_SCARES[name]
		or Workspace:GetAttribute(ON_ATTRIBUTE) == false
		or now - (lastRequestTimes[player] or -math.huge) < ScareConfig.House.RequestGap
	then
		return
	end
	lastRequestTimes[player] = now
	if name == "Flashlight" then
		haunt(name, player)
	elseif now - lastSharedTime >= ScareConfig.House.SharedGap and haunt(name, player) then
		lastSharedTime = now
	end
end

function ScareService:Start()
	self.Client.HouseRequested:Connect(onHouseRequested)
	Framework.OnPlayerRemoving(function(player: Player)
		lastRequestTimes[player] = nil
	end)
end

return ScareService
