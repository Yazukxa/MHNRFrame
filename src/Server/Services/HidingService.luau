local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local HidingConfig = Framework.Common.HidingConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local HIDING_ATTRIBUTE = "IsHiding"
local BREATH_ATTRIBUTE = "IsHoldingBreath"
local PLACE_NAME = "Hide" -- an Attachment at floor level, looking out of the front
local PROMPT_NAME = "HidePrompt"
local R6_LEG_HEIGHT = 2
local UPDATE_INTERVAL = 0.1
local SEARCH_REACH = 13
local PULLED_OUT_DISTANCE = 4
local ENDING_ATTRIBUTES = { "IsBleedingOut", "IsRagdolled", "HeldMode", "IsPinned", "IsBeingKilled" }

type Hider = {
	Character: Model,
	Spot: Model,
	Entry: CFrame, -- where they stood before, which is always a place they can stand
	Breath: number, -- seconds of held breath left
	CanHoldAt: number,
	NextBreathAt: number,
	Trove: Types.Trove,
}

-- People inside wardrobes and the like. The monster cannot touch them there until it searches the right one.
local HidingService = {
	Client = {
		LeaveRequested = Framework.RemoteSignal(),
		BreathRequested = Framework.RemoteSignal(), -- true to hold it, false to let go
		Hid = Framework.RemoteSignal(), -- to the one hiding: the spot, or nil once they are out
	},
}

local random = Random.new()
local hiders: { [Model]: Hider } = {} -- by character
local hidersBySpot: { [Model]: Hider } = {}
local searchedTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local knownSpots: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local leftTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function play(cueName: string, target: Model | BasePart)
	if (SoundConfig.Cues :: { [string]: any })[cueName] then
		Framework.Services.SoundEffectService:Play(cueName, target)
	end
end

local function getPart(spot: Model): BasePart?
	return spot.PrimaryPart or spot:FindFirstChildWhichIsA("BasePart", true)
end

-- The floor of the spot, looking out of it.
local function getPlace(spot: Model): CFrame
	local place = spot:FindFirstChild(PLACE_NAME, true)
	if place and place:IsA("Attachment") then
		return place.WorldCFrame
	end
	local bounds, size = spot:GetBoundingBox()
	return spot:GetPivot().Rotation + bounds.Position - Vector3.yAxis * size.Y / 2
end

local function getRootHeight(character: Model, humanoid: Humanoid, rootPart: BasePart): number
	local legHeight = if humanoid.RigType == Enum.HumanoidRigType.R6 then R6_LEG_HEIGHT * character:GetScale() else 0
	return humanoid.HipHeight + rootPart.Size.Y / 2 + legHeight
end

function HidingService:IsHiding(character: Model): boolean
	return hiders[character] ~= nil
end

function HidingService:IsOccupied(spot: Model): boolean
	return hidersBySpot[spot] ~= nil
end

function HidingService:Hide(character: Model, spot: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local part = getPart(spot)
	if
		not humanoid
		or not rootPart
		or not rootPart:IsA("BasePart")
		or not part
		or hiders[character]
		or hidersBySpot[spot]
		or not spot:IsDescendantOf(Workspace)
		or spot:GetAttribute("IsPushed")
		or spot:GetAttribute("IsBroken")
		or character:GetAttribute("IsPushing")
		or os.clock() - (leftTimes[character] or -math.huge) < HidingConfig.LeaveCooldown
		or not Framework.Services.FightService:IsFree(character)
	then
		return false
	end

	local trove = Framework.Trove.new()
	local hider: Hider = {
		Character = character,
		Spot = spot,
		Entry = character:GetPivot(),
		Breath = HidingConfig.BreathDuration,
		CanHoldAt = 0,
		NextBreathAt = os.clock() + HidingConfig.BreathInterval.Max,
		Trove = trove,
	}
	hiders[character] = hider
	hidersBySpot[spot] = hider
	character:SetAttribute(HIDING_ATTRIBUTE, true)
	rootPart.Anchored = true
	character:PivotTo(getPlace(spot) * CFrame.new(0, getRootHeight(character, humanoid, rootPart), 0))
	play("HideDoor", part)

	trove:Add(function()
		hiders[character] = nil
		hidersBySpot[spot] = nil
		leftTimes[character] = os.clock()
		character:SetAttribute(HIDING_ATTRIBUTE, nil)
		character:SetAttribute(BREATH_ATTRIBUTE, nil)
		rootPart.Anchored = false
	end)
	for _, attributeName in ENDING_ATTRIBUTES do
		trove:Connect(character:GetAttributeChangedSignal(attributeName), function()
			if character:GetAttribute(attributeName) then
				self:Leave(character)
			end
		end)
	end
	trove:Connect(humanoid.Died, function()
		self:Leave(character)
	end)
	trove:Connect(spot:GetAttributeChangedSignal("IsBroken"), function()
		self:Leave(character)
	end)

	local player = Players:GetPlayerFromCharacter(character)
	if player then
		self.Client.Hid:Fire(player, spot)
		trove:Add(function()
			if player.Parent then
				self.Client.Hid:Fire(player, nil)
			end
		end)
	end
	return true
end

-- Steps out where they stood before, or wherever they are pulled to.
function HidingService:Leave(character: Model, exit: CFrame?): boolean
	local hider = hiders[character]
	if not hider then
		return false
	end
	hider.Trove:Clean()
	if character:IsDescendantOf(Workspace) then
		character:PivotTo(exit or hider.Entry)
	end
	local part = getPart(hider.Spot)
	if part and part:IsDescendantOf(Workspace) then
		play("HideDoor", part)
	end
	return true
end

-- The monster looks inside. Whoever is there ends up in its hand. True if it got someone.
function HidingService:Search(spot: Model, body: Types.MonsterBody): boolean
	local part = getPart(spot)
	local now = os.clock()
	if
		not part
		or body.Held
		or not body:CanAct()
		or now - (searchedTimes[spot] or -math.huge) < HidingConfig.SearchCooldown
		or (getPlace(spot).Position - body.RootPart.Position).Magnitude > SEARCH_REACH
	then
		return false
	end
	searchedTimes[spot] = now
	local hider = hidersBySpot[spot]
	if not hider then
		play("HideDoor", part)
		return false
	end
	-- Turned to face it, so that the first thing they see is what found them.
	local exit = body.RootPart.CFrame * CFrame.new(0, 0, -PULLED_OUT_DISTANCE) * CFrame.Angles(0, math.pi, 0)
	self:Leave(hider.Character, exit)
	return body:Take(hider.Character)
end

-- The closest spot with someone in it.
function HidingService:FindOccupied(position: Vector3, distance: number): Model?
	local closestSpot, closestDistance = nil, distance
	for spot in hidersBySpot do
		local spotDistance = (getPlace(spot).Position - position).Magnitude
		if spotDistance < closestDistance then
			closestSpot, closestDistance = spot, spotDistance
		end
	end
	return closestSpot
end

function HidingService:GetFront(spot: Model, distance: number): Vector3
	return (getPlace(spot) * CFrame.new(0, 0, -distance)).Position
end

local function onTriggered(spot: Model, player: Player)
	local character = player.Character
	if not character then
		return
	end
	local body = Framework.Services.MonsterService:GetBody(player)
	if body then
		HidingService:Search(spot, body)
	else
		HidingService:Hide(character, spot)
	end
end

local function addSpot(spot: Instance)
	if not spot:IsA("Model") or not spot:IsDescendantOf(Workspace) or knownSpots[spot] then
		return
	end
	knownSpots[spot] = true
	-- Furniture that comes back after being smashed is a copy, with a prompt that does nothing.
	local oldPrompt = spot:FindFirstChild(PROMPT_NAME, true)
	if oldPrompt then
		oldPrompt:Destroy()
	end
	local part = getPart(spot)
	if not part then
		warn(`{spot:GetFullName()} is tagged {Tags.HidingSpot} but has no parts`)
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ObjectText = ""
	prompt.ActionText = "Hide"
	prompt.KeyboardKeyCode = Enum.KeyCode.R
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonR1
	prompt.MaxActivationDistance = HidingConfig.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 80) -- clear of the one for pushing it
	prompt.Triggered:Connect(function(player: Player)
		onTriggered(spot, player)
	end)
	prompt.Parent = part
	prompt:AddTag(Tags.HidePrompt)
end

local function onBreathRequested(player: Player, isHolding: any)
	local character = player.Character
	local hider = if character then hiders[character] else nil
	if not character or not hider then
		return
	end
	local canHold = isHolding == true and hider.Breath > 0 and os.clock() >= hider.CanHoldAt
	character:SetAttribute(BREATH_ATTRIBUTE, if canHold then true else nil)
end

local function updateBreath(hider: Hider, deltaTime: number)
	local now = os.clock()
	if hider.Character:GetAttribute(BREATH_ATTRIBUTE) then
		hider.Breath -= deltaTime
		if hider.Breath <= 0 then
			hider.Breath = 0
			hider.CanHoldAt = now + HidingConfig.GaspPenalty
			hider.Character:SetAttribute(BREATH_ATTRIBUTE, nil)
			play("HideGasp", hider.Character)
		end
		hider.NextBreathAt = math.max(hider.NextBreathAt, now + 0.5)
		return
	end
	hider.Breath = math.min(hider.Breath + deltaTime * HidingConfig.BreathRecovery, HidingConfig.BreathDuration)
	if now >= hider.NextBreathAt then
		local interval = HidingConfig.BreathInterval
		hider.NextBreathAt = now + random:NextNumber(interval.Min, interval.Max)
		play("HideBreath", hider.Character)
	end
end

function HidingService:Start()
	self.Client.LeaveRequested:Connect(function(player: Player)
		if player.Character then
			self:Leave(player.Character)
		end
	end)
	self.Client.BreathRequested:Connect(onBreathRequested)
	CollectionService:GetInstanceAddedSignal(Tags.HidingSpot):Connect(addSpot)
	for _, spot in CollectionService:GetTagged(Tags.HidingSpot) do
		addSpot(spot)
	end
	task.spawn(function()
		while true do
			local deltaTime = task.wait(UPDATE_INTERVAL)
			for character, hider in table.clone(hiders) do
				if character:IsDescendantOf(Workspace) and hider.Spot:IsDescendantOf(Workspace) then
					updateBreath(hider, deltaTime)
				else
					self:Leave(character)
				end
			end
		end
	end)
end

return HidingService
