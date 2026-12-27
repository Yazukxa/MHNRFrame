local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local SETTINGS = Framework.Common.ScareConfig.Reveal
local Tags = Framework.Common.Tags

local LOOK_INTERVAL = 0.1
local BUSY_ATTRIBUTES = { "HeldMode", "IsBleedingOut", "IsPinned", "IsClimbing", "IsBeingKilled" }

-- The jump when the real monster comes into view after they had lost sight of it. Your eyes lock on: sight narrows
-- hard and lets go slowly. SensesController and AtmosphereController draw it.
local RevealController = {}

local startedAt = -math.huge
local strength = 0
local lastSeenTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastTime = -math.huge

local function getSurvivor(): Model?
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") then
		return nil
	end
	return character
end

local function isBusy(character: Model): boolean
	for _, attributeName in BUSY_ATTRIBUTES do
		if character:GetAttribute(attributeName) then
			return true
		end
	end
	return false
end

-- How far it is from them, if it is in their view, which may be from behind their back. A silent one has to be nearly looked at, so that the jump never points it
-- out to someone who missed it.
local function getSeenDistance(monster: Model, character: Model, camera: Camera): number?
	local head = monster:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or not head:IsDescendantOf(Workspace) then
		return nil
	end
	local isSilent = monster:GetAttribute("IsSilent") == true
	local offset = head.Position - camera.CFrame.Position
	local distance = (head.Position - character:GetPivot().Position).Magnitude
	if offset.Magnitude < 0.1 or distance > (if isSilent then SETTINGS.SilentDistance else SETTINGS.Distance) then
		return nil
	end
	local angle = math.deg(math.acos(math.clamp(offset.Unit:Dot(camera.CFrame.LookVector), -1, 1)))
	if angle > (if isSilent then SETTINGS.SilentAngle else SETTINGS.Angle) then
		return nil
	end
	local raycastParams = Framework.Modules.Surroundings.GetRaycastParams()
	return if Workspace:Raycast(camera.CFrame.Position, offset, raycastParams) then nil else distance
end

-- From 0 to 1.
function RevealController:GetLevel(): number
	local elapsed = os.clock() - startedAt
	if elapsed < SETTINGS.RiseTime then
		return strength * elapsed / SETTINGS.RiseTime
	end
	return strength * (1 - math.clamp((elapsed - SETTINGS.RiseTime) / SETTINGS.FallTime, 0, 1)) ^ 2
end

function RevealController:Play(newStrength: number)
	strength = newStrength
	startedAt = os.clock()
	Framework.Controllers.SoundEffectController:PlayIfReady("BehindSting", nil, newStrength)
end

-- For trying it alone: a figure stands in for the monster.
function RevealController:Preview()
	local character = getSurvivor()
	local camera = Workspace.CurrentCamera
	local figure = if character then Framework.Modules.Apparition.new() else nil
	if not character or not camera or not figure then
		return
	end
	local position = character:GetPivot().Position
	local look = (camera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local raycastParams = Framework.Modules.Surroundings.GetRaycastParams()
	local wall = Workspace:Raycast(position, look * (SETTINGS.PreviewDistance + 2), raycastParams)
	local spot = position + look * (if wall then math.max(wall.Distance - 2, 1) else SETTINGS.PreviewDistance)
	local ground = Workspace:Raycast(spot, Vector3.yAxis * -12, raycastParams)
	Framework.Modules.Apparition.Place(figure, if ground then ground.Position else spot, position)
	self:Play(1)
	task.delay(SETTINGS.PreviewTime, function()
		figure:Destroy()
	end)
end

local function update()
	local character = getSurvivor()
	local camera = Workspace.CurrentCamera
	if not character or not camera then
		return
	end
	local now = os.clock()
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local distance = if monster:IsA("Model") then getSeenDistance(monster, character, camera) else nil
		if not distance then
			continue
		end
		local unseenTime = now - (lastSeenTimes[monster] or -math.huge)
		lastSeenTimes[monster] = now
		if unseenTime < SETTINGS.UnseenTime or now - lastTime < SETTINGS.Cooldown or isBusy(character) then
			continue
		end
		lastTime = now
		local nearness = 1 - math.clamp(distance / SETTINGS.Distance, 0, 1)
		RevealController:Play(math.lerp(SETTINGS.WeakestStrength, 1, nearness))
	end
end

function RevealController:Start()
	if not SETTINGS.IsEnabled then
		return
	end
	task.spawn(function()
		while true do
			task.wait(LOOK_INTERVAL)
			update()
		end
	end)
end

return RevealController
