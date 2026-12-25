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

local CLIPS_NAME = "MonsterClips"
local MIN_MOVING_SPEED = 0.5
-- These play once. The rest repeat for as long as the monster keeps doing it.
local ONE_SHOTS = { Jump = true, Landing = true }
local AIRBORNE_STATES = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
}

-- Plays the monster's movement on its own player's client, which Roblox shows to everyone else.
local MonsterAnimationController = {}

local animations: { [string]: Animation } = {}

local function getAnimationId(animationName: string, assetId: number, clips: Instance?): string?
	if assetId ~= 0 then
		return `rbxassetid://{assetId}`
	end
	local clip = if clips then clips:FindFirstChild(animationName) else nil
	if clip and clip:IsA("AnimationClip") then
		return AnimationClipProvider:RegisterAnimationClip(clip) :: any
	end
	return nil
end

local function loadAnimations()
	local clips = Framework.Assets.Animations:FindFirstChild(CLIPS_NAME)
	local assetIds: { [string]: number } = table.clone(MonsterAnimationConfig.AssetIds) :: any
	if clips then
		for _, clip in clips:GetChildren() do
			assetIds[clip.Name] = assetIds[clip.Name] or 0
		end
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

local function animate(character: Model, trove: Types.Trove)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart
	local currentName: string? = nil
	local landedAt = 0

	-- The server swapped the character, and the camera does not follow that by itself.
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraSubject = humanoid
	end

	local function play(animationName: string)
		local previousAnimation = if currentName then animations[currentName] else nil
		if previousAnimation then
			AnimationHandler.Stop(character, previousAnimation, MonsterAnimationConfig.FadeTime)
		end
		currentName = animationName
		local animation = animations[animationName]
		if animation then
			AnimationHandler.Play(character, animation, {
				Looped = not ONE_SHOTS[animationName],
				FadeTime = MonsterAnimationConfig.FadeTime,
				Priority = Enum.AnimationPriority.Movement,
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
			return
		end
		local velocity = rootPart.AssemblyLinearVelocity
		local speed = (velocity * Vector3.new(1, 0, 1)).Magnitude
		local animationName = Framework.Modules.MonsterAnimationPicker.Pick({
			IsAirborne = AIRBORNE_STATES[humanoid:GetState()] == true,
			IsRising = velocity.Y > 0,
			IsLanding = os.clock() - landedAt < MonsterAnimationConfig.LandingDuration,
			IsMoving = humanoid.MoveDirection.Magnitude > 0 and speed > MIN_MOVING_SPEED,
			IsRushing = character:GetAttribute("IsRushing") == true,
			IsCrouching = character:GetAttribute("IsCrouching") == true,
			IsDragging = character:GetAttribute("HoldMode") == "Drag",
		})
		if animationName ~= currentName then
			play(animationName)
		end
	end)
end

local function onActionPerformed(actionName: string)
	local character = Players.LocalPlayer.Character
	local animation = animations[actionName]
	if character and animation and character:HasTag(Tags.Monster) then
		AnimationHandler.Play(character, animation, {
			Looped = false,
			FadeTime = MonsterAnimationConfig.FadeTime,
			Priority = Enum.AnimationPriority.Action,
		})
	end
end

function MonsterAnimationController:Start()
	loadAnimations()
	Framework.Server.MonsterService.ActionPerformed:Connect(onActionPerformed)
	Framework.OnCharacterAdded(function(character: Model, _, trove: Types.Trove)
		if character:HasTag(Tags.Monster) then
			animate(character, trove)
			return
		end
		-- The tag can arrive a moment after the character does.
		local hasStarted = false
		trove:Connect(CollectionService:GetInstanceAddedSignal(Tags.Monster), function(instance: Instance)
			if instance == character and not hasStarted then
				hasStarted = true
				animate(character, trove)
			end
		end)
	end)
end

return MonsterAnimationController
