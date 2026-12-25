local Framework = require(script:FindFirstAncestor("MainModule"))

return function(): string
	return `Removed {Framework.Services.DummyService:Clear()} dummies.`
end
