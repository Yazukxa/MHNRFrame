local Framework = require(script:FindFirstAncestor("MainModule"))

return function(context, cueName: string): string
	if not Framework.Common.SoundConfig.Cues[cueName] then
		return `There is no sound called {cueName}.`
	end
	local character = context.Executor.Character
	if not character then
		return "You need a character to play it from."
	end
	Framework.Services.SoundEffectService:Play(cueName, character)
	return `Played {cueName}.`
end
