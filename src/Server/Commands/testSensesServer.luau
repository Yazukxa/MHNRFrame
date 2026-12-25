local Framework = require(script:FindFirstAncestor("MainModule"))

local NAMES = { "Tired", "Hurt", "Fear", "Brain" }

return function(context: any, text: string, level: number): string
	for _, name in NAMES do
		if string.lower(name) == string.lower(text) then
			Framework.Services.ScareService:TestSense(context.Executor, name, math.clamp(level, 0, 1))
			return `{name} for ten seconds. Close the console.`
		end
	end
	return `There is no {text}. Try {table.concat(NAMES, ", ")}.`
end
