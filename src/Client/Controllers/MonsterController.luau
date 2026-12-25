local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterService = Framework.Server.MonsterService

local MONSTER_ATTRIBUTE = "IsMonster"
local ACTION_PREFIX = "Monster"
local BINDINGS: { [string]: { any } } = {
	Attack = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 },
	Throw = { Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 },
	Carry = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },
	Drag = { Enum.KeyCode.Q, Enum.KeyCode.ButtonY },
	Release = { Enum.KeyCode.G, Enum.KeyCode.ButtonB },
	Rip = { Enum.KeyCode.R, Enum.KeyCode.ButtonR1 },
	Crouch = { Enum.KeyCode.C, Enum.KeyCode.DPadDown },
	Spike = { Enum.KeyCode.T, Enum.KeyCode.DPadLeft },
	Kill = { Enum.KeyCode.V, Enum.KeyCode.DPadRight },
	Grapple = { Enum.KeyCode.H, Enum.KeyCode.ButtonR3 },
	Slam = { Enum.KeyCode.B, Enum.KeyCode.ButtonL1 },
	Silent = { Enum.KeyCode.Z, Enum.KeyCode.ButtonSelect },
	Rush = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 },
}

local MonsterController = {}

local isBound = false

local function onAction(actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		MonsterController:Perform(string.sub(actionName, #ACTION_PREFIX + 1))
	end
	-- Right mouse still has to turn the camera.
	return Enum.ContextActionResult.Pass
end

local function onMonsterChanged()
	local isMonster = Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) == true
	if isMonster == isBound then
		return
	end
	isBound = isMonster
	for actionName, inputs in BINDINGS do
		if isMonster then
			ContextActionService:BindAction(ACTION_PREFIX .. actionName, onAction, true, table.unpack(inputs))
			ContextActionService:SetTitle(ACTION_PREFIX .. actionName, actionName)
		else
			ContextActionService:UnbindAction(ACTION_PREFIX .. actionName)
		end
	end
end

-- Any of the names in BINDINGS. The server decides whether it happens.
function MonsterController:Perform(actionName: string)
	local camera = Workspace.CurrentCamera
	MonsterService.ActionRequested:Fire(actionName, if camera then camera.CFrame.LookVector else nil)
end

function MonsterController:Start()
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(onMonsterChanged)
	onMonsterChanged()
end

return MonsterController
