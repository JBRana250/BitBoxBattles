extends Node
## Headless CLI runner executing BattleTestSuite in debug builds only.

#region Run All Tests
func _ready() -> void:
	if not OS.is_debug_build():
		push_error("Test runner is only available in debug builds.")
		get_tree().quit(1)
		return

	var failures: int = 0
	var subject: RefCounted = RefCounted.new()
	if not RequiredDependency.validate(subject, "FoundationTest", "subject"):
		push_error("FAILED: Foundation dependency validation")
		failures += 1

	var results: Array[Dictionary] = BattleTestSuite.run_all()
	for entry: Dictionary in results:
		var passed: bool = bool(entry.get("passed", false))
		var test_name: String = str(entry.get("name", "Test"))
		var detail: String = str(entry.get("detail", ""))
		if passed:
			print("PASS: %s — %s" % [test_name, detail])
		else:
			push_error("FAILED: %s — %s" % [test_name, detail])
			failures += 1

	if failures == 0:
		print("Phase 2, 3 & 4 tests passed (%d/%d)" % [results.size(), results.size()])
	else:
		push_error("Phase 2, 3 & 4 tests failed: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
#endregion
