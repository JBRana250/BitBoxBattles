class_name EcaEnemyDashAction
extends EcaAction
## Changes owner fighter velocity by dash_speed toward (positive) or away from (negative)
## the closest alive enemy fighter provided through EcaContext.

#region Properties
@export var dash_speed: float = 220.0
@export var max_speed: float = 650.0
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if not context.has_live_owner():
		return false
	var enemy: Fighter = context.get_closest_enemy()
	if enemy == null:
		return false
	var fighter: Fighter = context.owner_fighter
	var speed_mult: float = maxf(fighter.runtime_state.speed_multiplier, 0.1) if fighter.runtime_state != null else 1.0
	var to_enemy: Vector2 = enemy.global_position - fighter.global_position
	var direction: Vector2 = to_enemy.normalized() if to_enemy.length_squared() > 0.0001 else Vector2.RIGHT.rotated(fighter.global_rotation)
	var updated_velocity: Vector2 = fighter.linear_velocity + direction * (dash_speed * speed_mult)
	var scaled_max_speed: float = max_speed * speed_mult
	if scaled_max_speed > 0.0 and updated_velocity.length() > scaled_max_speed:
		updated_velocity = updated_velocity.normalized() * scaled_max_speed
	fighter.linear_velocity = updated_velocity
	return true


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
