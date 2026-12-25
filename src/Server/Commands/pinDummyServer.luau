local Framework = require(script:FindFirstAncestor("MainModule"))

local SPAWN_OFFSET = CFrame.new(0, 0, -4)

return function(context: any): string
	local character = context.Executor.Character
	if not character then
		return "You need a character to pin a dummy."
	end
	local pivot = character:GetPivot()
	local dummy = Framework.Services.DummyService:Spawn(pivot * SPAWN_OFFSET)
	if not dummy then
		return "There are too many dummies. Run clearDummies first."
	end
	-- A little downwards, so that it ends up in the ground where there is no wall.
	Framework.Services.PinService:Shoot(dummy, pivot.Position, (pivot.LookVector - Vector3.yAxis * 0.1).Unit)
	return "Go and pull it free."
end
