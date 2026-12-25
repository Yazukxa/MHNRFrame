local Framework = require(script:FindFirstAncestor("MainModule"))

local DISTANCE = 20

return function(context: any, hunts: boolean): string
	local character = context.Executor.Character
	local ground = if character then Framework.Modules.GroundFinder.InFrontOf(character, DISTANCE, 0) else nil
	if not ground then
		return "There is no ground in front of you to stand it on."
	end
	Framework.Services.TestMonsterService:Spawn(CFrame.new(ground), hunts)
	return if hunts
		then "It is coming. Press Space to break free, or hop on it with Q."
		else "Spawned a monster that stands still."
end
