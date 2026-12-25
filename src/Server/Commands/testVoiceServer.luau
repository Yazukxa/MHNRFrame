local Framework = require(script:FindFirstAncestor("MainModule"))

return function(_, players: { Player }, effectName: string, isOn: boolean): string
	local VoiceService = Framework.Services.VoiceService
	if not VoiceService:HasEffect(effectName) then
		return `There is no voice effect called {effectName}.`
	end
	for _, player in players do
		VoiceService:SetEffect(player, effectName, isOn)
		VoiceService:SetHearsSelf(player, isOn)
	end
	return `{effectName} is {if isOn then "on" else "off"} for {#players} players.`
end
