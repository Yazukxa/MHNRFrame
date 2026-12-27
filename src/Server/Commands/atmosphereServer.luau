local Workspace = game:GetService("Workspace")

return function(_, isOn: boolean): string
	Workspace:SetAttribute("IsAtmosphereOn", isOn)
	return `The atmosphere is {if isOn then "on" else "off"}.`
end
