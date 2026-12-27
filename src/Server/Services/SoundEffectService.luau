local CollectionService = game:GetService("CollectionService")

local Framework = require(script:FindFirstAncestor("MainModule"))

local KillConfig = Framework.Common.KillConfig
local SoundConfig = Framework.Common.SoundConfig
local Tags = Framework.Common.Tags

local TORSO_NAMES = { "UpperTorso", "Torso", "HumanoidRootPart" }

-- Tells clients about the sounds only the server knows are due. SoundConfig decides what each one is.
-- What clients can see for themselves, such as footsteps and screams, they play on their own.
local SoundEffectService = {
	Client = {
		Played = Framework.RemoteSignal(), -- cue name, the part it comes from
	},
}

local function getPart(target: Model | BasePart): BasePart?
	if target:IsA("BasePart") then
		return target
	end
	for _, partName in TORSO_NAMES do
		local part = target:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function getCues(cuesByMove: { [string]: { string } }, moveName: string): { string }?
	local isKill = (KillConfig.Kills :: { [string]: any })[moveName] ~= nil
	return cuesByMove[moveName] or (if isKill then cuesByMove.Kill else nil)
end

local function playAll(cueNames: { string }?, target: Model | BasePart)
	if not cueNames then
		return
	end
	for _, cueName in cueNames do
		SoundEffectService:Play(cueName, target)
	end
end

local function watchRevivePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.PromptButtonHoldBegan:Connect(function()
		local part = prompt.Parent
		if part and part:IsA("BasePart") then
			SoundEffectService:Play("Bandage", part)
		end
	end)
end

function SoundEffectService:Play(cueName: string, target: Model | BasePart)
	if not SoundConfig.Cues[cueName] then
		error(`"{cueName}" is not in SoundConfig.Cues`, 2)
	end
	local part = getPart(target)
	if part then
		self.Client.Played:FireAll(cueName, part)
	end
end

function SoundEffectService:PlayMove(character: Model, moveName: string)
	local cueNames = getCues(SoundConfig.Moves, moveName)
	if not cueNames then
		return
	end
	local isSilent = character:GetAttribute("IsSilent")
	for _, cueName in cueNames do
		if not (isSilent and SoundConfig.Silenced[cueName]) then
			self:Play(cueName, character)
		end
	end
end

function SoundEffectService:PlayHit(character: Model, moveName: string)
	playAll(getCues(SoundConfig.Hits, moveName), character)
end

-- Wound names are Limb, or an effect from KillConfig: Head, CrushHead, Torso or Halve.
function SoundEffectService:PlayWound(target: Model | BasePart, woundName: string)
	playAll(SoundConfig.Wounds[woundName], target)
end

function SoundEffectService:Start()
	CollectionService:GetInstanceAddedSignal(Tags.RevivePrompt):Connect(watchRevivePrompt)
	for _, prompt in CollectionService:GetTagged(Tags.RevivePrompt) do
		watchRevivePrompt(prompt)
	end
end

return SoundEffectService
