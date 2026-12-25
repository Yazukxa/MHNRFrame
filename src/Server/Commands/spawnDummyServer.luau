local Framework = require(script:FindFirstAncestor("MainModule"))

return function(context: any, count: number): string
	local DummyConfig = Framework.Common.DummyConfig
	local character = context.Executor.Character
	if not character then
		return "You need a character to spawn a dummy."
	end

	local spawnedCount = 0
	for index = 1, math.min(count, DummyConfig.MaxDummies) do
		local sideways = (index - (count + 1) / 2) * DummyConfig.Spacing
		local ground = Framework.Modules.GroundFinder.InFrontOf(character, DummyConfig.SpawnDistance, sideways)
		if ground and Framework.Services.DummyService:Spawn(CFrame.new(ground)) then
			spawnedCount += 1
		end
	end
	return `Spawned {spawnedCount} dummies.`
end
