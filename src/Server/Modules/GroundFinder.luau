local Workspace = game:GetService("Workspace")

local GroundFinder = {}

local GROUND_DISTANCE = 50

function GroundFinder.InFrontOf(character: Model, distance: number, sideways: number): Vector3?
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { character }
	local position = (character:GetPivot() * CFrame.new(sideways, 0, -distance)).Position
	local ground = Workspace:Raycast(position, Vector3.new(0, -GROUND_DISTANCE, 0), raycastParams)
	return if ground then ground.Position else nil
end

return GroundFinder
