class_name ProjectLog
extends RefCounted
## Routes contextual info, warning and error messages to Godot output.
## Supports scoped warning/error suppression so negative unit tests stay quiet.

#region Suppression State
static var _mute_depth: int = 0
static var _suppressed_warnings: PackedStringArray = PackedStringArray()
static var _suppressed_errors: PackedStringArray = PackedStringArray()
#endregion

#region Logging
static func info(subsystem: String, message: String) -> void:
	if _mute_depth > 0:
		return
	print("[%s] %s" % [subsystem, message])


static func warning(subsystem: String, message: String) -> void:
	var formatted: String = "[%s] %s" % [subsystem, message]
	if _mute_depth > 0:
		_suppressed_warnings.append(formatted)
		return
	push_warning(formatted)


static func error(subsystem: String, message: String) -> void:
	var formatted: String = "[%s] %s" % [subsystem, message]
	if _mute_depth > 0:
		_suppressed_errors.append(formatted)
		return
	push_error(formatted)
#endregion

#region Scoped Suppression (Tests)
static func begin_muted() -> void:
	if _mute_depth == 0:
		clear_suppressed()
	_mute_depth += 1


static func end_muted() -> void:
	if _mute_depth > 0:
		_mute_depth -= 1


static func is_muted() -> bool:
	return _mute_depth > 0


static func get_suppressed_warnings() -> PackedStringArray:
	return _suppressed_warnings.duplicate()


static func get_suppressed_errors() -> PackedStringArray:
	return _suppressed_errors.duplicate()


static func clear_suppressed() -> void:
	_suppressed_warnings.clear()
	_suppressed_errors.clear()
#endregion
