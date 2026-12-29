class_name EcaWallGlowAction
extends EcaAction
## Lights up the contacted section of the arena wall via BattleEventBus using the fighter's
## fighter color from its profile (with optional custom color override).

#region Properties
@export var use_owner_fighter_color: bool = true
@export var glow_color: Color = Color(0.56, 0.77, 1.0, 1.0)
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
	var resolved_color: Color = _resolve_color(context)
	context.event_bus.wall_glow_requested.emit(
		spawn_pos,
		normal,
		resolved_color,
		maxf(intensity_multiplier * speed_factor, 0.1)
	)
	return true


func _resolve_color(context: EcaContext) -> Color:
	if use_owner_fighter_color and is_instance_valid(context.owner_fighter):
		if context.owner_fighter.runtime_state != null:
			return context.owner_fighter.runtime_state.fighter_color
		if context.owner_fighter.profile != null:
			return context.owner_fighter.profile.fighter_color
	return glow_color


func allows_post_death() -> bool:
	return false


func allows_post_battle() -> bool:
	return true


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if intensity_multiplier <= 0.0:
		errors.append("intensity_multiplier must be greater than zero")
	return errors
#endregion
