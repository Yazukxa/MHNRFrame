local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local AnimationHandler = Framework.Shared.AnimationHandler
local MuffleConfig = Framework.Common.MuffleConfig
local MuffleService = Framework.Server.MuffleService

local ACTION_NAME = "Muffle"
local INPUTS = { Enum.KeyCode.F, Enum.KeyCode.DPadUp }
local MUFFLED_ATTRIBUTE = "IsMuffled"
local CLIPS_NAME = "MonsterClips" -- where MonsterAnimationService puts the animations saved in the rig

local MuffleController = {}

local animations: { [string]: Animation } = {}

local function loadAnimations()
	local clips = Framework.Assets.Animations:FindFirstChild(CLIPS_NAME)
	for animationName, assetId in MuffleConfig.AnimationIds :: { [string]: number } do
		local clip = if clips then clips:FindFirstChild(animationName) else nil
		local animationId: string? = nil
		if assetId ~= 0 then
			animationId = `rbxassetid://{assetId}`
		elseif clip and clip:IsA("AnimationClip") then
			animationId = AnimationClipProvider:RegisterAnimationClip(clip) :: any
		end
		if animationId then
			local animation = Instance.new("Animation")
			animation.Name = animationName
			animation.AnimationId = animationId
			animations[animationName] = animation
		end
	end
end

local function onHold(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		MuffleService.HoldRequested:Fire(true)
	elseif inputState ~= Enum.UserInputState.Change then
		MuffleService.HoldRequested:Fire(false)
	end
	return Enum.ContextActionResult.Pass
end

local function onJumpRequest()
	local character = Players.LocalPlayer.Character
	if character and character:GetAttribute(MUFFLED_ATTRIBUTE) then
		MuffleService.Struggled:Fire()
	end
end

local function onAnimationChanged(character: Model?, animationName: string, isPlaying: boolean)
	local animation = animations[animationName]
	if not character or not animation then
		return
	end
	-- Each player plays their own, which Roblox shows to everyone else. Nobody else plays a dummy's.
	local owner = Players:GetPlayerFromCharacter(character)
	if owner and owner ~= Players.LocalPlayer then
		return
	end
	if isPlaying then
		AnimationHandler.Play(character, animation, {
			Looped = true,
			FadeTime = MuffleConfig.FadeTime,
			Priority = Enum.AnimationPriority.Action,
		})
	else
		AnimationHandler.Stop(character, animation, MuffleConfig.FadeTime)
	end
end

function MuffleController:Start()
	loadAnimations()
	MuffleService.AnimationChanged:Connect(onAnimationChanged)
	UserInputService.JumpRequest:Connect(onJumpRequest)
	ContextActionService:BindAction(ACTION_NAME, onHold, true, table.unpack(INPUTS))
	ContextActionService:SetTitle(ACTION_NAME, ACTION_NAME)
end

return MuffleController
