local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local GROUND_DISTANCE = 50

return function(context: any, count: number): string
	local DummyConfig = Framework.Common.DummyConfig
	local character = context.Executor.Character
	if not character then
		return "You need a character to spawn a dummy."
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { character }
	local spawnedCount = 0
	for index = 1, math.min(count, DummyConfig.MaxDummies) do
		local sideways = (index - (count + 1) / 2) * DummyConfig.Spacing
		local position = (character:GetPivot() * CFrame.new(sideways, 0, -DummyConfig.SpawnDistance)).Position
		local ground = Workspace:Raycast(position, Vector3.new(0, -GROUND_DISTANCE, 0), raycastParams)
		if ground and Framework.Services.DummyService:Spawn(CFrame.new(ground.Position)) then
			spawnedCount += 1
		end
	end
	return `Spawned {spawnedCount} dummies.`
end
