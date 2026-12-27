local Framework = require(script:FindFirstAncestor("MainModule"))

local MAX_DELAY = 60
local STAGED_NAMES = { "Reveal", "Catch" } -- the real monster sets these off

local function findName(text: string): string?
	for _, name in STAGED_NAMES do
		if string.lower(name) == string.lower(text) then
			return name
		end
	end
	for name in Framework.Common.ScareConfig.Scares do
		if string.lower(name) == string.lower(text) then
			return name
		end
	end
	return nil
end

return function(_, text: string, players: { Player }, delay: number): string
	local name = findName(text)
	if not name then
		return `There is no scare called {text}.`
	end
	delay = math.clamp(delay, 0, MAX_DELAY)
	task.delay(delay, function()
		for _, player in players do
			if player.Parent then
				Framework.Services.ScareService:Trigger(player, name)
			end
		end
	end)
	return `{name} in {delay} seconds. Close the console.`
end
