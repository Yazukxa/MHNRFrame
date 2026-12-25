local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local AtmosphereConfig = Framework.Common.AtmosphereConfig
local Tags = Framework.Common.Tags

local FLICKER_SPEED = 9
local CUT_OUT_LEVEL = 0.35
local UNLIT_BULB_DIM = 0.15

type Bulb = {
	Light: Light,
	Brightness: number,
	Part: BasePart?, -- the glowing part the light sits in
	Color: Color3?,
	Seed: number,
	IsFlickering: boolean,
}

-- Makes the map's tagged lights fail as the monster comes near them.
local LightFlicker = {}
LightFlicker.__index = LightFlicker

local function getLights(instance: Instance): { Light }
	local lights = {}
	if instance:IsA("Light") then
		table.insert(lights, instance)
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("Light") then
			table.insert(lights, descendant)
		end
	end
	return lights
end

local function restore(bulb: Bulb)
	bulb.Light.Brightness = bulb.Brightness
	if bulb.Part and bulb.Color then
		bulb.Part.Color = bulb.Color
	end
	bulb.IsFlickering = false
end

function LightFlicker.new(trove: Types.Trove)
	local self = setmetatable({ Bulbs = {} :: { [Light]: Bulb } }, LightFlicker)

	local function add(instance: Instance)
		for _, light in getLights(instance) do
			if self.Bulbs[light] then
				continue
			end
			local part = light:FindFirstAncestorWhichIsA("BasePart")
			local glowingPart = if part and part.Material == Enum.Material.Neon then part else nil
			self.Bulbs[light] = {
				Light = light,
				Brightness = light.Brightness,
				Part = glowingPart,
				Color = if glowingPart then glowingPart.Color else nil,
				Seed = math.random() * 1000,
				IsFlickering = false,
			}
		end
	end
	local function remove(instance: Instance)
		for _, light in getLights(instance) do
			local bulb = self.Bulbs[light]
			if bulb then
				restore(bulb)
				self.Bulbs[light] = nil
			end
		end
	end

	trove:Connect(CollectionService:GetInstanceAddedSignal(Tags.FlickerLight), add)
	trove:Connect(CollectionService:GetInstanceRemovedSignal(Tags.FlickerLight), remove)
	for _, instance in CollectionService:GetTagged(Tags.FlickerLight) do
		add(instance)
	end
	trove:Add(function()
		for _, bulb in self.Bulbs do
			restore(bulb)
		end
	end)
	return self
end

function LightFlicker.Update(self)
	local now = os.clock()
	for light, bulb in self.Bulbs do
		local part = light:FindFirstAncestorWhichIsA("BasePart")
		if not part or not light:IsDescendantOf(Workspace) then
			continue
		end
		local distance = Framework.Modules.Surroundings.GetMonsterDistance(part.Position)
		local strength = 1 - math.clamp(distance / AtmosphereConfig.FlickerDistance, 0, 1)
		if strength <= 0 then
			if bulb.IsFlickering then
				restore(bulb)
			end
			continue
		end

		-- Noise runs from about -0.5 to 0.5. The closer the monster, the more often the light cuts out altogether.
		local noise = math.noise(now * FLICKER_SPEED, bulb.Seed) + 0.5
		local level = if noise < CUT_OUT_LEVEL + strength * 0.3 then 0 else 1 - strength * 0.4 * noise
		bulb.IsFlickering = true
		light.Brightness = bulb.Brightness * level
		if bulb.Part and bulb.Color then
			bulb.Part.Color = Color3.new():Lerp(bulb.Color, math.max(level, UNLIT_BULB_DIM))
		end
	end
end

return LightFlicker
