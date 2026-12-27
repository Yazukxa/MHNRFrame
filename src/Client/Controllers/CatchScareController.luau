local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local Tags = Framework.Common.Tags
local SETTINGS = Framework.Common.ScareConfig.Catch

local HELD_ATTRIBUTE = "HeldMode"
local RENDER_STEP_NAME = "CatchScare"
local PREVIEW_DISTANCE = 4

-- The monster has you: your view is pulled round to its face, close up, and then let go. It turns once and does not shake.
local CatchScareController = {}

local activeTrove: Types.Trove? = nil
local lastTime = -math.huge

-- Whoever holds them is always the closest.
local function findCatcher(position: Vector3): Model?
	local catcher, closestDistance = nil, math.huge
	for _, monster in CollectionService:GetTagged(Tags.Monster) do
		if monster:IsA("Model") and monster:IsDescendantOf(Workspace) then
			local distance = (monster:GetPivot().Position - position).Magnitude
			if distance < closestDistance then
				catcher, closestDistance = monster, distance
			end
		end
	end
	return catcher
end

local function stop()
	local trove = activeTrove
	if trove then
		activeTrove = nil
		trove:Clean()
	end
end

local function createLight(trove: Types.Trove): Part
	local light = trove:Add(Instance.new("SpotLight"))
	light.Face = Enum.NormalId.Front
	light.Angle = 100
	light.Range = 8
	light.Brightness = SETTINGS.LightBrightness
	light.Shadows = false
	local holder = trove:Add(Instance.new("Part"))
	holder.Name = "CatchLight"
	holder.Size = Vector3.one * 0.2
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	light.Parent = holder
	holder.Parent = Workspace
	return holder
end

-- In third person their own body is held up right between the camera and its face.
local function setBodyHidden(isHidden: boolean)
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = if isHidden then 1 else 0
		end
	end
end

local function lookAtFace(head: BasePart, trove: Types.Trove)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local startCFrame, startFieldOfView, startType = camera.CFrame, camera.FieldOfView, camera.CameraType
	local startedAt = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable
	trove:Add(function()
		camera.CameraType = if startType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else startType
		camera.FieldOfView = startFieldOfView
	end)
	local holder = createLight(trove)
	local distance = SETTINGS.FaceDistance * head.Size.Y
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function()
		local elapsed = os.clock() - startedAt
		if elapsed > SETTINGS.Duration or not head:IsDescendantOf(Workspace) then
			stop()
			return
		end
		-- From a little below, so that it looms.
		local eye = (head.CFrame * CFrame.new(0, -head.Size.Y * 0.35, -distance)).Position
		local face = CFrame.lookAt(eye, head.Position)
		local turn = math.clamp(elapsed / SETTINGS.TurnTime, 0, 1)
		camera.CFrame = startCFrame:Lerp(face, 1 - (1 - turn) ^ 2)
		-- It keeps closing in.
		camera.FieldOfView = startFieldOfView
			+ (SETTINGS.FieldOfView - startFieldOfView) * math.clamp(elapsed / SETTINGS.Duration, 0, 1) ^ 0.5
		holder.CFrame = face
		if not Framework.Common.CameraConfig.IsSurvivorFirstPerson then
			setBodyHidden(true)
		end
	end)
	trove:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		if not Framework.Common.CameraConfig.IsSurvivorFirstPerson then
			setBodyHidden(false)
		end
	end)
end

local function play(head: BasePart, trove: Types.Trove)
	Framework.Controllers.SoundEffectController:PlayIfReady("CatchSting")
	if os.clock() - lastTime < SETTINGS.Cooldown then
		trove:Clean()
		return
	end
	lastTime = os.clock()
	activeTrove = trove
	lookAtFace(head, trove)
end

local function onHeldChanged(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not character:GetAttribute(HELD_ATTRIBUTE) then
		stop()
		return
	end
	if activeTrove or not humanoid or humanoid.Health <= 0 then
		return
	end
	local monster = findCatcher(character:GetPivot().Position)
	local head = if monster then monster:FindFirstChild("Head") else nil
	if head and head:IsA("BasePart") then
		play(head, Framework.Trove.new())
	end
end

-- For trying it alone: a figure stands in for the monster.
function CatchScareController:Preview()
	local character = Players.LocalPlayer.Character
	local figure = if character then Framework.Modules.Apparition.new() else nil
	local head = if figure then figure:FindFirstChild("Head") else nil
	if not character or not figure or not head or not head:IsA("BasePart") then
		return
	end
	stop()
	lastTime = -math.huge
	local trove = Framework.Trove.new()
	trove:Add(figure)
	local pivot = character:GetPivot()
	local _, size = character:GetBoundingBox()
	local ground = (pivot * CFrame.new(0, 0, -PREVIEW_DISTANCE)).Position - Vector3.yAxis * size.Y / 2
	Framework.Modules.Apparition.Place(figure, ground, pivot.Position)
	play(head, trove)
end

function CatchScareController:Start()
	if not SETTINGS.IsEnabled then
		return
	end
	Framework.OnCharacterAdded(function(character: Model, player: Player, trove: Types.Trove)
		if player ~= Players.LocalPlayer then
			return
		end
		trove:Add(stop)
		trove:Connect(character:GetAttributeChangedSignal(HELD_ATTRIBUTE), function()
			onHeldChanged(character)
		end)
	end)
end

return CatchScareController
