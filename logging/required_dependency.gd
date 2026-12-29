class_name RequiredDependency extends RefCounted


## Call at initialization; return false to stop initialization on failure.
static func validate(value: Object, subsystem: String, dependency: String) -> bool:
	if not is_instance_valid(value):
		ProjectLog.error(subsystem, "Missing required dependency: %s" % dependency)
		return false
	return true
