local DefaultSounds = {}

-- Roblox gives every player's character sounds of its own, such as for running and dying.
function DefaultSounds.Silence(character: Model, soundNames: { string })
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	if not rootPart then
		return
	end
	local function silence(child: Instance)
		if table.find(soundNames, child.Name) and (child:IsA("Sound") or child:IsA("AudioPlayer")) then
			(child :: any).Volume = 0
		end
	end
	rootPart.ChildAdded:Connect(silence)
	for _, child in rootPart:GetChildren() do
		silence(child)
	end
end

return DefaultSounds
