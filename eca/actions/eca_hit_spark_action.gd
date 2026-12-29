class_name EcaHitSparkAction
extends EcaAction
## Spawns an animated hit spark VFX through BattleEventBus at the current contact point.
## By default runs only when damage was dealt and tints the white spark sheets red.

#region Properties
@export var spark_color: Color = Color(1.0, 0.2, 0.2, 1.0)
@export_range(0.05, 5.0, 0.05) var scale_multiplier: float = 1.0
@export var require_damage_dealt: bool = true
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null:
		return false
	if require_damage_dealt and context.last_damage_dealt <= 0 and context.damage_amount <= 0:
		return false

	var spawn_pos: Vector2 = _resolve_spawn_position(context)
	var normal: Vector2 = context.contact_normal if not context.contact_normal.is_zero_approx() else Vector2.RIGHT
	var effective_scale: float = maxf(scale_multiplier, 0.05)
	context.event_bus.hit_spark_requested.emit(spawn_pos, normal, spark_color, effective_scale)
	return true


func _resolve_spawn_position(context: EcaContext) -> Vector2:
	if context.has_contact_point:
		return context.contact_point
	if is_instance_valid(context.owner_fighter) and is_instance_valid(context.target_fighter):
		return (context.owner_fighter.global_position + context.target_fighter.global_position) * 0.5
	return context.get_owner_position()


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if scale_multiplier <= 0.0:
		errors.append("scale_multiplier must be greater than zero")
	return errors
#endregion
