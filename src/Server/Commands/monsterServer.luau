local Framework = require(script:FindFirstAncestor("MainModule"))

return function(_, players: { Player }, isMonster: boolean): string
	for _, player in players do
		Framework.Services.MonsterService:SetMonster(player, isMonster)
	end
	return if isMonster then `{#players} players are now the monster.` else `{#players} players turned back.`
end
