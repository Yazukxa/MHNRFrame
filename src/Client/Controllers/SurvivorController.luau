local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local Framework = require(script:FindFirstAncestor("MainModule"))

local SurvivorService = Framework.Server.SurvivorService

local ACTION_NAME = "Run"
local INPUTS = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 }
local MONSTER_ATTRIBUTE = "IsMonster"

local SurvivorController = {}

local isBound = false

local function onRun(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Change then
		SurvivorService.RunRequested:Fire(inputState == Enum.UserInputState.Begin)
	end
	return Enum.ContextActionResult.Pass
end

-- The same key is the monster's burst of speed.
local function onMonsterChanged()
	local isSurvivor = Players.LocalPlayer:GetAttribute(MONSTER_ATTRIBUTE) ~= true
	if isSurvivor == isBound then
		return
	end
	isBound = isSurvivor
	if isSurvivor then
		ContextActionService:BindAction(ACTION_NAME, onRun, true, table.unpack(INPUTS))
		ContextActionService:SetTitle(ACTION_NAME, ACTION_NAME)
	else
		ContextActionService:UnbindAction(ACTION_NAME)
		SurvivorService.RunRequested:Fire(false)
	end
end

function SurvivorController:Start()
	Players.LocalPlayer:GetAttributeChangedSignal(MONSTER_ATTRIBUTE):Connect(onMonsterChanged)
	onMonsterChanged()
end

return SurvivorController
