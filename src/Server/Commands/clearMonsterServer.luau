local Framework = require(script:FindFirstAncestor("MainModule"))

return function(): string
	return if Framework.Services.TestMonsterService:Clear() then "Removed it." else "There is no test monster."
end
