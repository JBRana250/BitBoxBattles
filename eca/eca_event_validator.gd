class_name EcaEventValidator
extends RefCounted
## Validates arrays of EcaEvent definitions (events -> actions -> conditions).
## Reports contextual errors in both debug and release builds and returns valid events.

#region Validation
static func filter_valid_events(events: Array[EcaEvent], owner_label: String = "ECA") -> Array[EcaEvent]:
	var valid_events: Array[EcaEvent] = []
	for i: int in range(events.size()):
		var event: EcaEvent = events[i]
		if event == null:
			ProjectLog.error("EcaEventValidator", "%s: events[%d] is null and was skipped" % [owner_label, i])
			continue
		var errors: PackedStringArray = event.validate()
		if not errors.is_empty():
			ProjectLog.error(
				"EcaEventValidator",
				"%s: invalid event '%s': %s" % [owner_label, event.event_id, "; ".join(errors)]
			)
			continue
		valid_events.append(event)
	return valid_events


static func validate_all(events: Array[EcaEvent]) -> PackedStringArray:
	var all_errors := PackedStringArray()
	for i: int in range(events.size()):
		var event: EcaEvent = events[i]
		if event == null:
			all_errors.append("events[%d] is null" % i)
			continue
		var event_errors: PackedStringArray = event.validate()
		for err: String in event_errors:
			all_errors.append("event '%s': %s" % [event.event_id, err])
	return all_errors
#endregion
