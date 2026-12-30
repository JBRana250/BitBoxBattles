class_name EcaAccelDashAction
extends EcaAction
## Increases owner fighter linear velocity along its current movement direction.
## Clamps resulting speed when max_speed is positive to keep physics stable.

#region Properties
@export var dash_speed: float = 180.0
@export var max_speed: float = 650.0
@export var fallback_direction: Vector2 = Vector2.RIGHT
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if not context.has_live_owner():
		return false
	var fighter: Fighter = context.owner_fighter
	var speed_mult: float = maxf(fighter.runtime_state.speed_multiplier, 0.1) if fighter.runtime_state != null else 1.0
	var velocity: Vector2 = fighter.linear_velocity
	var direction: Vector2 = velocity.normalized() if velocity.length_squared() > 0.0001 else _safe_fallback(fighter)
	var updated_velocity: Vector2 = velocity + direction * (dash_speed * speed_mult)
	var scaled_max_speed: float = max_speed * speed_mult
	if scaled_max_speed > 0.0 and updated_velocity.length() > scaled_max_speed:
		updated_velocity = updated_velocity.normalized() * scaled_max_speed
	fighter.linear_velocity = updated_velocity
	return true


func _safe_fallback(fighter: Fighter) -> Vector2:
	if fallback_direction.length_squared() > 0.0001:
		return fallback_direction.normalized().rotated(fighter.global_rotation)
	return Vector2.RIGHT.rotated(fighter.global_rotation)


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if is_nan(dash_speed) or is_inf(dash_speed):
		errors.append("dash_speed must be a finite number")
	if max_speed < 0.0 or is_nan(max_speed) or is_inf(max_speed):
		errors.append("max_speed must be finite and non-negative")
	return errors
#endregion
