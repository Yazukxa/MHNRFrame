local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterLookConfig = Framework.Common.MonsterLookConfig

-- Two pale points in the dark, for the monster and for the figures that pass for it.
local MonsterEyes = {}

function MonsterEyes.Create(head: BasePart, parent: Instance): { BasePart }
	local eyes: { BasePart } = {}
	for _ = 1, 2 do
		local eye = Instance.new("Part")
		eye.Name = "MonsterEye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * head.Size.Y * MonsterLookConfig.EyeSize
		eye.Material = Enum.Material.Neon
		eye.Color = MonsterLookConfig.EyeColor
		eye.Anchored = true
		eye.CanCollide = false
		eye.CanTouch = false
		eye.CanQuery = false
		eye.CastShadow = false
		eye.Parent = parent
		table.insert(eyes, eye)
	end
	MonsterEyes.Place(eyes, head)
	return eyes
end

function MonsterEyes.Place(eyes: { BasePart }, head: BasePart)
	-- An R6 head is a wide block with a round mesh in it, so its depth is measured by its height.
	local size = head.Size.Y
	for index, eye in eyes do
		local side = if index == 1 then -1 else 1
		eye.CFrame = head.CFrame
			* CFrame.new(
				side * size * MonsterLookConfig.EyeSpread,
				size * MonsterLookConfig.EyeHeight,
				-math.min(size * 0.6, head.Size.Z / 2 + size * 0.08)
			)
	end
end

return MonsterEyes
