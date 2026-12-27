local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local FightConfig = Framework.Common.FightConfig
local Tags = Framework.Common.Tags

local HELD_ATTRIBUTE = "HeldMode"
local STRUGGLE_ATTRIBUTE = "StruggleProgress"
local BLINDED_ATTRIBUTE = "BlindedUntil"
local STAGGER_SLOW = "Stagger"
-- Skewered or pinned people cannot wriggle out by themselves.
local ESCAPABLE_HOLDS = { Carry = true, Drag = true }

-- What survivors can do to the monster, whichever way they do it, and the key they all mash.
local FightService = {
	Client = {
		Struggled = Framework.RemoteSignal(), -- the monster shakes, a rider holds on, a held victim breaks free
		Animated = Framework.RemoteSignal(), -- plays an animation once on the player's own character
	},
}

type Struggle = { Progress: number, UpdatedAt: number }

local stunReadyTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local hitTimes: { [Model]: { number } } = setmetatable({}, { __mode = "k" }) :: any
local staggerIds: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local struggles: { [Model]: Struggle } = setmetatable({}, { __mode = "k" }) :: any
local lastPressTimes: { [Player]: number } = {}

local function forgetStruggle(character: Model)
	struggles[character] = nil
	character:SetAttribute(STRUGGLE_ATTRIBUTE, nil)
end

function FightService:IsAbleBodied(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:IsDescendantOf(Workspace)
		and character:HasTag(Tags.Victim)
		and not character:GetAttribute("IsBleedingOut")
		and not character:GetAttribute("IsPinned")
		and not character:GetAttribute("IsBeingKilled")
		and not character:GetAttribute("IsMuffled")
		and not character:GetAttribute("IsMuffling")
end

-- Able bodied, and on their own two feet.
function FightService:IsFree(character: Model): boolean
	return self:IsAbleBodied(character)
		and not character:GetAttribute("IsRagdolled")
		and not character:GetAttribute(HELD_ATTRIBUTE)
		and not character:GetAttribute("IsClimbing")
		and not character:GetAttribute("IsHiding")
end

function FightService:FindMonster(
	position: Vector3,
	reach: number,
	filter: ((torso: BasePart) -> boolean)?
): Types.MonsterBody?
	local closestBody, closestDistance = nil, reach
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		local body = Framework.Services.MonsterService:GetBodyOf(monster)
		local torso = monster:FindFirstChild("Torso") or monster:FindFirstChild("HumanoidRootPart")
		if not body or not torso or body.Humanoid.Health <= 0 or not monster:IsDescendantOf(Workspace) then
			continue
		end
		local distance = (torso.Position - position).Magnitude
		if distance <= closestDistance and (not filter or filter(torso)) then
			closestBody, closestDistance = body, distance
		end
	end
	return closestBody
end

-- Whether nothing on the map is between the two. Characters do not count.
function FightService:HasClearPath(from: Vector3, to: Vector3, ignoredInstance: Instance?): boolean
	local ignoredInstances: { Instance } = { ignoredInstance :: any }
	for _, tagName in { Tags.Victim, Tags.Monster, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = ignoredInstances
	raycastParams.RespectCanCollide = true
	return Workspace:Raycast(from, to - from, raycastParams) == nil
end

-- Plays an animation from MonsterAnimationConfig once. A player's own machine plays theirs.
function FightService:Animate(character: Model, animationName: string)
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		self.Client.Animated:Fire(player, animationName)
		return
	end
	local animation = Framework.Shared.PublishedAnimation.Get(animationName)
	if animation then
		Framework.Shared.AnimationHandler.Play(character, animation, {
			Looped = false,
			Priority = Enum.AnimationPriority.Action2,
		})
	end
end

-- Stops the monster, unless it was stunned too recently. The move name is the animation it plays.
function FightService:Stun(body: Types.MonsterBody, duration: number, moveName: string): boolean
	local now = Workspace:GetServerTimeNow()
	if now < (stunReadyTimes[body.Character] or 0) or not body:Stun(duration, moveName) then
		return false
	end
	stunReadyTimes[body.Character] = now + duration + FightConfig.StunImmunity
	return true
end

function FightService:Stagger(body: Types.MonsterBody, multiplier: number, duration: number)
	local monster = body.Character
	local staggerId = (staggerIds[monster] or 0) + 1
	staggerIds[monster] = staggerId
	body:SetSlow(STAGGER_SLOW, multiplier)
	task.delay(duration, function()
		if staggerIds[monster] == staggerId and Framework.Services.MonsterService:GetBodyOf(monster) == body then
			body:SetSlow(STAGGER_SLOW, nil)
		end
	end)
end

function FightService:Blind(body: Types.MonsterBody, duration: number)
	local blindedUntil = Workspace:GetServerTimeNow() + duration
	local character = body.Character
	if blindedUntil > ((character:GetAttribute(BLINDED_ATTRIBUTE) or 0) :: number) then
		character:SetAttribute(BLINDED_ATTRIBUTE, blindedUntil)
	end
end

-- Lands a weapon on the monster. A few in quick succession stun it, and each loosens its hold.
function FightService:Strike(body: Types.MonsterBody, direction: Vector3)
	local weapon = FightConfig.Items.Weapon
	local monster = body.Character
	local now = Workspace:GetServerTimeNow()
	local recentHits: { number } = {}
	local previousHits: { number } = hitTimes[monster] or {}
	for _, hitTime in previousHits do
		if now - hitTime < weapon.HitWindow then
			table.insert(recentHits, hitTime)
		end
	end
	table.insert(recentHits, now)
	hitTimes[monster] = recentHits

	Framework.Services.GoreService:Bleed(monster, 0.35, direction)
	self:Stagger(body, weapon.StaggerMultiplier, weapon.StaggerDuration)
	if body.Held then
		self:AddStruggle(body.Held.Character, weapon.FreeingAmount)
	end
	if #recentHits >= weapon.HitsToStun and self:Stun(body, weapon.StunDuration, "Stunned") then
		hitTimes[monster] = nil
	elseif not body.IsStunned and not body.IsKilling then
		body.Performed:Fire("Staggered")
	end
end

-- Brings whoever the monster holds closer to breaking free, from 0 to 1.
function FightService:AddStruggle(character: Model, amount: number): boolean
	local body = Framework.Services.MonsterService:GetHolder(character)
	local held = if body then body.Held else nil
	if not body or not held or not ESCAPABLE_HOLDS[held.Mode] or not self:IsAbleBodied(character) then
		return false
	end
	local now = Workspace:GetServerTimeNow()
	local struggle = struggles[character]
	if not struggle then
		struggle = { Progress = 0, UpdatedAt = now }
		struggles[character] = struggle
	end
	local faded = (now - struggle.UpdatedAt) / FightConfig.Struggle.FadeTime
	struggle.Progress = math.max(struggle.Progress - faded, 0) + amount
	struggle.UpdatedAt = now
	if struggle.Progress < 1 then
		character:SetAttribute(STRUGGLE_ATTRIBUTE, struggle.Progress)
		return true
	end
	forgetStruggle(character)
	body:Stun(FightConfig.Struggle.StunDuration, "Staggered")
	Framework.Services.SoundEffectService:Play("StruggleFree", character)
	return true
end

local function onStruggled(player: Player)
	local now = Workspace:GetServerTimeNow()
	local character = player.Character
	if not character or now - (lastPressTimes[player] or 0) < FightConfig.PressInterval then
		return
	end
	lastPressTimes[player] = now

	local ClimbService = Framework.Services.ClimbService
	local body = Framework.Services.MonsterService:GetBody(player)
	if body then
		ClimbService:Shake(body)
	elseif character:GetAttribute("IsClimbing") then
		ClimbService:HoldOn(character)
	elseif character:GetAttribute(HELD_ATTRIBUTE) then
		local holder = Framework.Services.MonsterService:GetHolder(character)
		local riderCount = if holder then ClimbService:CountRiders(holder.Character) else 0
		local strength = 1 + riderCount * FightConfig.Struggle.RiderBonus
		FightService:AddStruggle(character, strength / FightConfig.Struggle.PressesToEscape)
	end
end

local function onVictimAdded(character: Instance)
	if character:IsA("Model") then
		character:GetAttributeChangedSignal(HELD_ATTRIBUTE):Connect(function()
			forgetStruggle(character)
		end)
	end
end

function FightService:Start()
	self.Client.Struggled:Connect(onStruggled)
	CollectionService:GetInstanceAddedSignal(Tags.Victim):Connect(onVictimAdded)
	for _, character in CollectionService:GetTagged(Tags.Victim) do
		onVictimAdded(character)
	end
	Framework.OnPlayerRemoving(function(player: Player)
		lastPressTimes[player] = nil
	end)
end

return FightService
