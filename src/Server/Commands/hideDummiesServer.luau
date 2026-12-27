local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Framework = require(script:FindFirstAncestor("MainModule"))

local Tags = Framework.Common.Tags

return function(context: any): string
	local character = context.Executor.Character
	if not character then
		return "You need a character."
	end
	local position = character:GetPivot().Position
	local spots = CollectionService:GetTagged(Tags.HidingSpot)
	table.sort(spots, function(first: Instance, second: Instance)
		return ((first :: Model):GetPivot().Position - position).Magnitude
			< ((second :: Model):GetPivot().Position - position).Magnitude
	end)
	local count = 0
	for _, dummy in CollectionService:GetTagged(Tags.Victim) do
		if not dummy:IsA("Model") or Players:GetPlayerFromCharacter(dummy) then
			continue
		end
		for _, spot in spots do
			if Framework.Services.HidingService:Hide(dummy, spot :: Model) then
				count += 1
				break
			end
		end
	end
	return if count > 0 then `{count} dummies are hiding near you.` else "Nobody hid. Run spawnDummy first."
end
