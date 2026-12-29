class_name EcaSpeedTrailAction
extends EcaAction
## Emits a fighter-colored speed trail ghost through BattleEventBus when speed exceeds min_speed.
## Scales ghost opacity, lifetime and scale smoothly with speed between min_speed and max_speed.

#region Properties
@export_range(0.0, 3000.0, 10.0) var min_speed: float = 220.0
@export_range(10.0, 3000.0, 10.0) var max_speed: float = 900.0
@export var use_owner_fighter_color: bool = true
@export var trail_color: Color = Color(0.56, 0.77, 1.0, 1.0)
@export_range(0.05, 1.0, 0.05) var base_opacity: float = 0.32
@export_range(0.05, 1.0, 0.02) var base_duration: float = 0.22
@export_range(0.25, 2.5, 0.05) var scale_multiplier: float = 1.0
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null or not context.has_live_owner():
		return false
	var fighter: Fighter = context.owner_fighter
	var speed: float = fighter.linear_velocity.length()
	if speed < min_speed:
		return false

	var sprite: Sprite2D = fighter.fighter_sprite
	if not is_instance_valid(sprite) or sprite.texture == null:
		return false

	var speed_ratio: float = compute_speed_ratio(speed, min_speed, max_speed)
	var resolved_color: Color = _resolve_color(fighter)
	var opacity: float = clampf(base_opacity * lerpf(0.45, 1.35, speed_ratio), 0.04, 0.85)
	var duration: float = maxf(base_duration * lerpf(0.65, 1.45, speed_ratio), 0.05)
	var ghost_scale: Vector2 = sprite.scale * (maxf(scale_multiplier, 0.1) * lerpf(0.92, 1.12, speed_ratio))
	context.event_bus.speed_trail_requested.emit(
		fighter.global_position,
		sprite.global_rotation,
		sprite.texture,
		ghost_scale,
		resolved_color,
		opacity,
		duration
	)
	return true


static func compute_speed_ratio(speed: float, p_min_speed: float, p_max_speed: float) -> float:
	if speed < p_min_speed:
		return 0.0
	var span: float = maxf(p_max_speed - p_min_speed, 1.0)
	return clampf((speed - p_min_speed) / span, 0.0, 1.0)


func _resolve_color(fighter: Fighter) -> Color:
	if use_owner_fighter_color and is_instance_valid(fighter):
		if fighter.runtime_state != null:
			return fighter.runtime_state.fighter_color
		if fighter.profile != null:
			return fighter.profile.fighter_color
	return trail_color


func allows_post_death() -> bool:
	return false


func allows_post_battle() -> bool:
	return true


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if min_speed < 0.0:
		errors.append("min_speed must not be negative")
	if max_speed <= min_speed:
		errors.append("max_speed must be greater than min_speed")
	if base_opacity <= 0.0 or base_opacity > 1.0:
		errors.append("base_opacity must be in (0.0, 1.0]")
	if base_duration <= 0.0:
		errors.append("base_duration must be greater than zero")
	return errors
#endregion
