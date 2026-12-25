local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

local LIMB_NAMES = { "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local BONE_NAME = "Upper"
local LOAD_TIMEOUT = 10

-- The animations slide limbs out of their sockets, which shows on a body this thin. Each arm and leg of
-- the Monster rig has a bone for its upper half: this keeps the bone on the torso and aims it at the
-- elbow or knee, and the skin stretches between them. A monster without those bones is left alone.
local MonsterSkinController = {}

type Limb = {
	Torso: BasePart,
	Limb: BasePart,
	Skin: MeshPart,
	Bone: Bone,
	Socket: Vector3, -- where the limb hangs from, in the torso's space
	Joint: Vector3, -- the elbow or knee, in the limb's space
	Direction: Vector3, -- from the bone to the joint at rest, in the limb's space
}

local limbs: { [Instance]: { Limb } } = {}

local function createLimb(torso: BasePart, limb: BasePart): Limb?
	local skin = limb:FindFirstChildOfClass("MeshPart")
	local bone = skin and skin:FindFirstChild(BONE_NAME)
	if not skin or not bone or not bone:IsA("Bone") then
		return nil
	end
	local socket, joint = bone:GetAttribute("Socket"), bone:GetAttribute("Joint")
	if typeof(socket) ~= "Vector3" or typeof(joint) ~= "Vector3" then
		return nil
	end
	local restPosition = limb.CFrame:PointToObjectSpace((skin.CFrame * bone.CFrame).Position)
	return {
		Torso = torso,
		Limb = limb,
		Skin = skin,
		Bone = bone,
		Socket = socket,
		Joint = joint,
		Direction = joint - restPosition,
	}
end

local function update(limb: Limb)
	local limbCFrame = limb.Limb.CFrame
	local socket = limb.Torso.CFrame * limb.Socket
	local offset = limbCFrame * limb.Joint - socket
	if offset.Magnitude < 0.01 then
		return
	end
	local rest = limb.Skin.CFrame * limb.Bone.CFrame
	local turn = CFrame.fromRotationBetweenVectors(limbCFrame:VectorToWorldSpace(limb.Direction), offset)
	limb.Bone.Transform = rest:ToObjectSpace(CFrame.new(socket) * turn * rest.Rotation)
end

local function watch(character: Instance)
	local torso = character:WaitForChild("Torso", LOAD_TIMEOUT)
	if not torso or not character:HasTag(Tags.Monster) then
		return
	end
	local found = {}
	for _, limbName in LIMB_NAMES do
		local limb = character:FindFirstChild(limbName)
		local entry = limb and createLimb(torso :: BasePart, limb :: BasePart)
		if entry then
			table.insert(found, entry)
		end
	end
	limbs[character] = found
end

function MonsterSkinController:Start()
	CollectionService:GetInstanceAddedSignal(Tags.Monster):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Tags.Monster):Connect(function(character: Instance)
		limbs[character] = nil
	end)
	for _, character in CollectionService:GetTagged(Tags.Monster) do
		task.spawn(watch, character)
	end
	RunService.PreRender:Connect(function()
		for _, found in limbs do
			for _, limb in found do
				update(limb)
			end
		end
	end)
end

return MonsterSkinController
