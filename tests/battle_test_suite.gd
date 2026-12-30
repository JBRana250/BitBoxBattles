class_name BattleTestSuite
extends RefCounted
## Deterministic test suite for Phase 2 fighter foundation and Phase 3 battle infrastructure.
## Returns structured results so both headless test_runner.gd and debug UI can display them.

const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const BLUE_FIGHTER_PATH: String = "res://fighter/profiles/test/blue_fighter.tres"
const RED_FIGHTER_PATH: String = "res://fighter/profiles/test/red_fighter.tres"

const FIGHTER_SIDE_HUD_PATH: String = "res://battle/Components/FighterSideHud/fighter_side_hud.tscn"

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	var results: Array[Dictionary] = [
		_test_runtime_state_isolation(),
		_test_runtime_health_bounds(),
		_test_health_component_death_signal(),
		_test_event_bus_isolation_and_cleanup(),
		_test_death_snapshot_survives_fighter_deletion(),
		_test_lifecycle_death_ordering_and_victory(),
		_test_lifecycle_draw_and_reset_cleanup(),
		_test_separate_battles_isolated(),
		_test_fighter_side_hud_updates_and_cleanup(),
	]
	results.append_array(EcaTestSuite.run_all())
	results.append_array(FighterCreatorTestSuite.run_all())
	results.append_array(PersistenceTestSuite.run_all())
	results.append_array(PresentationTestSuite.run_all())
	results.append_array(BarracksTestSuite.run_all())
	return results
#endregion

#region Phase 2 Tests
static func _test_runtime_state_isolation() -> Dictionary:
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var first: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var second: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var ok: bool = first != null and second != null and first != second
	if ok:
		var original_max: int = profile.max_health
		var damage: int = maxi(1, int(round(float(original_max) * 0.35)))
		var before_first: int = first.current_health
		var before_second: int = second.current_health
		var applied: int = first.apply_damage(damage)
		ok = (
			applied > 0
			and first.current_health < before_first
			and second.current_health == before_second
			and profile.max_health == original_max
		)
	return _result(
		"runtime_isolation",
		"Runtime state isolation",
		ok,
		"Damage stayed isolated to one runtime state; sibling and profile unchanged" if ok else "State leaked across instances"
	)


static func _test_runtime_health_bounds() -> Dictionary:
	var profile: FighterProfile = load(RED_FIGHTER_PATH) as FighterProfile
	var state: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var living: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	if state == null or living == null:
		return _result("health_bounds", "Health clamping & bounds", false, "Runtime state creation failed")
	var max_hp: int = profile.max_health
	var overkill: int = max_hp + 500
	var chip_damage: int = maxi(2, int(round(float(max_hp) * 0.3)))
	var heal_amount: int = maxi(1, int(round(float(chip_damage) * 0.4)))
	var lethal_applied: int = state.apply_damage(overkill)
	var dead_heal: int = state.apply_healing(heal_amount)
	var overheal_at_full: int = living.apply_healing(heal_amount)
	var partial_damage: int = living.apply_damage(chip_damage)
	var partial_heal: int = living.apply_healing(heal_amount)
	var ok: bool = (
		lethal_applied == max_hp
		and state.current_health == 0
		and not state.is_alive
		and dead_heal == 0
		and overheal_at_full == 0
		and living.current_health > 0
		and living.current_health < max_hp
		and partial_damage > 0
		and partial_heal > 0
	)
	return _result(
		"health_bounds",
		"Health clamping & bounds",
		ok,
		"Clamped lethal damage, blocked dead heal & overheal, allowed partial heal" if ok else "Health bound check failed"
	)


static func _test_health_component_death_signal() -> Dictionary:
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var state: FighterRuntimeState = FighterRuntimeState.create_from_profile(profile)
	var component := FighterHealthComponent.new()
	var death_count: Array[int] = [0]
	var last_health: Array[int] = [-1]
	component.health_changed.connect(func(current: int, _maximum: int) -> void: last_health[0] = current)
	var ok: bool = component.initialize(state)
	if ok:
		component.died.connect(func() -> void: death_count[0] += 1)
		var overkill: int = profile.max_health + 500
		component.take_damage(overkill)
		component.take_damage(10)
		ok = state.current_health == 0 and death_count[0] == 1 and last_health[0] == 0
	component.free()
	return _result(
		"single_death_signal",
		"Single death notification",
		ok,
		"Health component emitted died once & health_changed reached 0" if ok else "Health component death emission failed"
	)
#endregion

#region Phase 3 Tests
static func _test_event_bus_isolation_and_cleanup() -> Dictionary:
	var bus_a: BattleEventBus = BattleEventBus.create_for_battle("battle_a")
	var bus_b: BattleEventBus = BattleEventBus.create_for_battle("battle_b")
	var count_a: Array[int] = [0]
	var count_b: Array[int] = [0]
	bus_a.battle_started.connect(func(_id: String, _n: int) -> void: count_a[0] += 1)
	bus_b.battle_started.connect(func(_id: String, _n: int) -> void: count_b[0] += 1)
	bus_a.battle_started.emit("battle_a", 2)
	var isolated: bool = count_a[0] == 1 and count_b[0] == 0
	bus_a.clear_all_connections()
	bus_a.battle_started.emit("battle_a", 2)
	var cleaned: bool = count_a[0] == 1 and bus_a.get_total_connection_count() == 0
	bus_b.clear_all_connections()
	var ok: bool = isolated and cleaned
	return _result(
		"bus_isolation",
		"EventBus scoping & cleanup",
		ok,
		"Zero cross-talk; clear_all_connections left 0 listeners" if ok else "EventBus leaked"
	)


static func _test_death_snapshot_survives_fighter_deletion() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.name = "snapshot_test_fighter"
	fighter.position = Vector2(128.0, -64.0)
	fighter.runtime_state = FighterRuntimeState.create_from_profile(profile)
	fighter.profile = profile
	var snapshot: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(fighter, "battle_snap", "slot_a")
	fighter.free()
	var ok: bool = (
		snapshot != null
		and not is_instance_valid(fighter)
		and snapshot.battle_id == "battle_snap"
		and snapshot.fighter_id == "slot_a"
		and snapshot.death_position == Vector2(128.0, -64.0)
		and snapshot.profile_id == profile.profile_id
	)
	return _result(
		"snapshot_survival",
		"Post-death snapshot survival",
		ok,
		"Snapshot kept position & profile metadata after queue_free()" if ok else "Snapshot missing data after deletion"
	)


static func _test_lifecycle_death_ordering_and_victory() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_FIGHTER_PATH) as FighterProfile
	var fighter_blue := fighter_scene.instantiate() as Fighter
	fighter_blue.runtime_state = FighterRuntimeState.create_from_profile(blue_profile)
	var fighter_red := fighter_scene.instantiate() as Fighter
	fighter_red.runtime_state = FighterRuntimeState.create_from_profile(red_profile)
	var bus: BattleEventBus = BattleEventBus.create_for_battle("battle_order")
	var lifecycle := BattleLifecycle.new()
	lifecycle.initialize("battle_order", bus)
	var order: Array[String] = []
	bus.fighter_died.connect(func(_s: FighterDeathSnapshot) -> void: order.append("died"))
	bus.battle_ended.connect(func(_r: BattleResult) -> void: order.append("ended"))
	lifecycle.start({"blue": fighter_blue, "red": fighter_red})
	var red_snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(fighter_red, "battle_order", "red")
	lifecycle.register_death_snapshot(red_snap, "red")
	var result: BattleResult = lifecycle.get_last_result()
	var ok: bool = (
		order.size() == 2
		and order[0] == "died"
		and order[1] == "ended"
		and result != null
		and result.outcome == BattleResult.Outcome.VICTORY
		and result.winner_fighter_id == "blue"
	)
	lifecycle.cleanup()
	bus.clear_all_connections()
	lifecycle.free()
	fighter_blue.free()
	fighter_red.free()
	return _result(
		"death_ordering",
		"Death ordering & victory",
		ok,
		"fighter_died emitted strictly before battle_ended; Blue won" if ok else "Wrong event ordering"
	)


static func _test_lifecycle_draw_and_reset_cleanup() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var fighter_a := fighter_scene.instantiate() as Fighter
	fighter_a.runtime_state = FighterRuntimeState.create_from_profile(profile)
	var bus: BattleEventBus = BattleEventBus.create_for_battle("battle_reset")
	var lifecycle := BattleLifecycle.new()
	lifecycle.initialize("battle_reset", bus)
	lifecycle.start({"a": fighter_a})
	var snap_a: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(fighter_a, "battle_reset", "a")
	lifecycle.register_death_snapshot(snap_a, "a")
	var draw_ok: bool = lifecycle.get_last_result() != null and lifecycle.get_last_result().outcome == BattleResult.Outcome.DRAW
	lifecycle.cleanup()
	var clean_ok: bool = lifecycle.get_active_fighter_count() == 0 and lifecycle.get_state() == BattleLifecycle.State.CLEANED_UP
	var rematch_ok: bool = lifecycle.start({"a_rematch": fighter_a}) and lifecycle.get_active_fighter_count() == 1 and lifecycle.get_last_result() == null
	lifecycle.cleanup()
	bus.clear_all_connections()
	lifecycle.free()
	fighter_a.free()
	var ok: bool = draw_ok and clean_ok and rematch_ok
	return _result(
		"draw_rematch",
		"Draw & clean rematch",
		ok,
		"DRAW verified; reset cleared state before rematch" if ok else "Stale state found after reset"
	)


static func _test_separate_battles_isolated() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_FIGHTER_PATH) as FighterProfile
	var b1_blue := fighter_scene.instantiate() as Fighter
	var b1_red := fighter_scene.instantiate() as Fighter
	var b2_blue := fighter_scene.instantiate() as Fighter
	var b2_red := fighter_scene.instantiate() as Fighter
	b1_blue.runtime_state = FighterRuntimeState.create_from_profile(blue_profile)
	b1_red.runtime_state = FighterRuntimeState.create_from_profile(red_profile)
	b2_blue.runtime_state = FighterRuntimeState.create_from_profile(blue_profile)
	b2_red.runtime_state = FighterRuntimeState.create_from_profile(red_profile)

	var bus_one: BattleEventBus = BattleEventBus.create_for_battle("arena_one")
	var bus_two: BattleEventBus = BattleEventBus.create_for_battle("arena_two")
	var life_one := BattleLifecycle.new()
	var life_two := BattleLifecycle.new()
	life_one.initialize("arena_one", bus_one)
	life_two.initialize("arena_two", bus_two)
	life_one.start({"blue": b1_blue, "red": b1_red})
	life_two.start({"blue": b2_blue, "red": b2_red})

	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(b1_red, "arena_one", "red")
	life_one.register_death_snapshot(snap, "red")
	var ok: bool = (
		life_one.get_state() == BattleLifecycle.State.ENDED
		and life_two.get_state() == BattleLifecycle.State.RUNNING
		and life_two.get_active_fighter_count() == 2
	)

	life_one.cleanup()
	life_two.cleanup()
	bus_one.clear_all_connections()
	bus_two.clear_all_connections()
	life_one.free()
	life_two.free()
	b1_blue.free()
	b1_red.free()
	b2_blue.free()
	b2_red.free()
	return _result(
		"separate_battles",
		"Parallel battle isolation",
		ok,
		"Ending Arena 1 left Arena 2 running with 2 fighters" if ok else "State leaked across battles"
	)


static func _test_fighter_side_hud_updates_and_cleanup() -> Dictionary:
	var hud_scene: PackedScene = load(FIGHTER_SIDE_HUD_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var hud := hud_scene.instantiate() as FighterSideHud
	var bus: BattleEventBus = BattleEventBus.create_for_battle("battle_hud")
	var bound: bool = hud.bind_to_battle(bus, "blue_slot", profile)
	var max_hp: int = profile.max_health
	var mid_hp: int = maxi(1, int(round(float(max_hp) * 0.65)))
	var other_hp: int = maxi(0, mid_hp - 25)
	bus.fighter_health_changed.emit("blue_slot", mid_hp, max_hp)
	var hp_updated: bool = is_equal_approx(hud.health_bar.value, float(mid_hp)) and hud.health_label.text == "%d/%d HP" % [mid_hp, max_hp]
	bus.fighter_health_changed.emit("other_slot", other_hp, max_hp)
	var filtered: bool = is_equal_approx(hud.health_bar.value, float(mid_hp))
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.new()
	snap.battle_id = "battle_hud"
	snap.fighter_id = "blue_slot"
	bus.fighter_died.emit(snap)
	var ko_ok: bool = hud.is_ko() and hud.health_bar.value == 0.0 and hud.health_label.text.begins_with("KO")
	hud.clear_binding()
	var cleaned: bool = bus.get_total_connection_count() == 0
	hud.free()
	var ok: bool = bound and hp_updated and filtered and ko_ok and cleaned
	return _result(
		"side_hud_lifecycle",
		"Side HUD updates & cleanup",
		ok,
		"HUD tracked slot HP/KO and left 0 listeners on clear" if ok else "Side HUD failed update or cleanup check"
	)
#endregion

#region Helpers
static func _result(id: String, test_name: String, passed: bool, detail: String) -> Dictionary:
	return {
		"id": id,
		"name": test_name,
		"passed": passed,
		"detail": detail,
	}
#endregion
