local Framework = require(script:FindFirstAncestor("MainModule"))

local MAX_DELAY = 30

return function(_, delay: number): string
	delay = math.clamp(delay, 0, MAX_DELAY)
	task.delay(delay, function()
		Framework.Services.DummyService:Kill()
	end)
	return `The dummies die in {delay} seconds. Close the console and watch them.`
end
