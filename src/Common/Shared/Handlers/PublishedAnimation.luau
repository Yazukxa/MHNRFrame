local Framework = require(script:FindFirstAncestor("MainModule"))

local MonsterAnimationConfig = Framework.Common.MonsterAnimationConfig

local PublishedAnimation = {}

local animations: { [string]: Animation } = {}

-- An animation from MonsterAnimationConfig by name, or nil while it has no asset id yet.
function PublishedAnimation.Get(animationName: string): Animation?
	local assetId = (MonsterAnimationConfig.AssetIds :: { [string]: number })[animationName]
	if not assetId or assetId == 0 then
		return nil
	end
	local animation = animations[animationName]
	if not animation then
		animation = Instance.new("Animation")
		animation.Name = animationName
		animation.AnimationId = `rbxassetid://{assetId}`
		animations[animationName] = animation
	end
	return animation
end

return PublishedAnimation
