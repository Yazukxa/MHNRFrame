local Types = require(script:FindFirstAncestor("MainModule").Types)

local CarriedPhysics = {}

-- Makes a character weigh nothing and moves it to another collision group, until the trove is cleaned.
function CarriedPhysics.Apply(character: Model, groupName: string, trove: Types.Trove)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			local previousGroup, wasMassless = descendant.CollisionGroup, descendant.Massless
			descendant.CollisionGroup = groupName
			descendant.Massless = true
			trove:Add(function()
				descendant.CollisionGroup = previousGroup
				descendant.Massless = wasMassless
			end)
		end
	end
end

return CarriedPhysics
