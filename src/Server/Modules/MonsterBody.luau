local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local KillConfig = Framework.Common.KillConfig
local MonsterConfig = Framework.Common.MonsterConfig
local Tags = Framework.Common.Tags

-- Everything the monster's body can do. It only knows about characters, so a player's inputs and
-- an AI can both drive it. MonsterService is what connects it to a player.
local MonsterBody = {}
MonsterBody.__index = MonsterBody

local HAND_NAMES = { "RightHand", "Right Arm" }
local LEFT_HAND_NAMES = { "LeftHand", "Left Arm" }
local TORSO_NAMES = { "UpperTorso", "Torso" }
local FOOT_NAMES = { "RightFoot", "Right Leg", "LeftFoot", "Left Leg" }
-- A landing is an upward jolt, or coming to rest, with ground this close below.
local LANDING_SPEED_LOSS = 25
local LANDING_REST_SPEED = 8
local LANDING_HEIGHT = 4
local LANDING_GRACE = 0.25
local SLAM_LANDING_REACH = 2 -- of the height of its HumanoidRootPart
-- Which way each Spray in KillConfig goes, as the monster sees it.
local SPRAYS = {
	Up = Vector3.new(0, 1, 0),
	Forward = Vector3.new(0, 0.2, -1),
	Back = Vector3.new(0, 0.3, 1),
	Left = Vector3.new(-1, 0.3, 0),
	Right = Vector3.new(1, 0.3, 0),
}
local HOLD_MODES = { Carry = true, Drag = true }
local HOLD_ATTRIBUTE = "HeldMode"
local KILL_ATTRIBUTE = "IsBeingKilled"
local LIMB_EFFECTS = { LeftArm = true, RightArm = true, LeftLeg = true, RightLeg = true, Head = true }
local BLOOD_BEAT_AMOUNT = 0.6
local CARRY_OFFSET = CFrame.new(0, -1, -1) * CFrame.Angles(math.rad(-90), 0, 0)
local COLLISION_GROUPS = { Carry = "MonsterHeld", Drag = "MonsterDragged", Skewer = "MonsterHeld" }
-- The spike goes in at the chest, which faces the monster, and the head is up when the arm is level.
local SKEWER_ROTATION = CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi)
local SKEWER_DEPTH = 0.5 -- how far down the spike they sit, of its length
-- These do not give a silent monster away.
local QUIET_ABILITIES = { Spike = true, Silent = true }

local function findPart(character: Model, partNames: { string }): BasePart?
	for _, partName in partNames do
		local part = character:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getHumanoid(character: Model): Humanoid?
	return character:FindFirstChildOfClass("Humanoid")
end

-- An R6 arm or leg is one part, so its hand or foot is the bottom of it.
local function getGripOffset(part: BasePart): CFrame
	if string.find(part.Name, "Arm$") or string.find(part.Name, "Leg$") then
		return CFrame.new(0, -part.Size.Y / 2, 0)
	end
	return CFrame.identity
end

local function createAttachment(part: BasePart, trove: Types.Trove): Attachment
	local attachment = trove:Add(Instance.new("Attachment"))
	attachment.CFrame = getGripOffset(part)
	attachment.Parent = part
	return attachment
end

function MonsterBody.new(character: Model, owner: Player?): Types.MonsterBody
	local humanoid = getHumanoid(character)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart then
		error(`{character:GetFullName()} needs a Humanoid and a HumanoidRootPart to be the monster`, 2)
	end

	local self = setmetatable({
		Character = character,
		Humanoid = humanoid,
		RootPart = rootPart,
		Owner = owner,
		Held = nil,
		IsRushing = false,
		IsCrouching = false,
		IsKilling = false,
		IsStunned = false,
		IsSilent = false,
		-- What a grapple or a slam has under way.
		MoveTrove = nil,
		IsDestroyed = false,
		Spike = nil,
		KillThread = nil,
		KillTarget = nil,
		LastKillName = nil,
		-- The name of each move as it happens, for whoever plays its animation.
		Performed = Framework.Signal.new(),
		-- The name of a move and who it hit, at the moment it does. A kill does this for each of its hits.
		Connected = Framework.Signal.new(),
		-- Fires when it does something violent enough to throw off anyone hanging on to it, with the move's name.
		Shook = Framework.Signal.new(),
		ReadyTimes = {},
		Slows = {},
		StunId = 0,
		Trove = Framework.Trove.new(),
	}, MonsterBody)

	local walkSpeed, jumpHeight, useJumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.UseJumpPower
	self.Trove:Add(function()
		humanoid.WalkSpeed = walkSpeed
		humanoid.JumpHeight = jumpHeight
		humanoid.UseJumpPower = useJumpPower
	end)

	self.Trove:Connect(humanoid.Died, function()
		self:EndMove()
		self:Release()
	end)
	self:RefreshMovement()
	return self :: any
end

function MonsterBody.RefreshMovement(self)
	local speed = MonsterConfig.WalkSpeed
	if self.IsRushing then
		speed = MonsterConfig.RushSpeed
	elseif self.IsCrouching then
		speed = MonsterConfig.CrouchSpeed
	end
	if self.Held then
		speed *= if self.Held.Mode == "Carry"
			then MonsterConfig.CarrySpeedMultiplier
			else MonsterConfig.DragSpeedMultiplier
	end
	for _, multiplier in self.Slows do
		speed *= multiplier
	end
	local isStuck = self.IsKilling or self.IsStunned
	if isStuck then
		speed = 0
	end
	self.Humanoid.UseJumpPower = false
	self.Humanoid.JumpHeight = if isStuck then 0 else MonsterConfig.JumpHeight
	self.Humanoid.WalkSpeed = speed

	-- For the client to animate from.
	self.Character:SetAttribute("IsRushing", self.IsRushing)
	self.Character:SetAttribute("IsCrouching", self.IsCrouching)
	self.Character:SetAttribute("IsStunned", self.IsStunned or nil)
	self.Character:SetAttribute("HoldMode", if self.Held then self.Held.Mode else nil)
end

function MonsterBody.CanAct(self): boolean
	return not self.IsDestroyed and not self.IsKilling and not self.IsStunned and self.Humanoid.Health > 0
end

-- Slows add up by multiplying. Each one has a name, so that whatever added it can change it or, with nil, end it.
function MonsterBody.SetSlow(self, slowName: string, multiplier: number?)
	self.Slows[slowName] = multiplier
	self:RefreshMovement()
end

-- It drops whoever it holds and can do nothing until this is over. A longer stun replaces a shorter one.
-- The animation is Stunned unless another is named.
function MonsterBody.Stun(self, duration: number, moveName: string?): boolean
	local now = Workspace:GetServerTimeNow()
	if self.IsDestroyed or self.Humanoid.Health <= 0 or now + duration <= (self.StunEndsAt or 0) then
		return false
	end
	self.StunEndsAt = now + duration
	self.StunId += 1
	local stunId = self.StunId
	self.IsStunned = true
	self.IsRushing = false
	self:EndMove()
	self:SetSilent(false)
	self:Release()
	self:RefreshMovement()
	self.Performed:Fire(moveName or "Stunned")
	task.delay(duration, function()
		if self.StunId == stunId and not self.IsDestroyed then
			self.IsStunned = false
			self:RefreshMovement()
		end
	end)
	return true
end

-- The end of each cooldown is also an attribute on the character, such as RushReadyAt, for UI to read.
function MonsterBody.TryUse(self, abilityName: string, cooldown: number): boolean
	local now = Workspace:GetServerTimeNow()
	if not self:CanAct() or now < (self.ReadyTimes[abilityName] or 0) then
		return false
	end
	if not QUIET_ABILITIES[abilityName] then
		self:SetSilent(false)
	end
	self.ReadyTimes[abilityName] = now + cooldown
	self.Character:SetAttribute(`{abilityName}ReadyAt`, now + cooldown)
	return true
end

function MonsterBody.IsInReach(self, position: Vector3, reach: number): boolean
	local offset = position - self.RootPart.Position
	if offset.Magnitude > reach then
		return false
	end
	local flatOffset = offset * Vector3.new(1, 0, 1)
	if flatOffset.Magnitude < 1 then
		return true
	end
	local flatLook = self.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	return flatLook.Magnitude > 0 and flatLook.Unit:Dot(flatOffset.Unit) >= math.cos(math.rad(MonsterConfig.ReachAngle))
end

-- For rays that go through everyone.
function MonsterBody.GetRaycastParams(self, target: Instance?): RaycastParams
	local ignoredInstances: { Instance } = { self.Character }
	if target then
		table.insert(ignoredInstances, target)
	end
	for _, tagName in { Tags.Victim, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = ignoredInstances
	raycastParams.RespectCanCollide = true
	return raycastParams
end

function MonsterBody.RaycastPastCharacters(self, offset: Vector3): RaycastResult?
	return Workspace:Raycast(self.RootPart.Position, offset, self:GetRaycastParams())
end

function MonsterBody.HasClearPath(self, target: Instance, position: Vector3): boolean
	local origin = self.RootPart.Position
	return Workspace:Raycast(origin, position - origin, self:GetRaycastParams(target)) == nil
end

function MonsterBody.FindTarget(self, tagName: string, reach: number?, filter: ((candidate: Model) -> boolean)?): Model?
	local closestTarget, closestDistance = nil, math.huge
	for _, candidate in CollectionService:GetTagged(tagName) do
		-- Whoever is riding it is out of its reach until they lose their grip, and whoever hides until it finds them.
		if
			candidate == self.Character
			or candidate:GetAttribute("IsClimbing")
			or candidate:GetAttribute("IsHiding")
			or not candidate:IsDescendantOf(Workspace)
		then
			continue
		end
		local torso = findPart(candidate, TORSO_NAMES)
		if not torso or not self:IsInReach(torso.Position, reach or MonsterConfig.Reach) then
			continue
		end
		if filter and not filter(candidate) then
			continue
		end
		local distance = (torso.Position - self.RootPart.Position).Magnitude
		if distance < closestDistance and self:HasClearPath(candidate, torso.Position) then
			closestTarget, closestDistance = candidate, distance
		end
	end
	return closestTarget
end

-- Nothing warns anyone that it is near: no footsteps, and none of what the atmosphere does. It costs speed,
-- and ends with the first thing it does to anyone.
function MonsterBody.SetSilent(self, isSilent: boolean): boolean
	if self.IsSilent == isSilent or (isSilent and not self:TryUse("Silent", MonsterConfig.SilentCooldown)) then
		return false
	end
	self.IsSilent = isSilent
	self.Character:SetAttribute("IsSilent", isSilent or nil)
	self:SetSlow("Silent", if isSilent then MonsterConfig.SilentSpeedMultiplier else nil)
	return true
end

function MonsterBody.StartMove(self): Types.Trove
	self:EndMove()
	self.MoveTrove = self.Trove:Extend()
	return self.MoveTrove
end

function MonsterBody.EndMove(self)
	local moveTrove = self.MoveTrove
	if moveTrove then
		self.MoveTrove = nil
		self.Trove:Remove(moveTrove)
	end
end

function MonsterBody.Rush(self): boolean
	if not self:TryUse("Rush", MonsterConfig.RushDuration + MonsterConfig.RushCooldown) then
		return false
	end
	self.IsRushing = true
	self.IsCrouching = false
	self:RefreshMovement()
	self.Performed:Fire("Rush")
	self.Shook:Fire("Rush")
	local rushTrove = self.Trove:Extend()
	self:KnockOverInPath(rushTrove)
	self.Trove:Add(task.delay(MonsterConfig.RushDuration, function()
		rushTrove:Clean()
		self.IsRushing = false
		self:RefreshMovement()
	end))
	return true
end

-- Whoever is in the way of a rush goes flying, once each.
function MonsterBody.KnockOverInPath(self, rushTrove: Types.Trove)
	local knockedOver: { [Model]: boolean } = {}
	rushTrove:Connect(RunService.Heartbeat, function()
		local target = self:FindTarget(Tags.Victim, MonsterConfig.RushHitReach, function(candidate: Model)
			return not knockedOver[candidate] and not candidate:GetAttribute(HOLD_ATTRIBUTE)
		end)
		if not target or self.RootPart.AssemblyLinearVelocity.Magnitude < MonsterConfig.WalkSpeed then
			return
		end
		knockedOver[target] = true
		self:Damage(target, MonsterConfig.RushDamage, self.RootPart.CFrame.LookVector)
		self:Knock(target, MonsterConfig.RushKnockbackSpeed)
		self.Connected:Fire("Rush", target)
	end)
end

function MonsterBody.Knock(self, target: Model, speed: number, wantedDirection: Vector3?)
	-- The spike they are pinned with holds.
	if Framework.Services.PinService:IsPinned(target) then
		return
	end
	local direction = wantedDirection or self.RootPart.CFrame.LookVector + Vector3.yAxis / 2
	Framework.Modules.Ragdoll.Launch(target, direction * speed, MonsterConfig.KnockbackDuration)
end

function MonsterBody.SetCrouching(self, isCrouching: boolean): boolean
	if not self:CanAct() or self.IsRushing then
		return false
	end
	self.IsCrouching = isCrouching
	self:RefreshMovement()
	return true
end

function MonsterBody.Attach(self, character: Model, mode: string)
	local isSkewer = mode == "Skewer"
	local hand = findPart(self.Character, if isSkewer then LEFT_HAND_NAMES else HAND_NAMES)
	local grip = findPart(character, if mode == "Drag" then FOOT_NAMES else TORSO_NAMES)
	if not hand or not grip then
		return
	end
	Framework.Services.PinService:Free(character)

	local holdTrove = Framework.Trove.new()
	self.Held = {
		Character = character,
		Mode = mode,
		Grip = grip,
		Trove = holdTrove,
	}
	Framework.Modules.CarriedPhysics.Apply(character, COLLISION_GROUPS[mode], holdTrove)

	local handOffset = getGripOffset(hand)
	local carryOffset = if isSkewer
		then CFrame.new(0, -MonsterConfig.SpikeLength * SKEWER_DEPTH, 0) * SKEWER_ROTATION
		else CFrame.new(CARRY_OFFSET.Position * character:GetScale()) * CARRY_OFFSET.Rotation
	local handCFrame = hand.CFrame * handOffset
	local gripCFrame = if mode ~= "Drag"
		then handCFrame * carryOffset
		else (grip.CFrame.Rotation + handCFrame.Position) * getGripOffset(grip):Inverse()
	character:PivotTo(gripCFrame * grip.CFrame:ToObjectSpace(character:GetPivot()))
	if mode ~= "Drag" then
		local weld = holdTrove:Add(Instance.new("Weld"))
		weld.Part0 = hand
		weld.Part1 = grip
		weld.C0 = handOffset * carryOffset
		weld.Parent = hand
	else
		local socket = holdTrove:Add(Instance.new("BallSocketConstraint"))
		socket.Attachment0 = createAttachment(hand, holdTrove)
		socket.Attachment1 = createAttachment(grip, holdTrove)
		socket.Parent = hand
	end

	character:SetAttribute(HOLD_ATTRIBUTE, mode)
	holdTrove:Add(function()
		character:SetAttribute(HOLD_ATTRIBUTE, nil)
	end)
	holdTrove:Connect(character.AncestryChanged, function()
		if not character:IsDescendantOf(Workspace) then
			self:Release()
		end
	end)
	Framework.Modules.Ragdoll.SetOwner(character, self.Owner)
	self:RefreshMovement()
end

-- Picks up whoever is in reach, living before dead. Used while holding someone, it switches
-- between carrying and dragging.
function MonsterBody.Grab(self, mode: string): boolean
	if not HOLD_MODES[mode] or not self:CanAct() then
		return false
	end
	if self.Held then
		if self.Held.Mode == mode then
			return false
		end
		self:Attach(self:Detach(), mode)
		return true
	end

	local ClimbService = Framework.Services.ClimbService
	local target = ClimbService:GetLoosestRider(self.Character)
		or self:FindTarget(Tags.Victim)
		or self:FindTarget(Tags.Corpse)
	if not target or target:GetAttribute(HOLD_ATTRIBUTE) then
		return false
	end
	if not self:TryUse("Grab", MonsterConfig.GrabCooldown) then
		return false
	end
	ClimbService:LetGo(target)
	Framework.Modules.Ragdoll.Enable(target)
	self:Attach(target, mode)
	self.Performed:Fire(mode)
	return self.Held ~= nil
end

-- Picks up one certain person, such as someone it found hiding, whatever the grab cooldown.
function MonsterBody.Take(self, target: Model): boolean
	if self.Held or not self:CanAct() or target:GetAttribute(HOLD_ATTRIBUTE) then
		return false
	end
	Framework.Modules.Ragdoll.Enable(target)
	self:Attach(target, "Carry")
	self.Performed:Fire("Carry")
	return self.Held ~= nil
end

-- Runs whoever is held, or else whoever is in reach, through with the spike. They stay on it.
function MonsterBody.Skewer(self): boolean
	if not self.Spike or not self:CanAct() or (self.Held and self.Held.Mode == "Skewer") then
		return false
	end
	local target = if self.Held
		then self.Held.Character
		else self:FindTarget(Tags.Victim, MonsterConfig.SpikeReach) or self:FindTarget(
			Tags.Corpse,
			MonsterConfig.SpikeReach
		)
	if not target or (not self.Held and target:GetAttribute(HOLD_ATTRIBUTE)) then
		return false
	end
	if not self:TryUse("Grab", MonsterConfig.GrabCooldown) then
		return false
	end
	self:Detach()
	Framework.Modules.Ragdoll.Enable(target)
	self:Attach(target, "Skewer")
	self.Performed:Fire("Skewer")

	-- Going through someone who is already bleeding out must not finish them.
	if target:HasTag(Tags.Victim) and not Framework.Services.BleedOutService:IsDowned(target) then
		Framework.Services.BleedOutService:Damage(target, MonsterConfig.SkewerDamage)
		Framework.Services.BleedOutService:Wound(
			target,
			MonsterConfig.SpikeBleedRate,
			MonsterConfig.SkewerBleedDuration
		)
	end
	Framework.Services.GoreService:Bleed(target, 1, self.RootPart.CFrame.LookVector)
	Framework.Services.GoreService:Fling(target, 2, self.RootPart.CFrame.LookVector)
	self.Connected:Fire("Skewer", target)
	return true
end

-- Fires the spike off, along with whoever is on it. PinService does the rest.
function MonsterBody.Eject(self, direction: Vector3): boolean
	local held = self.Held
	if not held or held.Mode ~= "Skewer" or not self:TryUse("Throw", MonsterConfig.EjectReleaseTime) then
		return false
	end
	self.Performed:Fire("Eject")
	self.Trove:Add(task.delay(MonsterConfig.EjectReleaseTime, function()
		if self.Held ~= held or not self:CanAct() then
			return
		end
		local character = self:Detach()
		self:RemoveSpike()
		self.ReadyTimes.Spike = Workspace:GetServerTimeNow() + Framework.Common.PinConfig.SpikeRegrowTime
		self.Character:SetAttribute("SpikeReadyAt", self.ReadyTimes.Spike)
		Framework.Services.GoreService:Bleed(character, 1, direction)
		Framework.Services.PinService:Shoot(character, self.RootPart.Position, direction.Unit)
	end))
	return true
end

function MonsterBody.Detach(self): Model?
	local held = self.Held
	if not held then
		return nil
	end
	self.Held = nil
	held.Trove:Clean()
	self:RefreshMovement()
	return held.Character
end

function MonsterBody.Release(self, stunDuration: number?): boolean
	local character = self:Detach()
	if not character then
		return false
	end
	Framework.Modules.Ragdoll.SetOwner(character, nil)
	Framework.Modules.Ragdoll.EnableFor(character, stunDuration or 0.5)
	return true
end

-- Kills whoever was thrown when they come down. Hitting a wall or a ceiling on the way does not count.
function MonsterBody.WatchLanding(self, character: Model)
	local torso = findPart(character, TORSO_NAMES)
	if not torso then
		return
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character, self.Character }
	raycastParams.RespectCanCollide = true

	local previousVelocity = torso.AssemblyLinearVelocity
	local startTime = Workspace:GetServerTimeNow()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local airTime = Workspace:GetServerTimeNow() - startTime
		if
			not torso:IsDescendantOf(Workspace)
			or character:GetAttribute(HOLD_ATTRIBUTE) ~= nil
			or airTime > MonsterConfig.ThrowMaxAirTime
		then
			connection:Disconnect()
			return
		end

		local velocity = torso.AssemblyLinearVelocity
		local isStopped = velocity.Y - previousVelocity.Y > LANDING_SPEED_LOSS
			or velocity.Magnitude < LANDING_REST_SPEED
		local impactDirection = previousVelocity * Vector3.new(1, 0, 1) / MonsterConfig.ThrowLift
		previousVelocity = velocity
		if
			airTime < LANDING_GRACE
			or not isStopped
			or not Workspace:Raycast(torso.Position, Vector3.new(0, -LANDING_HEIGHT, 0), raycastParams)
		then
			return
		end
		connection:Disconnect()
		self:Splatter(character, impactDirection)
		self.Connected:Fire("ThrowImpact", character)
	end)
end

function MonsterBody.Splatter(self, character: Model, direction: Vector3?)
	local GoreService = Framework.Services.GoreService
	local humanoid = getHumanoid(character)
	if humanoid then
		humanoid.Health = 0
	end
	GoreService:Bleed(character, 1, direction)
	GoreService:BurstTorso(character)
	GoreService:DismemberRandom(
		character,
		Framework.Common.GoreConfig.LimbsLostOnDeath,
		if self.Held and self.Held.Character == character then self.Held.Grip else nil
	)
end

function MonsterBody.Throw(self, direction: Vector3): boolean
	local held = self.Held
	if held and held.Mode == "Skewer" then
		return self:Eject(direction)
	end
	if not held or not self:TryUse("Throw", MonsterConfig.ThrowReleaseTime) then
		return false
	end
	self.Performed:Fire("Throw")
	self.Trove:Add(task.delay(MonsterConfig.ThrowReleaseTime, function()
		-- They may have been let go, or have a kill under way, by now.
		if self.Held and self.Held.Character == held.Character and self:CanAct() then
			self:LetFly(direction)
		end
	end))
	return true
end

function MonsterBody.LetFly(self, direction: Vector3)
	local character = self:Detach()
	local velocity = direction.Unit * Vector3.new(1, 0, 1) * MonsterConfig.ThrowSpeed
		+ Vector3.new(0, MonsterConfig.ThrowLift, 0)
	Framework.Modules.Ragdoll.Launch(character, velocity, MonsterConfig.ThrowMaxAirTime)
	self:WatchLanding(character)
	self.Connected:Fire("Throw", character)
end

-- Whips a tendril at whoever is closest to the aim and reels them into its hand. With nobody there, it
-- grabs whatever the aim is on and hauls itself to it.
function MonsterBody.Grapple(self, direction: Vector3): boolean
	local hand = findPart(self.Character, HAND_NAMES)
	if self.Held or not hand or not self:CanAct() then
		return false
	end
	local range = MonsterConfig.GrappleRange
	local target = self:FindAimedTarget(direction, range)
	local surface = if target then nil else self:RaycastPastCharacters(direction * range)
	if not target and not surface then
		return false
	end
	if not self:TryUse("Grapple", MonsterConfig.GrappleCooldown) then
		return false
	end
	self.Performed:Fire("Grapple")
	local MonsterGrapple = Framework.Modules.MonsterGrapple
	local moveTrove = self:StartMove()
	moveTrove:Add(task.delay(MonsterConfig.GrappleWindup, function()
		if surface then
			self.Performed:Fire("GrappleSurface")
			MonsterGrapple.PullTo(hand, getGripOffset(hand), self.RootPart, surface.Position, moveTrove, function()
				self:EndMove()
			end)
			return
		end
		local torso = if target then findPart(target, TORSO_NAMES) else nil
		if not target or not torso or target:GetAttribute(HOLD_ATTRIBUTE) then
			self:EndMove()
			return
		end
		Framework.Services.PinService:Free(target)
		Framework.Modules.Ragdoll.EnableFor(target, MonsterConfig.GrappleMaxPullTime + 1)
		Framework.Modules.Ragdoll.SetOwner(target, nil)
		Framework.Services.GoreService:Bleed(target, 0.3, -direction)
		self.Connected:Fire("Grapple", target)
		MonsterGrapple.PullTarget(hand, getGripOffset(hand), torso, moveTrove, function(hasArrived: boolean)
			self:EndMove()
			if hasArrived and self:CanAct() and not self.Held and not target:GetAttribute(HOLD_ATTRIBUTE) then
				self:Attach(target, "Carry")
				self.Performed:Fire("Carry")
			end
		end)
	end))
	return true
end

function MonsterBody.FindAimedTarget(self, direction: Vector3, range: number): Model?
	local bestTarget, bestDot = nil, math.cos(math.rad(MonsterConfig.GrappleAimAngle))
	for _, candidate in CollectionService:GetTagged(Tags.Victim) do
		local torso = findPart(candidate, TORSO_NAMES)
		if
			not torso
			or not candidate:IsDescendantOf(Workspace)
			or candidate:GetAttribute(HOLD_ATTRIBUTE)
			or candidate:GetAttribute("IsHiding")
		then
			continue
		end
		local offset = torso.Position - self.RootPart.Position
		local dot = if offset.Magnitude > 0.1 then offset.Unit:Dot(direction.Unit) else 0
		if offset.Magnitude <= range and dot > bestDot and self:HasClearPath(candidate, torso.Position) then
			bestTarget, bestDot = candidate, dot
		end
	end
	return bestTarget
end

-- Leaps, then comes down fists first. Everyone near the landing is thrown.
function MonsterBody.Slam(self): boolean
	if self.Held or not self:TryUse("Slam", MonsterConfig.SlamCooldown) then
		return false
	end
	self.Performed:Fire("Slam")
	self.Character:SetAttribute("IsSlamming", true)
	local moveTrove = self:StartMove()
	moveTrove:Add(function()
		self.Character:SetAttribute("IsSlamming", nil)
	end)
	local attachment = moveTrove:Add(Instance.new("Attachment"))
	attachment.Parent = self.RootPart
	local push = moveTrove:Add(Instance.new("LinearVelocity"))
	push.Attachment0 = attachment
	push.MaxForce = math.huge
	push.Parent = self.RootPart

	local forward = self.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1) * MonsterConfig.SlamForwardSpeed
	push.VectorVelocity = forward + Vector3.yAxis * MonsterConfig.SlamLeapSpeed
	local startTime = os.clock()
	moveTrove:Connect(RunService.Heartbeat, function()
		local elapsedTime = os.clock() - startTime
		if elapsedTime < MonsterConfig.SlamLeapTime then
			return
		end
		push.VectorVelocity = forward - Vector3.yAxis * MonsterConfig.SlamDiveSpeed
		local ground = self:RaycastPastCharacters(Vector3.new(0, -self.RootPart.Size.Y * SLAM_LANDING_REACH, 0))
		if ground then
			self:EndMove()
			self:LandSlam(ground)
		elseif elapsedTime > MonsterConfig.SlamMaxTime then
			self:EndMove()
		end
	end)
	return true
end

function MonsterBody.LandSlam(self, ground: RaycastResult)
	self.Performed:Fire("SlamLand")
	self.Shook:Fire("Slam")
	local radius = MonsterConfig.SlamRadius
	Framework.Modules.GroundBurst.Play(ground, radius, self:GetRaycastParams())
	for _, tagName in { Tags.Victim, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			local torso = findPart(character, TORSO_NAMES)
			if
				not torso
				or not character:IsDescendantOf(Workspace)
				or character:GetAttribute(HOLD_ATTRIBUTE)
				or character:GetAttribute("IsHiding")
			then
				continue
			end
			local offset = torso.Position - ground.Position
			if offset.Magnitude > radius or not self:HasClearPath(character, torso.Position) then
				continue
			end
			local strength = 1 - offset.Magnitude / radius * 0.6
			local flatOffset = offset * Vector3.new(1, 0, 1)
			local away = if flatOffset.Magnitude > 0.1 then flatOffset.Unit else self.RootPart.CFrame.LookVector
			self:Damage(character, MonsterConfig.SlamDamage * strength, away)
			self:Knock(character, MonsterConfig.SlamKnockbackSpeed * strength, away + Vector3.yAxis)
			self.Connected:Fire("Slam", character)
		end
	end
end

-- Swings whoever is held into everyone in front.
function MonsterBody.Club(self): boolean
	local held = self.Held
	if not held or held.Mode == "Skewer" or not self:TryUse("Attack", MonsterConfig.ClubCooldown) then
		return false
	end
	self.Performed:Fire("Club")
	self.Trove:Add(task.delay(MonsterConfig.ClubHitTime, function()
		if self.Held ~= held or not self:CanAct() then
			return
		end
		local hitCount = 0
		local side = self.RootPart.CFrame.LookVector - self.RootPart.CFrame.RightVector
		for _, tagName in { Tags.Victim, Tags.Corpse } do
			for _, target in CollectionService:GetTagged(tagName) do
				local torso = findPart(target, TORSO_NAMES)
				if
					target == held.Character
					or not torso
					or not target:IsDescendantOf(Workspace)
					or target:GetAttribute("IsHiding")
					or not self:IsInReach(torso.Position, MonsterConfig.ClubReach)
					or not self:HasClearPath(target, torso.Position)
				then
					continue
				end
				hitCount += 1
				self:Damage(target, MonsterConfig.ClubDamage, side)
				self:Knock(target, MonsterConfig.ClubKnockbackSpeed, side + Vector3.yAxis / 2)
				self.Connected:Fire("Club", target)
			end
		end
		if hitCount > 0 then
			self:Damage(held.Character, MonsterConfig.ClubSelfDamage, side)
		end
	end))
	return true
end

function MonsterBody.Damage(self, character: Model, amount: number, direction: Vector3?)
	local Services = Framework.Services
	if Services.BleedOutService:Damage(character, amount) then
		self:Splatter(character, direction)
	else
		Services.GoreService:Bleed(character, math.clamp(amount / 60, 0.1, 1), direction)
	end
end

-- Tears a limb off whoever is being held. They go on bleeding from it, until only the head is left to take.
function MonsterBody.Rip(self): boolean
	local held = self.Held
	if not held or not self:TryUse("Rip", MonsterConfig.AttackCooldown) then
		return false
	end
	local character = held.Character
	local GoreService = Framework.Services.GoreService
	GoreService:Bleed(character, 1)
	-- The limb in the monster's hand stays on, or the rest would drop.
	local lostCount, piece = GoreService:DismemberRandom(character, 1, held.Grip)
	if lostCount == 0 then
		piece = self:ApplyKillEffect(character, "Head")
	else
		Framework.Services.BleedOutService:LoseLimb(character)
	end
	if piece then
		self:HoldPiece(piece, MonsterConfig.RipHoldDuration)
	end
	self.Performed:Fire("Rip")
	return true
end

function MonsterBody.ToggleSpike(self): boolean
	if not self:TryUse("Spike", MonsterConfig.SpikeCooldown) then
		return false
	end
	if self.Spike then
		-- Whoever was on it ends up in the other hand.
		if self.Held and self.Held.Mode == "Skewer" then
			self:Attach(self:Detach(), "Carry")
		end
		self:RemoveSpike()
	else
		local newSpike = Framework.Modules.HandSpike.Grow(self.Character)
		if not newSpike then
			return false
		end
		self.Spike = self.Trove:Add(newSpike)
	end
	self.Character:SetAttribute("HasSpike", self.Spike ~= nil or nil)
	self.Performed:Fire(if self.Spike then "SpikeOut" else "SpikeIn")
	return true
end

function MonsterBody.RemoveSpike(self)
	local spike = self.Spike
	if spike then
		self.Spike = nil
		self.Trove:Remove(spike)
		self.Character:SetAttribute("HasSpike", nil)
	end
end

function MonsterBody.Stab(self): boolean
	if not self:TryUse("Attack", MonsterConfig.AttackCooldown) then
		return false
	end
	self.Performed:Fire("SpikeAttack")
	local target = if self.Held then self.Held.Character else self:FindTarget(Tags.Victim, MonsterConfig.SpikeReach)
	if target then
		self:Damage(target, MonsterConfig.SpikeDamage, self.RootPart.CFrame.LookVector)
		Framework.Services.BleedOutService:Wound(target, MonsterConfig.SpikeBleedRate, MonsterConfig.SpikeBleedDuration)
		if not self.Held then
			self:Knock(target, MonsterConfig.SpikeKnockbackSpeed)
		end
		self.Connected:Fire("SpikeAttack", target)
	end
	return true
end

function MonsterBody.Attack(self): boolean
	if self.Held and (self.Held.Mode == "Skewer" or not self.Spike) then
		return self:Club()
	end
	if self.Spike then
		return self:Stab()
	end
	if not self:TryUse("Attack", MonsterConfig.AttackCooldown) then
		return false
	end
	self.Performed:Fire("Attack")
	-- With nobody alive in reach, it hits the dead.
	local target = self:FindTarget(Tags.Victim) or self:FindTarget(Tags.Corpse)
	if target then
		self:Damage(target, MonsterConfig.AttackDamage, self.RootPart.CFrame.LookVector)
		self:Knock(target, MonsterConfig.KnockbackSpeed)
		self.Connected:Fire("Attack", target)
	end
	return true
end

-- Pulls whoever is held apart between both hands. Letting go of them ends it too, and then they live.
function MonsterBody.Stretch(self, character: Model): Types.Trove?
	local arm = findPart(self.Character, LEFT_HAND_NAMES)
	local held = self.Held
	if not arm or not held then
		return nil
	end
	local stretch = Framework.Modules.BodyStretch.Start(character, arm, getGripOffset(arm))
	return if stretch then held.Trove:Add(stretch) else nil
end

function MonsterBody.Snap(self, character: Model, stretch: Types.Trove)
	local humanoid = getHumanoid(character)
	if humanoid then
		humanoid.Health = 0
	end
	if self.Held then
		self.Held.Trove:Remove(stretch)
	end
end

-- Hangs a torn off piece from the end of the left arm, so it swings as the monster moves.
function MonsterBody.HoldPiece(self, piece: BasePart, duration: number)
	local arm = findPart(self.Character, LEFT_HAND_NAMES)
	if not arm then
		return
	end
	local pieceTrove = self.Trove:Add(Framework.Trove.new())
	local armOffset = getGripOffset(arm)
	local pieceOffset = CFrame.new(0, piece.Size.Y / 2, 0)
	local limb = piece.Parent :: Instance
	for _, descendant in limb:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			descendant.CanCollide = false
			pieceTrove:Add(function()
				descendant.CanCollide = true
			end)
		end
	end

	piece.AssemblyLinearVelocity = Vector3.zero
	piece.CFrame = CFrame.new((arm.CFrame * armOffset).Position) * pieceOffset:Inverse()
	local armAttachment = pieceTrove:Add(Instance.new("Attachment"))
	armAttachment.CFrame = armOffset
	armAttachment.Parent = arm
	local pieceAttachment = pieceTrove:Add(Instance.new("Attachment"))
	pieceAttachment.CFrame = pieceOffset
	pieceAttachment.Parent = piece
	local socket = pieceTrove:Add(Instance.new("BallSocketConstraint"))
	socket.Attachment0 = armAttachment
	socket.Attachment1 = pieceAttachment
	socket.Parent = piece

	Framework.Modules.Ragdoll.SetOwner(limb :: Model, self.Owner)
	pieceTrove:Add(function()
		Framework.Modules.Ragdoll.SetOwner(limb :: Model, nil)
	end)
	task.delay(duration, function()
		self.Trove:Remove(pieceTrove)
	end)
end

-- Returns the piece that came off, if one did.
function MonsterBody.ApplyKillEffect(_self, character: Model, effectName: string): BasePart?
	local GoreService = Framework.Services.GoreService
	local humanoid = getHumanoid(character)
	if humanoid then
		humanoid.Health = 0
	end
	if LIMB_EFFECTS[effectName] then
		local _, piece = GoreService:Dismember(character, effectName)
		return piece
	elseif effectName == "CrushHead" then
		GoreService:CrushHead(character)
	elseif effectName == "Torso" then
		GoreService:BurstTorso(character)
	elseif effectName == "Halve" then
		GoreService:Halve(character)
	end
	return nil
end

function MonsterBody.PickKill(self, from: string, character: Model): string?
	local hasHead = character:FindFirstChild("Head") ~= nil and not character:GetAttribute("IsHeadCrushed")
	local killNames, lastKillFits = {}, false
	for killName, kill in KillConfig.Kills do
		if kill.From ~= from or kill.IsSpike ~= (self.Spike ~= nil) then
			continue
		end
		local needsHead, needsTorso, isStretch = false, false, false
		for _, hit in kill.Hits do
			needsHead = needsHead or hit.Effect == "Head" or hit.Effect == "CrushHead"
			isStretch = isStretch or hit.Effect == "Stretch"
			needsTorso = needsTorso or hit.Effect == "Torso" or hit.Effect == "Halve"
		end
		if
			(needsHead and not hasHead)
			or (needsTorso and character:GetAttribute("IsTorsoBurst"))
			or (isStretch and not Framework.Modules.BodyStretch.CanStretch(character))
		then
			continue
		end
		if killName == self.LastKillName then
			lastKillFits = true
		else
			table.insert(killNames, killName)
		end
	end
	if #killNames == 0 then
		return if lastKillFits then self.LastKillName else nil
	end
	return killNames[math.random(#killNames)]
end

function MonsterBody.RunKill(self, killName: string, character: Model)
	local kill = KillConfig.Kills[killName]
	local isHeld = self.Held ~= nil
	local elapsedTime = 0
	local stretch: Types.Trove? = nil

	local function canContinue(): boolean
		return self.Humanoid.Health > 0
			and not self.IsStunned
			and character:IsDescendantOf(Workspace)
			and (not isHeld or (self.Held ~= nil and self.Held.Character == character))
	end

	for _, hit in kill.Hits do
		task.wait(hit.Time - elapsedTime)
		elapsedTime = hit.Time
		if not canContinue() then
			break
		end
		if hit.Effect ~= "None" and hit.Effect ~= "Stretch" then
			local spray = SPRAYS[hit.Spray]
			local direction = if spray then self.RootPart.CFrame:VectorToWorldSpace(spray) else nil
			local amount = hit.Amount or if hit.Effect == "Blood" then BLOOD_BEAT_AMOUNT else 1
			Framework.Services.GoreService:Bleed(character, amount, direction, hit.From)
			if hit.Chunks then
				Framework.Services.GoreService:Fling(character, hit.Chunks, direction or Vector3.yAxis, hit.From)
			end
		end
		local piece = nil
		if hit.Effect == "Stretch" then
			stretch = self:Stretch(character)
		else
			if stretch then
				self:Snap(character, stretch)
				stretch = nil
			end
			piece = self:ApplyKillEffect(character, hit.Effect)
		end
		self.Connected:Fire(killName, character)
		if piece and hit.HeldUntil then
			self:HoldPiece(piece, hit.HeldUntil - hit.Time)
		end
	end
	if canContinue() then
		task.wait(kill.Duration - elapsedTime)
	end

	character:SetAttribute(KILL_ATTRIBUTE, nil)
	self.IsKilling = false
	self:RefreshMovement()
	if isHeld then
		self:Release()
	end
end

-- Runs a kill from KillConfig on whoever is held, or else on whoever is downed in reach.
-- Without a name it picks one.
function MonsterBody.Kill(self, wantedKillName: string?): boolean
	if not self:CanAct() then
		return false
	end
	local from = if self.Held then "Held" else "Downed"
	local character = if self.Held
		then self.Held.Character
		else self:FindTarget(Tags.Victim, nil, function(candidate: Model)
			return Framework.Services.BleedOutService:IsDowned(candidate) and not candidate:GetAttribute(HOLD_ATTRIBUTE)
		end)
	if not character or character:GetAttribute(KILL_ATTRIBUTE) then
		return false
	end

	local killName = wantedKillName or self:PickKill(from, character)
	local kill = if killName then KillConfig.Kills[killName] else nil
	if not kill or kill.From ~= from or kill.IsSpike ~= (self.Spike ~= nil) then
		return false
	end
	if not self:TryUse("Kill", kill.Duration + KillConfig.Cooldown) then
		return false
	end
	if self.Held and self.Held.Mode ~= "Carry" then
		self:Attach(self:Detach(), "Carry")
	end

	self.LastKillName = killName
	self.IsKilling = true
	self:RefreshMovement()
	character:SetAttribute(KILL_ATTRIBUTE, true)
	self.Performed:Fire(killName)
	self.KillTarget = character
	self.KillThread = task.spawn(function()
		self:RunKill(killName, character)
		self.KillThread = nil
	end)
	return true
end

function MonsterBody.Destroy(self)
	if self.IsDestroyed then
		return
	end
	if self.KillThread then
		task.cancel(self.KillThread)
		self.KillTarget:SetAttribute(KILL_ATTRIBUTE, nil)
	end
	self:Release()
	self.IsDestroyed = true
	self.Performed:Destroy()
	self.Connected:Destroy()
	self.Shook:Destroy()
	self.Trove:Clean()
end

return MonsterBody
