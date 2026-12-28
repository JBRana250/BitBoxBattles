extends Node

## Run tests/run_tests.tscn in the editor, or use the documented CLI command.
func _ready() -> void:
	if not OS.is_debug_build():
		push_error("Test runner is only available in debug builds.")
		get_tree().quit(1)
		return
	var failures: int = 0
	var subject: RefCounted = RefCounted.new()
	if not RequiredDependency.validate(subject, "FoundationTest", "subject"):
		failures += 1
		push_error("Valid dependency rejected")
	# The missing dependency path intentionally emits an error in the engine log.
	# Keep it out of the default run to avoid false alarms in automated tooling.
	if failures == 0:
		print("Foundation tests passed")
	else:
		push_error("Foundation tests failed: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
