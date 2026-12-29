class_name EcaHitSparkAction
extends EcaAction
## Spawns an animated hit spark VFX through BattleEventBus at the current contact point.
## Uses the attacking fighter's color at 50% opacity by default and scales with damage.

#region Properties
@export var use_owner_fighter_color: bool = true
@export var spark_color: Color = Color(1.0, 0.2, 0.2, 0.5)
@export_range(0.0, 1.0, 0.05) var opacity: float = 0.5
@export_range(0.05, 5.0, 0.05) var scale_multiplier: float = 1.0
@export var scale_with_damage: bool = true
@export_range(1.0, 500.0, 1.0) var reference_damage: float = 15.0
@export_range(0.1, 2.0, 0.05) var min_damage_scale: float = 0.65
@export_range(0.5, 5.0, 0.05) var max_damage_scale: float = 2.25
@export var require_damage_dealt: bool = true
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null:
		return false
	var applied_damage: int = context.last_damage_dealt if context.last_damage_dealt > 0 else context.damage_amount
	if require_damage_dealt and applied_damage <= 0:
		return false

	var spawn_pos: Vector2 = _resolve_spawn_position(context)
	var normal: Vector2 = context.contact_normal if not context.contact_normal.is_zero_approx() else Vector2.RIGHT
	var resolved_color: Color = _resolve_color(context)
	var effective_scale: float = _resolve_scale(applied_damage)
	context.event_bus.hit_spark_requested.emit(spawn_pos, normal, resolved_color, effective_scale)
	return true


func _resolve_color(context: EcaContext) -> Color:
	var base: Color = spark_color
	if use_owner_fighter_color and is_instance_valid(context.owner_fighter):
		if context.owner_fighter.runtime_state != null:
			base = context.owner_fighter.runtime_state.fighter_color
		elif context.owner_fighter.profile != null:
			base = context.owner_fighter.profile.fighter_color
	return Color(base.r, base.g, base.b, clampf(opacity, 0.0, 1.0))


func _resolve_scale(applied_damage: int) -> float:
	var base_scale: float = maxf(scale_multiplier, 0.05)
	if not scale_with_damage or applied_damage <= 0:
		return base_scale
	var damage_factor: float = sqrt(float(applied_damage) / maxf(reference_damage, 1.0))
	var clamped_factor: float = clampf(damage_factor, min_damage_scale, maxf(max_damage_scale, min_damage_scale))
	return maxf(base_scale * clamped_factor, 0.05)


func _resolve_spawn_position(context: EcaContext) -> Vector2:
	if context.has_contact_point:
		return context.contact_point
	if is_instance_valid(context.owner_fighter) and is_instance_valid(context.target_fighter):
		return (context.owner_fighter.global_position + context.target_fighter.global_position) * 0.5
	return context.get_owner_position()


func allows_post_death() -> bool:
	return false


func allows_post_battle() -> bool:
	return true


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if scale_multiplier <= 0.0:
		errors.append("scale_multiplier must be greater than zero")
	if reference_damage <= 0.0:
		errors.append("reference_damage must be greater than zero")
	if max_damage_scale < min_damage_scale:
		errors.append("max_damage_scale must be greater than or equal to min_damage_scale")
	return errors
#endregion
