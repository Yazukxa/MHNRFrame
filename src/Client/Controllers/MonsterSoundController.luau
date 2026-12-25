local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local REPLACED_SOUNDS = { "Running", "Jumping", "Landing", "Died" }
local MIN_AIR_TIME = 0.3
local MIN_JUMP_SPEED = 15

-- The monster's body: its footsteps, jumps, breath and death. Its moves come from the server.
local MonsterSoundController = {}

type Monster = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	RaycastParams: RaycastParams,
	Distance: number,
	LeftGroundAt: number?,
}

local monsters: { [Instance]: Monster } = {}

-- Other players' humanoids do not say what they stand on, so this looks for itself.
local function isOnGround(monster: Monster): boolean
	local rootPart = monster.RootPart
	local reach = rootPart.Size.Y * 1.5 + 1
	return Workspace:Raycast(rootPart.Position, Vector3.new(0, -reach, 0), monster.RaycastParams) ~= nil
end

-- The sounds its body makes on its own, which silent mode stops.
local function playBodySound(character: Model, cueName: string, part: BasePart, volumeScale: number?)
	if not (character:GetAttribute("IsSilent") and SoundConfig.Silenced[cueName]) then
		Framework.Controllers.SoundEffectController:Play(cueName, part, volumeScale)
	end
end

local function update(monster: Monster, deltaTime: number)
	if monster.Humanoid.Health <= 0 then
		return
	end
	local character, rootPart = monster.Character, monster.RootPart
	local velocity = rootPart.AssemblyLinearVelocity
	local volumeScale = if character:GetAttribute("IsCrouching") then SoundConfig.CrouchVolume else 1

	if not isOnGround(monster) then
		if not monster.LeftGroundAt then
			monster.LeftGroundAt = os.clock()
			if velocity.Y > MIN_JUMP_SPEED then
				playBodySound(character, "MonsterJump", rootPart, volumeScale)
			end
		end
		return
	end
	local leftGroundAt = monster.LeftGroundAt
	monster.LeftGroundAt = nil
	if leftGroundAt and os.clock() - leftGroundAt > MIN_AIR_TIME then
		monster.Distance = 0
		playBodySound(character, "MonsterLand", rootPart, volumeScale)
		return
	end

	monster.Distance += (velocity * Vector3.new(1, 0, 1)).Magnitude * deltaTime
	local stride = if character:GetAttribute("IsRushing") then SoundConfig.RushStride else SoundConfig.WalkStride
	if monster.Distance >= stride then
		monster.Distance = 0
		playBodySound(character, "MonsterFootstep", rootPart, volumeScale)
	end
end

local function watch(character: Instance)
	if monsters[character] or not character:IsA("Model") then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not rootPart or not character:HasTag(Tags.Monster) or monsters[character] then
		return
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.RespectCanCollide = true
	monsters[character] = {
		Character = character,
		Humanoid = humanoid :: Humanoid,
		RootPart = rootPart :: BasePart,
		RaycastParams = raycastParams,
		Distance = 0,
		LeftGroundAt = nil,
	}

	local SoundEffectController = Framework.Controllers.SoundEffectController
	local wasAlive = true
	humanoid.HealthChanged:Connect(function(health: number)
		if wasAlive and health <= 0 then
			wasAlive = false
			SoundEffectController:Play("MonsterDie", rootPart)
		end
	end)
	SoundEffectController:Repeat(SoundConfig.Intervals.MonsterBreath, function()
		if not monsters[character] or humanoid.Health <= 0 then
			return false
		end
		playBodySound(character, "MonsterBreath", character:FindFirstChild("Head") or rootPart)
		return true
	end)
	Framework.Modules.DefaultSounds.Silence(character, REPLACED_SOUNDS)
end

function MonsterSoundController:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Monster):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Tags.Monster):Connect(function(character: Instance)
		monsters[character] = nil
	end)
	for _, character in CollectionService:GetTagged(Tags.Monster) do
		task.spawn(watch, character)
	end
	RunService.Heartbeat:Connect(function(deltaTime: number)
		for _, monster in monsters do
			update(monster, deltaTime)
		end
	end)
end

return MonsterSoundController
