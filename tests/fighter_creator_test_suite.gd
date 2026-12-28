class_name FighterCreatorTestSuite
extends RefCounted
## Deterministic test suite for Phase 5 Fighter Creator graph model, compiler,
## validation rules, profile isolation and custom profile storage.

const TEST_STORAGE_DIR: String = "user://test_fighters_phase5"

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	return [
		_test_graph_compile_and_vertical_ordering(),
		_test_decompile_recompile_round_trip(),
		_test_graph_validation_rejects_invalid_wiring(),
		_test_graph_compile_isolation(),
		_test_profile_store_save_load_delete(),
		_test_profile_store_lists_built_ins(),
	]
#endregion

#region Graph & Compiler Tests
static func _test_graph_compile_and_vertical_ordering() -> Dictionary:
	var graph := EcaGraphData.new()
	var timer_ev: EcaRepeatingTimerEvent = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER,
		"test_timer"
	) as EcaRepeatingTimerEvent
	var act_second: EcaHealAction = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_ACTION_HEAL,
		"heal_second"
	) as EcaHealAction
	var act_first: EcaAccelDashAction = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_ACTION_ACCEL_DASH,
		"dash_first"
	) as EcaAccelDashAction
	var cond_active: EcaStateCondition = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_COND_STATE
	) as EcaStateCondition

	graph.add_node(EcaNodeDefinition.create("ev_1", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER, timer_ev, Vector2(40.0, 40.0)))
	graph.add_node(EcaNodeDefinition.create("act_2", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_HEAL, act_second, Vector2(360.0, 260.0)))
	graph.add_node(EcaNodeDefinition.create("act_1", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_ACCEL_DASH, act_first, Vector2(360.0, 80.0)))
	graph.add_node(EcaNodeDefinition.create("cond_1", EcaNodeDefinition.Category.CONDITION, EcaNodeCatalog.KIND_COND_STATE, cond_active, Vector2(720.0, 80.0)))

	graph.add_connection("ev_1", EcaGraphConnection.PORT_INDEX_DEFAULT, "act_2", EcaGraphConnection.PORT_INDEX_DEFAULT)
	graph.add_connection("ev_1", EcaGraphConnection.PORT_INDEX_DEFAULT, "act_1", EcaGraphConnection.PORT_INDEX_DEFAULT)
	graph.add_connection("act_1", EcaGraphConnection.PORT_INDEX_DEFAULT, "cond_1", EcaGraphConnection.PORT_INDEX_DEFAULT)

	var result: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(graph)
	var ok: bool = (
		result.is_valid()
		and result.events.size() == 1
		and result.events[0].actions.size() == 2
		and result.events[0].actions[0].action_id == "dash_first"
		and result.events[0].actions[0].conditions.size() == 1
		and result.events[0].actions[1].action_id == "heal_second"
		and result.events[0].actions[1].conditions.is_empty()
	)
	return _result(
		"fc_graph_compile",
		"Graph compile & Y ordering",
		ok,
		"Compiled Event -> 2 Actions -> 1 Condition in vertical order" if ok else "Compile errors: %s" % "; ".join(result.errors)
	)


static func _test_decompile_recompile_round_trip() -> Dictionary:
	var simple_action := EcaAccelDashAction.new()
	simple_action.action_id = "test_dash"
	var simple_event := EcaRepeatingTimerEvent.new()
	simple_event.event_id = "test_simple_timer"
	simple_event.actions = [simple_action]

	var cond_active := EcaStateCondition.new()
	cond_active.required_state = FighterStateMachineComponent.State.ACTIVE
	var approach := EcaEnemyDashAction.new()
	approach.action_id = "test_approach"
	approach.conditions = [cond_active]

	var cond_inactive := EcaStateCondition.new()
	cond_inactive.required_state = FighterStateMachineComponent.State.INACTIVE
	var retreat := EcaEnemyDashAction.new()
	retreat.action_id = "test_retreat"
	retreat.conditions = [cond_inactive]

	var branched_event := EcaRepeatingTimerEvent.new()
	branched_event.event_id = "test_branched_timer"
	branched_event.actions = [approach, retreat]

	var branched_graph: EcaGraphData = EcaGraphCompiler.from_events([branched_event])
	var all_ports_default: bool = true
	for conn: EcaGraphConnection in branched_graph.connections:
		if conn.from_port != EcaGraphConnection.PORT_INDEX_DEFAULT or conn.to_port != EcaGraphConnection.PORT_INDEX_DEFAULT:
			all_ports_default = false
			break

	var simple_res: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(EcaGraphCompiler.from_events([simple_event]))
	var branched_res: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(branched_graph)

	var simple_ok: bool = (
		simple_res.is_valid()
		and simple_res.events.size() == 1
		and simple_res.events[0] is EcaRepeatingTimerEvent
		and simple_res.events[0].actions.size() == 1
		and simple_res.events[0].actions[0] is EcaAccelDashAction
	)
	var branched_ok: bool = (
		branched_res.is_valid()
		and branched_res.events.size() == 1
		and branched_res.events[0].actions.size() == 2
		and branched_res.events[0].actions[0].conditions.size() == 1
		and branched_res.events[0].actions[1].conditions.size() == 1
	)
	var ok: bool = all_ports_default and simple_ok and branched_ok
	return _result(
		"fc_round_trip",
		"ECA graph round trip",
		ok,
		"Decompiled and recompiled simple and conditional test graphs" if ok else "Round trip mismatch"
	)


static func _test_graph_validation_rejects_invalid_wiring() -> Dictionary:
	var graph := EcaGraphData.new()
	var death_ev: EcaTriggerEvent = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_EVENT_DEATH,
		"unsafe_death"
	) as EcaTriggerEvent
	var dash: EcaAccelDashAction = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_ACTION_ACCEL_DASH,
		"live_only_dash"
	) as EcaAccelDashAction
	var cond: EcaStateCondition = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_COND_STATE
	) as EcaStateCondition
	graph.add_node(EcaNodeDefinition.create("ev", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_DEATH, death_ev))
	graph.add_node(EcaNodeDefinition.create("act", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_ACCEL_DASH, dash))
	graph.add_node(EcaNodeDefinition.create("cond", EcaNodeDefinition.Category.CONDITION, EcaNodeCatalog.KIND_COND_STATE, cond))

	var bad_category_msg: String = EcaGraphCompiler.can_connect(graph, "ev", EcaGraphConnection.PORT_INDEX_DEFAULT, "cond", EcaGraphConnection.PORT_INDEX_DEFAULT)
	var act_to_cond_ok_msg: String = EcaGraphCompiler.can_connect(graph, "act", EcaGraphConnection.PORT_INDEX_DEFAULT, "cond", EcaGraphConnection.PORT_INDEX_DEFAULT)
	var out_of_bounds_port_msg: String = EcaGraphCompiler.can_connect(graph, "act", 1, "cond", 1)
	graph.add_connection("ev", EcaGraphConnection.PORT_INDEX_DEFAULT, "act", EcaGraphConnection.PORT_INDEX_DEFAULT)
	var second_ev: EcaTriggerEvent = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_EVENT_COLLISION,
		"ev_two"
	) as EcaTriggerEvent
	graph.add_node(EcaNodeDefinition.create("ev2", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_COLLISION, second_ev))
	var multi_parent_msg: String = EcaGraphCompiler.can_connect(graph, "ev2", EcaGraphConnection.PORT_INDEX_DEFAULT, "act", EcaGraphConnection.PORT_INDEX_DEFAULT)

	var compile_res: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(graph)
	var ok: bool = (
		not bad_category_msg.is_empty()
		and act_to_cond_ok_msg.is_empty()
		and not out_of_bounds_port_msg.is_empty()
		and not multi_parent_msg.is_empty()
		and not compile_res.is_valid()
	)
	return _result(
		"fc_validation",
		"Graph invalid wiring & death safety",
		ok,
		"Blocked Event->Condition, multi-parent Action and unsafe DEATH action" if ok else "Validation missed invalid graph wiring"
	)


static func _test_graph_compile_isolation() -> Dictionary:
	var graph := EcaGraphData.new()
	var ev: EcaRepeatingTimerEvent = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER,
		"iso_timer"
	) as EcaRepeatingTimerEvent
	var act: EcaDamageAction = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_ACTION_DAMAGE,
		"iso_dmg"
	) as EcaDamageAction
	act.amount = 25
	graph.add_node(EcaNodeDefinition.create("ev", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER, ev))
	graph.add_node(EcaNodeDefinition.create("act", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_DAMAGE, act))
	graph.add_connection("ev", EcaGraphConnection.PORT_INDEX_DEFAULT, "act", EcaGraphConnection.PORT_INDEX_DEFAULT)

	var result: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(graph)
	var compiled_act: EcaDamageAction = result.events[0].actions[0] as EcaDamageAction if result.is_valid() and not result.events.is_empty() and not result.events[0].actions.is_empty() else null
	var ok: bool = false
	if compiled_act != null:
		compiled_act.amount = 99
		ok = act.amount == 25
	return _result(
		"fc_isolation",
		"Compiled event resource isolation",
		ok,
		"Mutating compiled action did not affect source EcaGraphData" if ok else "Compiled resource shared state with graph node"
	)
#endregion

#region Storage Tests
static func _test_profile_store_save_load_delete() -> Dictionary:
	var expected_id: String = "phase5_roundtrip_bot"
	var expected_hp: int = 185
	var expected_damage: int = 22
	var profile: FighterProfile = FighterProfileStore.create_default_profile()
	profile.profile_id = expected_id
	profile.display_name = "Phase 5 Bot"
	profile.max_health = expected_hp
	profile.contact_damage = expected_damage

	var graph := EcaGraphData.new()
	var ev: EcaRepeatingTimerEvent = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER,
		"p5_timer"
	) as EcaRepeatingTimerEvent
	var act: EcaAccelDashAction = EcaNodeCatalog.create_default_resource(
		EcaNodeCatalog.KIND_ACTION_ACCEL_DASH,
		"p5_dash"
	) as EcaAccelDashAction
	graph.add_node(EcaNodeDefinition.create("ev_1", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER, ev, Vector2(50.0, 60.0)))
	graph.add_node(EcaNodeDefinition.create("act_1", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_ACCEL_DASH, act, Vector2(370.0, 60.0)))
	graph.add_connection("ev_1", EcaGraphConnection.PORT_INDEX_DEFAULT, "act_1", EcaGraphConnection.PORT_INDEX_DEFAULT)

	var compiled: EcaGraphCompiler.CompileResult = EcaGraphCompiler.compile(graph)
	profile.eca_events = compiled.events

	var save_err: String = FighterProfileStore.save_custom_profile(profile, graph, TEST_STORAGE_DIR)
	var listed: Array[FighterProfileStore.ProfileEntry] = FighterProfileStore.list_profiles(TEST_STORAGE_DIR)
	var found: FighterProfileStore.ProfileEntry = null
	for entry: FighterProfileStore.ProfileEntry in listed:
		if entry.is_custom and entry.profile_id == expected_id:
			found = entry
			break
	var loaded_graph: EcaGraphData = FighterProfileStore.load_custom_graph(expected_id, TEST_STORAGE_DIR)
	var deleted: bool = FighterProfileStore.delete_custom_profile(expected_id, TEST_STORAGE_DIR)
	DirAccess.remove_absolute(TEST_STORAGE_DIR.path_join(FighterProfileStore.GRAPHS_SUBDIR))
	DirAccess.remove_absolute(TEST_STORAGE_DIR)

	var ok: bool = (
		save_err.is_empty()
		and found != null
		and found.profile != null
		and found.profile.max_health == expected_hp
		and found.profile.contact_damage == expected_damage
		and found.profile.eca_events.size() == compiled.events.size()
		and loaded_graph != null
		and loaded_graph.nodes.size() == graph.nodes.size()
		and loaded_graph.connections.size() == graph.connections.size()
		and deleted
	)
	return _result(
		"fc_store_roundtrip",
		"Profile & graph save/load/delete",
		ok,
		"Saved, listed, reloaded graph layout and cleaned up test profile" if ok else "Storage round trip failed: %s" % save_err
	)


static func _test_profile_store_lists_built_ins() -> Dictionary:
	var entries: Array[FighterProfileStore.ProfileEntry] = FighterProfileStore.list_profiles(TEST_STORAGE_DIR)
	var built_in_count: int = 0
	var all_valid: bool = true
	for entry: FighterProfileStore.ProfileEntry in entries:
		if entry.is_custom:
			continue
		built_in_count += 1
		if entry.profile == null or entry.profile_id.strip_edges().is_empty() or entry.display_name.strip_edges().is_empty():
			all_valid = false
	var ok: bool = built_in_count > 0 and all_valid
	return _result(
		"fc_store_builtins",
		"Profile store built-in discovery",
		ok,
		"Discovered %d valid built-in profile(s)" % built_in_count if ok else "Built-in profile discovery returned invalid or empty results"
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
