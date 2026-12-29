class_name EcaRepeatingTimerEvent
extends EcaEvent
## Repeating timer event resource triggering its actions at a fixed interval while running.

#region Properties
@export_range(0.05, 60.0, 0.05) var interval_seconds: float = 0.5
@export var trigger_immediately: bool = false
#endregion

#region Overrides
func get_event_type() -> EcaEvent.EventType:
	return EcaEvent.EventType.REPEATING_TIMER


func validate() -> PackedStringArray:
	var errors: PackedStringArray = super.validate()
	if interval_seconds <= 0.0 or is_nan(interval_seconds) or is_inf(interval_seconds):
		errors.append("interval_seconds must be a finite value greater than zero")
	return errors
#endregion
