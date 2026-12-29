class_name EcaImpulseAction
extends EcaAction
## Applies a central physics impulse to the owner or target fighter along a direction.

#region Types
enum TargetMode {
	SELF,
	TARGET,
}
#endregion

#region Properties
@export var target_mode: TargetMode = TargetMode.TARGET
@export var impulse_magnitude: float = 150.0
@export var direction: Vector2 = Vector2.ZERO
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.is_post_death:
		return false
	var recipient: Fighter = context.owner_fighter if target_mode == TargetMode.SELF else context.target_fighter
	if not is_instance_valid(recipient) or recipient.runtime_state == null or not recipient.runtime_state.is_alive:
		return false
	var impulse_dir: Vector2 = _resolve_direction(context, recipient)
	recipient.apply_central_impulse(impulse_dir * impulse_magnitude)
	if target_mode == TargetMode.TARGET:
		context.last_knockback_applied += absf(impulse_magnitude)
	return true


func _resolve_direction(context: EcaContext, recipient: Fighter) -> Vector2:
	if direction.length_squared() > 0.0001:
		return direction.normalized()
	if is_instance_valid(context.owner_fighter) and recipient != context.owner_fighter:
		var delta: Vector2 = recipient.global_position - context.owner_fighter.global_position
		if delta.length_squared() > 0.0001:
			return delta.normalized()
	return Vector2.RIGHT.rotated(recipient.global_rotation)


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if is_nan(impulse_magnitude) or is_inf(impulse_magnitude):
		errors.append("impulse_magnitude must be a finite number")
	return errors
#endregion
