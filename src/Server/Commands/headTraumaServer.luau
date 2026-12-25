local Framework = require(script:FindFirstAncestor("MainModule"))

return function(_, players: { Player }, percent: number): string
	for _, player in players do
		if player.Character then
			Framework.Services.BrainDamageService:Set(player.Character, percent / 100)
		end
	end
	return `Set head trauma to {math.clamp(percent, 0, 100)}% for {#players} players.`
end
