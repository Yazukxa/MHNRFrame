local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local RagdollConfig = Framework.Common.RagdollConfig
local Tags = Framework.Common.Tags

-- Knocks victims over when they land from too high. The monster's moves do the rest, through Modules/Ragdoll.
local RagdollService = {}

local fallSpeeds: { [Instance]: number } = {}

local function updateVictim(character: Instance)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not character:IsA("Model") or not rootPart or not character:IsDescendantOf(Workspace) then
		return
	end
	local previousSpeed = fallSpeeds[character] or 0
	local speed = -(rootPart :: BasePart).AssemblyLinearVelocity.Y
	fallSpeeds[character] = speed
	local hasLanded = previousSpeed > RagdollConfig.FallSpeed and speed < previousSpeed / 2
	if hasLanded and not character:GetAttribute("HeldMode") and not Framework.Modules.Ragdoll.IsActive(character) then
		Framework.Modules.Ragdoll.EnableFor(character, RagdollConfig.FallDuration)
	end
end

function RagdollService:Start()
	CollectionService:GetInstanceRemovedSignal(Tags.Victim):Connect(function(character: Instance)
		fallSpeeds[character] = nil
	end)
	RunService.Heartbeat:Connect(function()
		for _, character in CollectionService:GetTagged(Tags.Victim) do
			updateVictim(character)
		end
	end)
end

return RagdollService
