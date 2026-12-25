local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Framework = require(script:FindFirstAncestor("MainModule"))
local Types = require(script:FindFirstAncestor("MainModule").Types)

local DummyConfig = Framework.Common.DummyConfig
local SurvivorConfig = Framework.Common.SurvivorConfig
local Tags = Framework.Common.Tags

local R6_LEG_HEIGHT = 2

local DummyService = {}

local dummies: { [Model]: boolean } = {}

local function countDummies(): number
	local count = 0
	for _ in dummies do
		count += 1
	end
	return count
end

local function replace(dummy: Model, groundCFrame: CFrame)
	task.wait(DummyConfig.RespawnDelay)
	if not dummies[dummy] then
		return
	end
	dummies[dummy] = nil
	dummy:Destroy()
	DummyService:Spawn(groundCFrame)
end

-- Stands a dummy on the given point. It comes back there a few seconds after it dies.
function DummyService:Spawn(groundCFrame: CFrame): Model?
	if countDummies() >= DummyConfig.MaxDummies then
		return nil
	end
	local dummy = (Players :: any):CreateHumanoidModelFromDescriptionAsync(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R6
	)
	dummy:ScaleTo(SurvivorConfig.Scale)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local rootPart = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
	dummy.Name = DummyConfig.Name
	dummies[dummy] = true

	humanoid.Died:Connect(function()
		replace(dummy, groundCFrame)
	end)
	dummy.Parent = Workspace
	dummy:PivotTo(
		groundCFrame * CFrame.new(0, humanoid.HipHeight + rootPart.Size.Y / 2 + R6_LEG_HEIGHT * SurvivorConfig.Scale, 0)
	)
	dummy:AddTag(Tags.Victim)
	return dummy
end

-- Bursts their heads. They come back as they do after any death.
function DummyService:Kill()
	for dummy in table.clone(dummies) do
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = 0
			-- The living keep their heads, so this waits for the death to go through.
			task.defer(function()
				Framework.Services.GoreService:CrushHead(dummy)
			end)
		end
	end
end

-- Returns how many got on.
function DummyService:Climb(body: Types.MonsterBody, wantedCount: number): number
	local count = 0
	for dummy in dummies do
		if count < wantedCount and Framework.Services.ClimbService:HopOn(dummy, body) then
			count += 1
		end
	end
	return count
end

function DummyService:Clear(): number
	local count = countDummies()
	for dummy in dummies do
		dummy:Destroy()
	end
	table.clear(dummies)
	return count
end

return DummyService
