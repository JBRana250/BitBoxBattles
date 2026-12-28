extends Node
## Focused deterministic tests for the fighter foundation.

#region Run All Tests
func _ready() -> void:
	if not OS.is_debug_build():
		push_error("Test runner is only available in debug builds.")
		get_tree().quit(1)
		return

	var failures: int = 0
	var subject: RefCounted = RefCounted.new()
	if not RequiredDependency.validate(subject, "FoundationTest", "subject"):
		_fail("Foundation dependency validation")
		failures += 1

	failures += _test_runtime_state_isolation()
	failures += _test_runtime_health_bounds()
	failures += _test_health_component_death_signal()

	if failures == 0:
		print("Phase 2 fighter foundation tests passed")
	else:
		push_error("Phase 2 fighter foundation tests failed: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
#endregion

#region Fighter State
func _test_runtime_state_isolation() -> int:
	var profile: FighterProfile = load("res://fighter/profiles/blue_fighter.tres") as FighterProfile
	var first: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var second: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	if first == null or second == null:
		return _fail("Runtime state creation")
	if first == second:
		return _fail("Runtime state instances must be independent")
	first.apply_damage(35)
	if first.current_health != 65 or second.current_health != 100:
		return _fail("Damage must not leak between fighter runtime states")
	if profile.max_health != 100:
		return _fail("Battle damage must not mutate the saved profile")
	return 0


func _test_runtime_health_bounds() -> int:
	var profile: FighterProfile = load("res://fighter/profiles/red_fighter.tres") as FighterProfile
	var state: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	if state == null:
		return _fail("Health test runtime state creation")
	if state.apply_damage(1000) != 140 or state.current_health != 0 or state.is_alive:
		return _fail("Damage must clamp health at zero and mark the fighter dead")
	if state.apply_healing(20) != 0:
		return _fail("A dead fighter must not be healed")
	var living_state: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	if living_state.apply_healing(20) != 0 or living_state.current_health != 140:
		return _fail("Healing must not exceed maximum health")
	if living_state.apply_damage(40) != 40 or living_state.apply_healing(15) != 15:
		return _fail("Damage and healing must report the amount actually applied")
	return 0


func _test_health_component_death_signal() -> int:
	var profile: FighterProfile = load("res://fighter/profiles/blue_fighter.tres") as FighterProfile
	var state: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var component := FighterHealthComponent.new()
	var bar := ProgressBar.new()
	component.health_bar = bar
	if not component.initialize(state):
		return _fail("Health component initialization")
	var death_count: Array[int] = [0]
	component.died.connect(_increment_death_count.bind(death_count))
	component.take_damage(1000)
	component.take_damage(10)
	var passed: bool = state.current_health == 0 and death_count[0] == 1 and bar.value == 0.0
	component.free()
	bar.free()
	if not passed:
		return _fail("Health component must emit death exactly once")
	return 0
#endregion

#region Helpers
func _increment_death_count(death_count: Array[int]) -> void:
	death_count[0] += 1


func _fail(test_name: String) -> int:
	push_error("FAILED: %s" % test_name)
	return 1
#endregion
