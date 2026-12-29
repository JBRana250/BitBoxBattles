class_name EcaWallDustAction
extends EcaAction
## Spawns a subtle wall dust particle puff through BattleEventBus at the wall contact point.
## Scales intensity lightly from the collision impact speed.

#region Properties
@export_range(0.1, 3.0, 0.05) var intensity_multiplier: float = 1.0
@export_range(50.0, 1500.0, 10.0) var reference_speed: float = 320.0
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null:
		return false
	var spawn_pos: Vector2 = context.contact_point if context.has_contact_point else context.get_owner_position()
	var normal: Vector2 = context.contact_normal if not context.contact_normal.is_zero_approx() else Vector2.UP
	var speed_factor: float = lerpf(0.65, 1.35, clampf(context.impact_speed / maxf(reference_speed, 1.0), 0.0, 1.0))
	context.event_bus.wall_dust_requested.emit(spawn_pos, normal, maxf(intensity_multiplier * speed_factor, 0.1))
	return true


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if intensity_multiplier <= 0.0:
		errors.append("intensity_multiplier must be greater than zero")
	return errors
#endregion
