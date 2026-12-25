export type MovementState = {
	IsAirborne: boolean,
	IsRising: boolean,
	IsLanding: boolean,
	IsMoving: boolean,
	IsRunning: boolean,
	IsCrouching: boolean,
	IsDragging: boolean,
}

local MonsterAnimationPicker = {}

function MonsterAnimationPicker.Pick(state: MovementState): string
	if state.IsAirborne then
		return if state.IsRising then "Jump" else "Fall"
	end
	if state.IsMoving then
		if state.IsDragging then
			return "DragWalk"
		end
		if state.IsCrouching then
			return "CrouchWalk"
		end
		return if state.IsRunning then "Run" else "Walk"
	end
	if state.IsLanding then
		return "Landing"
	end
	return if state.IsCrouching then "CrouchIdle" else "Idle"
end

return MonsterAnimationPicker
