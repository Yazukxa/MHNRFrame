local AnimationClipProvider = game:GetService("AnimationClipProvider")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local AnimationHandler = Framework.Shared.AnimationHandler
local MonsterAnimationConfig = Framework.Common.MonsterAnimationConfig
local Tags = Framework.Common.Tags

-- The rig's own animations come first. MonsterDefaults fills in for the ones it does not have.
local CLIP_FOLDER_NAMES = { "MonsterClips", "MonsterDefaults" }
local MONSTER_PREFIX = "Monster"
local DEFAULT_ANIMATE_TIMEOUT = 5
local MIN_MOVING_SPEED = 0.5
local MIN_PLAYBACK_CHANGE = 0.1
-- These play once. The rest repeat for as long as the monster keeps doing it.
local ONE_SHOTS = { Jump = true, Landing = true }
local AIRBORNE_STATES = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
}

-- Plays this player's movement, as the monster or as a survivor. Roblox shows it to everyone else.
local MonsterAnimationController = {}

local animations: { [string]: Animation } = {}

local function getClips(): { [string]: AnimationClip }
	local clips: { [string]: AnimationClip } = {}
	if not RunService:IsStudio() then
		return clips
	end
	for _, folderName in CLIP_FOLDER_NAMES do
		local folder = Framework.Assets.Animations:FindFirstChild(folderName)
		if not folder then
			continue
		end
		for _, clip in folder:GetChildren() do
			if clip:IsA("AnimationClip") and not clips[clip.Name] then
				clips[clip.Name] = clip
			end
		end
	end
	return clips
end

local function getAnimationId(animationName: string, assetId: number, clips: { [string]: AnimationClip }): string?
	if assetId ~= 0 then
		return `rbxassetid://{assetId}`
	end
	local clip = clips[animationName]
	if clip then
		return AnimationClipProvider:RegisterAnimationClip(clip) :: any
	end
	return nil
end

local function loadAnimations()
	local clips = getClips()
	local assetIds: { [string]: number } = table.clone(MonsterAnimationConfig.AssetIds) :: any
	for clipName in clips do
		assetIds[clipName] = assetIds[clipName] or 0
	end
	for animationName, assetId in assetIds do
		local animationId = getAnimationId(animationName, assetId, clips)
		if not animationId then
			warn(`The monster's {animationName} animation has no asset id in MonsterAnimationConfig`)
			continue
		end
		local animation = Instance.new("Animation")
		animation.Name = animationName
		animation.AnimationId = animationId
		animations[animationName] = animation
	end
end

-- The monster has its own version of some animations, and shares the survivors' for the rest.
local function findAnimation(animationName: string, isMonster: boolean): Animation?
	return (if isMonster then animations[MONSTER_PREFIX .. animationName] else nil) or animations[animationName]
end

-- It creeps while it is silent.
local function getSilentName(animationName: string): string
	if animationName ~= "Walk" and animationName ~= "Idle" then
		return animationName
	end
	local silentName = `Silent{animationName}`
	return if findAnimation(silentName, true) then silentName else `Crouch{animationName}`
end

-- Roblox's own movement would play at the same time.
local function stopDefaultAnimations(character: Model, humanoid: Humanoid)
	local defaultAnimate = character:WaitForChild("Animate", DEFAULT_ANIMATE_TIMEOUT)
	if defaultAnimate and defaultAnimate:IsA("LocalScript") then
		defaultAnimate.Enabled = false
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
end

local function animate(character: Model, trove: Types.Trove, isMonster: boolean)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart
	local currentName: string? = nil
	local currentHoldName: string? = nil
	local currentTrack: AnimationTrack? = nil
	local landedAt = 0

	if isMonster then
		-- The server swapped the character, and the camera does not follow that by itself.
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraSubject = humanoid
		end
	else
		stopDefaultAnimations(character, humanoid)
	end

	local function play(animationName: string)
		local previousAnimation = if currentName then findAnimation(currentName, isMonster) else nil
		if previousAnimation then
			AnimationHandler.Stop(character, previousAnimation, MonsterAnimationConfig.FadeTime)
		end
		currentName = animationName
		currentTrack = nil
		local animation = findAnimation(animationName, isMonster)
		if animation then
			currentTrack = AnimationHandler.Play(character, animation, {
				Looped = not ONE_SHOTS[animationName],
				FadeTime = MonsterAnimationConfig.FadeTime,
				Priority = Enum.AnimationPriority.Movement,
			})
		end
	end

	-- Steps keep up with the ground, so feet do not slide.
	local function matchSpeed(speed: number)
		if not currentName then
			return
		end
		local groundSpeeds = MonsterAnimationConfig.GroundSpeeds
		local groundSpeed = (if isMonster then groundSpeeds[MONSTER_PREFIX .. currentName] else nil)
			or groundSpeeds[currentName]
		if not groundSpeed or not currentTrack then
			return
		end
		local limits = MonsterAnimationConfig.PlaybackLimits
		local playbackSpeed = math.clamp(speed / (groundSpeed * character:GetScale()), limits.Min, limits.Max)
		-- Every change is sent to the other players, so small ones are left out.
		if math.abs(currentTrack.Speed - playbackSpeed) > MIN_PLAYBACK_CHANGE then
			currentTrack:AdjustSpeed(playbackSpeed)
		end
	end

	-- Only moves the arm that is holding someone, over whatever the rest of the body is doing.
	local function setHold(holdName: string?)
		if holdName == currentHoldName then
			return
		end
		local previousAnimation = if currentHoldName then animations[currentHoldName] else nil
		if previousAnimation then
			AnimationHandler.Stop(character, previousAnimation, MonsterAnimationConfig.FadeTime)
		end
		currentHoldName = holdName
		local animation = if holdName then animations[holdName] else nil
		if animation then
			AnimationHandler.Play(character, animation, {
				Looped = true,
				FadeTime = MonsterAnimationConfig.FadeTime,
				Priority = Enum.AnimationPriority.Action,
			})
		end
	end

	trove:Connect(humanoid.StateChanged, function(_, newState: Enum.HumanoidStateType)
		if newState == Enum.HumanoidStateType.Landed then
			landedAt = os.clock()
		end
	end)
	trove:Connect(RunService.Heartbeat, function()
		if humanoid.Health <= 0 then
			AnimationHandler.StopAll(character)
			currentName = nil
			currentHoldName = nil
			return
		end
		local velocity = rootPart.AssemblyLinearVelocity
		local speed = (velocity * Vector3.new(1, 0, 1)).Magnitude
		local isMoving = humanoid.MoveDirection.Magnitude > 0 and speed > MIN_MOVING_SPEED
		local holdMode = character:GetAttribute("HoldMode")
		local animationName = Framework.Modules.MonsterAnimationPicker.Pick({
			IsAirborne = AIRBORNE_STATES[humanoid:GetState()] == true,
			IsRising = velocity.Y > 0,
			IsLanding = os.clock() - landedAt < MonsterAnimationConfig.LandingDuration,
			IsMoving = isMoving,
			IsRunning = character:GetAttribute("IsRushing") == true or character:GetAttribute("IsRunning") == true,
			IsCrouching = character:GetAttribute("IsCrouching") == true,
			IsDragging = holdMode == "Drag",
		})
		if character:GetAttribute("IsSilent") then
			animationName = getSilentName(animationName)
		end
		if animationName ~= currentName then
			play(animationName)
		end
		matchSpeed(speed)
		setHold(
			if character:GetAttribute("IsSlamming")
				then "SlamDive"
				elseif holdMode == "Carry" then "CarryHold"
				elseif holdMode == "Skewer" then "SkewerHold"
				elseif holdMode == "Drag" and not isMoving then "DragHold"
				else nil
		)
	end)
end

local function onActionPerformed(actionName: string)
	local character = Players.LocalPlayer.Character
	local animation = findAnimation(actionName, true)
	if character and animation and character:HasTag(Tags.Monster) then
		AnimationHandler.Play(character, animation, {
			Looped = false,
			FadeTime = MonsterAnimationConfig.FadeTime,
			Priority = Enum.AnimationPriority.Action2,
		})
	end
end

function MonsterAnimationController:Start()
	loadAnimations()
	Framework.Server.MonsterService.ActionPerformed:Connect(onActionPerformed)
	Framework.OnCharacterAdded(function(character: Model, _, trove: Types.Trove)
		-- The tag that says what they are can arrive a moment after the character does.
		local hasStarted = false
		local function start(isMonster: boolean)
			local humanoid = character:WaitForChild("Humanoid") :: Humanoid
			if hasStarted or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
				return
			end
			hasStarted = true
			animate(character, trove, isMonster)
		end
		for tagName, isMonster in { [Tags.Monster] = true, [Tags.Victim] = false } do
			trove:Connect(CollectionService:GetInstanceAddedSignal(tagName), function(instance: Instance)
				if instance == character then
					start(isMonster)
				end
			end)
			if character:HasTag(tagName) then
				start(isMonster)
			end
		end
	end)
end

return MonsterAnimationController
