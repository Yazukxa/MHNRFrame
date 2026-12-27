local Workspace = game:GetService("Workspace")

return function(_, isOn: boolean): string
	Workspace:SetAttribute("AreScaresOn", isOn)
	return `Random scares are {if isOn then "on" else "off"}.`
end
