class_name EcaDeathSlowdownAction
extends EcaAction
## Triggers an exaggerated real-time slow-motion hold and smooth recovery on fighter death.
## Post-death safe because it emits solely through BattleEventBus without touching freed nodes.

#region Properties
@export_range(0.0, 2.0, 0.02) var hold_seconds: float = 0.28
@export_range(0.0, 3.0, 0.05) var ramp_seconds: float = 0.55
@export_range(0.02, 0.65, 0.01) var slow_time_scale: float = 0.12
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null:
		return false
	if hold_seconds <= 0.0 and ramp_seconds <= 0.0:
		return false
	context.event_bus.slowdown_requested.emit(hold_seconds, ramp_seconds, slow_time_scale)
	return true


func allows_post_death() -> bool:
	return true


func allows_post_battle() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if hold_seconds < 0.0:
		errors.append("hold_seconds must not be negative")
	if ramp_seconds < 0.0:
		errors.append("ramp_seconds must not be negative")
	if hold_seconds <= 0.0 and ramp_seconds <= 0.0:
		errors.append("hold_seconds or ramp_seconds must be greater than zero")
	if slow_time_scale <= 0.0 or slow_time_scale > 0.65:
		errors.append("slow_time_scale must be in (0.0, 0.65]")
	return errors
#endregion
