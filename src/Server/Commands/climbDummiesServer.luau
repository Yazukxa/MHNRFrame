local Framework = require(script:FindFirstAncestor("MainModule"))

local MAX_DISTANCE = 200

return function(context: any, count: number): string
	local player = context.Executor
	local character = player.Character
	if not character then
		return "You need a character."
	end
	local body = Framework.Services.MonsterService:GetBody(player)
		or Framework.Services.FightService:FindMonster(character:GetPivot().Position, MAX_DISTANCE)
	if not body then
		return "There is no monster. Run monster me, or spawnMonster."
	end
	local climbedCount = Framework.Services.DummyService:Climb(body, count)
	return if climbedCount > 0
		then `{climbedCount} dummies hopped on.`
		else "No dummies are free. Run spawnDummy 3 first."
end
