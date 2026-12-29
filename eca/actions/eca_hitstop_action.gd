class_name EcaHitstopAction
extends EcaAction
## Requests a brief battle-scoped hitstop freeze via BattleEventBus.
## Scales duration smoothly with both damage dealt and knockback applied.

#region Properties
@export_range(0.0, 0.5, 0.005) var base_duration: float = 0.025
@export_range(0.0, 0.05, 0.0005) var damage_duration_scale: float = 0.0022
@export_range(0.0, 0.01, 0.00005) var knockback_duration_scale: float = 0.00018
@export_range(0.01, 0.5, 0.01) var max_duration: float = 0.14
@export_range(0.01, 0.5, 0.01) var time_scale: float = 0.05
@export var require_damage_dealt: bool = true
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null:
		return false
	var applied_damage: int = context.last_damage_dealt if context.last_damage_dealt > 0 else context.damage_amount
	if require_damage_dealt and applied_damage <= 0:
		return false
	var knockback: float = maxf(context.last_knockback_applied, 0.0)
	var duration: float = compute_duration(
		applied_damage,
		knockback,
		base_duration,
		damage_duration_scale,
		knockback_duration_scale,
		max_duration
	)
	if duration <= 0.0:
		return false
	context.event_bus.hitstop_requested.emit(duration, clampf(time_scale, 0.01, 0.5))
	return true


static func compute_duration(
	damage: int,
	knockback: float,
	p_base: float,
	p_damage_scale: float,
	p_knockback_scale: float,
	p_max_duration: float
) -> float:
	var raw: float = maxf(p_base, 0.0) + maxf(float(damage), 0.0) * maxf(p_damage_scale, 0.0) + maxf(knockback, 0.0) * maxf(p_knockback_scale, 0.0)
	return clampf(raw, 0.0, maxf(p_max_duration, 0.0))


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if base_duration < 0.0:
		errors.append("base_duration must not be negative")
	if damage_duration_scale < 0.0:
		errors.append("damage_duration_scale must not be negative")
	if knockback_duration_scale < 0.0:
		errors.append("knockback_duration_scale must not be negative")
	if max_duration <= 0.0:
		errors.append("max_duration must be greater than zero")
	if time_scale <= 0.0 or time_scale > 1.0:
		errors.append("time_scale must be in (0.0, 1.0]")
	return errors
#endregion
