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
local COLLISION_GROUPS = { Carry = "MonsterHeld", Drag = "MonsterDragged" }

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

local function setHeldPhysics(character: Model, groupName: string, trove: Types.Trove)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			local previousGroup, wasMassless = descendant.CollisionGroup, descendant.Massless
			descendant.CollisionGroup = groupName
			descendant.Massless = true
			trove:Add(function()
				descendant.CollisionGroup = previousGroup
				descendant.Massless = wasMassless
			end)
		end
	end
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
function MonsterBody.Stun(self, duration: number): boolean
	local now = Workspace:GetServerTimeNow()
	if self.IsDestroyed or self.Humanoid.Health <= 0 or now + duration <= (self.StunEndsAt or 0) then
		return false
	end
	self.StunEndsAt = now + duration
	self.StunId += 1
	local stunId = self.StunId
	self.IsStunned = true
	self.IsRushing = false
	self:Release()
	self:RefreshMovement()
	self.Performed:Fire("Stunned")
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

function MonsterBody.HasClearPath(self, target: Instance, position: Vector3): boolean
	local ignoredInstances: { Instance } = { self.Character, target }
	for _, tagName in { Tags.Victim, Tags.Corpse } do
		for _, character in CollectionService:GetTagged(tagName) do
			table.insert(ignoredInstances, character)
		end
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = ignoredInstances
	raycastParams.RespectCanCollide = true
	local origin = self.RootPart.Position
	return Workspace:Raycast(origin, position - origin, raycastParams) == nil
end

function MonsterBody.FindTarget(self, tagName: string, reach: number?, filter: ((candidate: Model) -> boolean)?): Model?
	local closestTarget, closestDistance = nil, math.huge
	for _, candidate in CollectionService:GetTagged(tagName) do
		if candidate == self.Character or not candidate:IsDescendantOf(Workspace) then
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

function MonsterBody.Knock(self, target: Model, speed: number)
	local direction = self.RootPart.CFrame.LookVector + Vector3.yAxis / 2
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
	local hand = findPart(self.Character, HAND_NAMES)
	local grip = findPart(character, if mode == "Carry" then TORSO_NAMES else FOOT_NAMES)
	if not hand or not grip then
		return
	end

	local holdTrove = Framework.Trove.new()
	self.Held = {
		Character = character,
		Mode = mode,
		Grip = grip,
		Trove = holdTrove,
	}
	setHeldPhysics(character, COLLISION_GROUPS[mode], holdTrove)

	local handOffset = getGripOffset(hand)
	local carryOffset = CFrame.new(CARRY_OFFSET.Position * character:GetScale()) * CARRY_OFFSET.Rotation
	local handCFrame = hand.CFrame * handOffset
	local gripCFrame = if mode == "Carry"
		then handCFrame * carryOffset
		else (grip.CFrame.Rotation + handCFrame.Position) * getGripOffset(grip):Inverse()
	character:PivotTo(gripCFrame * grip.CFrame:ToObjectSpace(character:GetPivot()))
	if mode == "Carry" then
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

	local target = self:FindTarget(Tags.Victim) or self:FindTarget(Tags.Corpse)
	if not target or target:GetAttribute(HOLD_ATTRIBUTE) then
		return false
	end
	if not self:TryUse("Grab", MonsterConfig.GrabCooldown) then
		return false
	end
	Framework.Modules.Ragdoll.Enable(target)
	self:Attach(target, mode)
	self.Performed:Fire(mode)
	return self.Held ~= nil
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
	local spike = self.Spike
	if spike then
		self.Spike = nil
		self.Trove:Remove(spike)
	else
		local newSpike = Framework.Modules.HandSpike.Grow(self.Character)
		if not newSpike then
			return false
		end
		self.Spike = self.Trove:Add(newSpike)
	end
	self.Character:SetAttribute("HasSpike", self.Spike ~= nil)
	self.Performed:Fire(if self.Spike then "SpikeOut" else "SpikeIn")
	return true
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
	if self.Spike then
		return self:Stab()
	end
	if self.Held or not self:TryUse("Attack", MonsterConfig.AttackCooldown) then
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
	if self.Held then
		self:Grab("Carry")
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
