local Framework = require(script:FindFirstAncestor("MainModule"))

local DISTANCE = 6
local SPACING = 4
local KINDS = { "Weapon", "Flare", "BearTrap" }

return function(context: any): string
	local character = context.Executor.Character
	if not character then
		return "You need a character."
	end
	local placedCount = 0
	for index, kind in KINDS do
		local ground = Framework.Modules.GroundFinder.InFrontOf(character, DISTANCE, (index - 2) * SPACING)
		if ground then
			local item = Framework.Modules.FightItem.Create(kind)
			Framework.Services.FightItemService:Place(item, kind, CFrame.new(ground + Vector3.yAxis * 2))
			placedCount += 1
		end
	end
	return `Placed {placedCount} items. Pick one up with E and use it with left click.`
end
