class_name ProjectLog extends RefCounted


static func info(subsystem: String, message: String) -> void:
	print("[%s] %s" % [subsystem, message])


static func warning(subsystem: String, message: String) -> void:
	push_warning("[%s] %s" % [subsystem, message])


static func error(subsystem: String, message: String) -> void:
	push_error("[%s] %s" % [subsystem, message])
