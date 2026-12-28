class_name EcaTestSuite
extends RefCounted
## Deterministic test suite for Phase 4 state machine, hitbox-safe appearance fitting,
## Event->Action->Condition ECA framework, and Past Bot / Future Bot profiles.

const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const PAST_BOT_PATH: String = "res://fighter/profiles/past_bot.tres"
const FUTURE_BOT_PATH: String = "res://fighter/profiles/future_bot.tres"

#region Helper Recording Action
class _RecordAction:
	extends EcaAction
	var log_ref: Array[String]
	var label: String
	var allow_dead: bool

	func _init(p_log: Array[String], p_label: String, p_allow_dead: bool = false) -> void:
		action_id = p_label
		log_ref = p_log
		label = p_label
		allow_dead = p_allow_dead

	func _perform(_context: EcaContext) -> bool:
		log_ref.append(label)
		return true

	func allows_post_death() -> bool:
		return allow_dead
#endregion

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	return [
		_test_state_machine_cooldown_transitions(),
		_test_appearance_variant_swap_and_hitbox_fit(),
		_test_eca_validation_rejects_invalid_graphs(),
		_test_eca_ordering_builtin_before_custom(),
		_test_eca_reentrancy_guard(),
		_test_eca_post_death_snapshot_survival(),
		_test_eca_core_health_condition_and_actions(),
		_test_past_bot_profile_and_accel_dash(),
		_test_future_bot_profile_and_enemy_dash_states(),
		_test_eca_runner_cleanup_and_profile_isolation(),
	]
#endregion

#region State Machine & Appearance Tests
static func _test_state_machine_cooldown_transitions() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var past_profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var future_profile: FighterProfile = load(FUTURE_BOT_PATH) as FighterProfile
	var past_bot := fighter_scene.instantiate() as Fighter
	var future_bot := fighter_scene.instantiate() as Fighter
	var past_ok: bool = past_bot.initialize(past_profile)
	var future_ok: bool = future_bot.initialize(future_profile)
	var transitions: Array[int] = []
	future_bot.state_machine_component.state_changed.connect(func(new_state: FighterStateMachineComponent.State, _prev: FighterStateMachineComponent.State) -> void:
		transitions.append(int(new_state))
	)
	var initial_active: bool = future_bot.state_machine_component.is_active() and past_bot.state_machine_component.is_active()
	past_bot.collision_component.start_cooldown()
	var past_stays_active: bool = past_bot.state_machine_component.is_active() and not past_bot.collision_component.is_on_cooldown()
	future_bot.collision_component.start_cooldown()
	var future_inactive: bool = future_bot.state_machine_component.is_inactive() and future_bot.collision_component.is_on_cooldown()
	future_bot.collision_component.finish_cooldown()
	var future_active_again: bool = future_bot.state_machine_component.is_active() and not future_bot.collision_component.is_on_cooldown()
	var transitions_ok: bool = transitions.size() == 2 and transitions[0] == int(FighterStateMachineComponent.State.INACTIVE) and transitions[1] == int(FighterStateMachineComponent.State.ACTIVE)
	past_bot.free()
	future_bot.free()
	var ok: bool = past_ok and future_ok and initial_active and past_stays_active and future_inactive and future_active_again and transitions_ok
	return _result(
		"state_machine_cooldown",
		"State machine cooldown gating",
		ok,
		"Past Bot stayed ACTIVE at 0s cooldown; Future Bot toggled INACTIVE/ACTIVE" if ok else "State transitions failed"
	)


static func _test_appearance_variant_swap_and_hitbox_fit() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var future_profile: FighterProfile = load(FUTURE_BOT_PATH) as FighterProfile
	var past_profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var future_bot := fighter_scene.instantiate() as Fighter
	var past_bot := fighter_scene.instantiate() as Fighter
	var init_ok: bool = future_bot.initialize(future_profile) and past_bot.initialize(past_profile)
	var radius: float = future_bot.appearance_component.get_hitbox_radius()
	var idle_tex_ok: bool = future_bot.fighter_sprite.texture == future_profile.appearance_texture
	var idle_fit_ok: bool = _sprite_fits_within_radius(future_bot.fighter_sprite, radius) and _sprite_fits_within_radius(past_bot.fighter_sprite, radius)
	future_bot.collision_component.start_cooldown()
	var thinking_tex_ok: bool = future_bot.fighter_sprite.texture == future_profile.inactive_texture
	var thinking_fit_ok: bool = _sprite_fits_within_radius(future_bot.fighter_sprite, radius)
	past_bot.free()
	future_bot.free()
	var ok: bool = init_ok and idle_tex_ok and thinking_tex_ok and idle_fit_ok and thinking_fit_ok
	return _result(
		"appearance_hitbox_fit",
		"Sprite variants & hitbox fit",
		ok,
		"Swapped idle/thinking textures and kept sprites inside %.1fpx radius" % radius if ok else "Sprite swap or hitbox fit failed"
	)


static func _sprite_fits_within_radius(sprite: Sprite2D, hitbox_radius: float) -> bool:
	if sprite == null or sprite.texture == null:
		return false
	var texture: Texture2D = sprite.texture
	var tex_size: Vector2 = texture.get_size()
	var tex_center: Vector2 = tex_size * 0.5
	var image: Image = texture.get_image()
	if image != null and not image.is_empty() and not image.is_compressed():
		var used_rect: Rect2i = image.get_used_rect()
		var end_x: int = used_rect.position.x + used_rect.size.x
		var end_y: int = used_rect.position.y + used_rect.size.y
		for y: int in range(used_rect.position.y, end_y):
			for x: int in range(used_rect.position.x, end_x):
				if image.get_pixel(x, y).a > 0.06:
					var local_pos: Vector2 = (Vector2(float(x) + 0.5, float(y) + 0.5) - tex_center + sprite.offset) * sprite.scale
					if local_pos.length() > hitbox_radius + 0.01:
						return false
		return true
	var corners: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(tex_size.x, 0.0),
		Vector2(0.0, tex_size.y),
		tex_size,
	]
	for corner: Vector2 in corners:
		var local_pos: Vector2 = (corner - tex_center + sprite.offset) * sprite.scale
		if local_pos.length() > hitbox_radius + 0.01:
			return false
	return true
#endregion

#region ECA Core Tests
static func _test_eca_validation_rejects_invalid_graphs() -> Dictionary:
	var empty_event := EcaTriggerEvent.new()
	empty_event.event_id = "empty_event"
	var bad_timer := EcaRepeatingTimerEvent.new()
	bad_timer.event_id = "bad_timer"
	bad_timer.interval_seconds = 0.0
	bad_timer.actions = [EcaAccelDashAction.new()]
	var unsafe_death := EcaTriggerEvent.new()
	unsafe_death.event_id = "unsafe_death"
	unsafe_death.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
	unsafe_death.actions = [EcaAccelDashAction.new()]
	var null_cond_action := EcaAccelDashAction.new()
	null_cond_action.conditions = [null]
	var bad_cond_event := EcaTriggerEvent.new()
	bad_cond_event.event_id = "null_cond"
	bad_cond_event.actions = [null_cond_action]
	var errors: PackedStringArray = EcaEventValidator.validate_all([null, empty_event, bad_timer, unsafe_death, bad_cond_event])
	var ok: bool = errors.size() >= 5
	return _result(
		"eca_validation",
		"ECA invalid graph rejection",
		ok,
		"Rejected null, empty, zero-interval, unsafe-death and null-condition events" if ok else "Validation missed invalid ECA entries"
	)


static func _test_eca_ordering_builtin_before_custom() -> Dictionary:
	var log: Array[String] = []
	var custom_low := EcaTriggerEvent.new()
	custom_low.event_id = "custom_low"
	custom_low.origin = EcaEvent.Origin.CUSTOM
	custom_low.priority = 5
	custom_low.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	custom_low.actions = [_RecordAction.new(log, "custom_low")]

	var custom_high := EcaTriggerEvent.new()
	custom_high.event_id = "custom_high"
	custom_high.origin = EcaEvent.Origin.CUSTOM
	custom_high.priority = 50
	custom_high.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	custom_high.actions = [_RecordAction.new(log, "custom_high_a"), _RecordAction.new(log, "custom_high_b")]

	var built_in := EcaTriggerEvent.new()
	built_in.event_id = "built_in"
	built_in.origin = EcaEvent.Origin.BUILT_IN
	built_in.priority = 1
	built_in.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	built_in.actions = [_RecordAction.new(log, "built_in")]

	var context := EcaContext.new()
	context.event_type = EcaEvent.EventType.BATTLE_START
	EcaExecutor.execute_event_type([custom_low, custom_high, built_in], context)
	var ok: bool = log == ["built_in", "custom_high_a", "custom_high_b", "custom_low"]
	return _result(
		"eca_ordering",
		"ECA origin & priority ordering",
		ok,
		"BUILT_IN ran before CUSTOM, then descending priority and action order" if ok else "Unexpected execution order: %s" % [str(log)]
	)


static func _test_eca_reentrancy_guard() -> Dictionary:
	var log: Array[String] = []
	var event := EcaTriggerEvent.new()
	event.event_id = "reentrant"
	event.actions = [_RecordAction.new(log, "ran")]
	var blocked_ctx := EcaContext.new()
	blocked_ctx.event_type = EcaEvent.EventType.BATTLE_START
	blocked_ctx.execution_depth = EcaExecutor.MAX_EXECUTION_DEPTH
	var executed_blocked: int = EcaExecutor.execute_event_type([event], blocked_ctx)
	var allowed_ctx := EcaContext.new()
	allowed_ctx.event_type = EcaEvent.EventType.BATTLE_START
	allowed_ctx.execution_depth = EcaExecutor.MAX_EXECUTION_DEPTH - 1
	var executed_allowed: int = EcaExecutor.execute_event_type([event], allowed_ctx)
	var ok: bool = executed_blocked == 0 and executed_allowed == 1 and log.size() == 1
	return _result(
		"eca_reentrancy",
		"ECA reentrancy depth guard",
		ok,
		"Blocked execution at depth %d and allowed below limit" % EcaExecutor.MAX_EXECUTION_DEPTH if ok else "Reentrancy guard failed"
	)


static func _test_eca_post_death_snapshot_survival() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(fighter, "eca_battle", "past_slot")
	fighter.free()
	var bus: BattleEventBus = BattleEventBus.create_for_battle("eca_battle")
	var bus_events: Array[String] = []
	bus.eca_rule_executed.connect(func(_id: String, _ev: String, rule_id: String) -> void: bus_events.append(rule_id))
	var log: Array[String] = []
	var live_only := _RecordAction.new(log, "live_only", false)
	var safe_post := _RecordAction.new(log, "safe_post", true)
	var death_event: EcaEvent = EcaBuiltInEvents.create_post_death_pulse_event()
	death_event.actions.append(live_only)
	death_event.actions.append(safe_post)
	var context: EcaContext = EcaContext.for_death_snapshot(snap, bus)
	EcaExecutor.execute_event_type([death_event], context)
	bus.clear_all_connections()
	var ok: bool = not is_instance_valid(fighter) and log == ["safe_post"] and bus_events == ["built_in_post_death_pulse"]
	return _result(
		"eca_post_death",
		"ECA post-death snapshot safety",
		ok,
		"Skipped live-only action and emitted pulse from surviving snapshot" if ok else "Post-death safety check failed"
	)


static func _test_eca_core_health_condition_and_actions() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var owner := fighter_scene.instantiate() as Fighter
	var target := fighter_scene.instantiate() as Fighter
	owner.initialize(profile)
	target.initialize(profile)
	target.position = Vector2(100.0, 0.0)
	var ctx: EcaContext = EcaContext.for_fighter(owner, EcaEvent.EventType.COLLISION, "core_test", null, Callable(), target)
	var dmg := EcaDamageAction.new()
	dmg.target_mode = EcaDamageAction.TargetMode.TARGET
	dmg.amount = 30
	var dmg_ok: bool = dmg.execute(ctx) and target.runtime_state.current_health == 90
	var self_dmg := EcaDamageAction.new()
	self_dmg.target_mode = EcaDamageAction.TargetMode.SELF
	self_dmg.amount = 60
	var half_hp := EcaHealthCondition.new()
	half_hp.comparison = EcaHealthCondition.Comparison.LESS_OR_EQUAL
	half_hp.threshold = 0.5
	half_hp.use_ratio = true
	var heal := EcaHealAction.new()
	heal.target_mode = EcaHealAction.TargetMode.SELF
	heal.amount = 20
	heal.conditions = [half_hp]
	var heal_blocked: bool = not heal.execute(ctx)
	self_dmg.execute(ctx)
	var heal_ok: bool = heal.execute(ctx) and owner.runtime_state.current_health == 80
	var impulse := EcaImpulseAction.new()
	impulse.target_mode = EcaImpulseAction.TargetMode.TARGET
	impulse.impulse_magnitude = 120.0
	var impulse_ok: bool = impulse.execute(ctx)
	var ok: bool = dmg_ok and heal_blocked and heal_ok and impulse_ok
	owner.free()
	target.free()
	return _result(
		"eca_core_actions",
		"ECA health condition & actions",
		ok,
		"Damage, conditional heal (<=50% HP) and impulse executed cleanly" if ok else "Core ECA action/condition failed"
	)
#endregion

#region Past Bot & Future Bot Tests
static func _test_past_bot_profile_and_accel_dash() -> Dictionary:
	var profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var fighter := fighter_scene.instantiate() as Fighter
	var init_ok: bool = fighter.initialize(profile)
	var stats_ok: bool = (
		profile != null
		and profile.contact_cooldown == 0.0
		and profile.eca_events.size() == 1
		and profile.eca_events[0] is EcaRepeatingTimerEvent
		and profile.eca_events[0].actions.size() == 1
		and profile.eca_events[0].actions[0] is EcaAccelDashAction
	)
	fighter.linear_velocity = Vector2(100.0, 0.0)
	var timer_ev: EcaRepeatingTimerEvent = profile.eca_events[0] as EcaRepeatingTimerEvent
	fighter.eca_runner_component.tick_timers(timer_ev.interval_seconds)
	var accel_ok: bool = is_equal_approx(fighter.linear_velocity.x, 280.0) and is_equal_approx(fighter.linear_velocity.y, 0.0)
	fighter.free()
	var ok: bool = init_ok and stats_ok and accel_ok
	return _result(
		"past_bot_eca",
		"Past Bot profile & Accel Dash",
		ok,
		"0s cooldown; timer dash accelerated velocity 100 -> 280 px/s" if ok else "Past Bot profile or dash failed"
	)


static func _test_future_bot_profile_and_enemy_dash_states() -> Dictionary:
	var profile: FighterProfile = load(FUTURE_BOT_PATH) as FighterProfile
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var future_bot := fighter_scene.instantiate() as Fighter
	var enemy := fighter_scene.instantiate() as Fighter
	var past_profile: FighterProfile = load(PAST_BOT_PATH) as FighterProfile
	var init_ok: bool = future_bot.initialize(profile) and enemy.initialize(past_profile)
	future_bot.position = Vector2.ZERO
	enemy.position = Vector2(200.0, 0.0)
	var roster_cb: Callable = func(_req: Fighter) -> Array[Fighter]: return [enemy]
	future_bot.set_battle_services(null, roster_cb)
	var stats_ok: bool = (
		profile != null
		and profile.contact_cooldown >= 3.5
		and profile.contact_damage > past_profile.contact_damage
		and profile.eca_events.size() == 1
		and profile.eca_events[0].actions.size() == 2
		and profile.appearance_texture != null
		and profile.inactive_texture != null
		and profile.appearance_texture != profile.inactive_texture
	)
	var timer_ev: EcaRepeatingTimerEvent = profile.eca_events[0] as EcaRepeatingTimerEvent
	future_bot.linear_velocity = Vector2.ZERO
	future_bot.eca_runner_component.tick_timers(timer_ev.interval_seconds)
	var home_ok: bool = future_bot.linear_velocity.x > 0.0
	future_bot.linear_velocity = Vector2.ZERO
	future_bot.collision_component.start_cooldown()
	future_bot.eca_runner_component.tick_timers(timer_ev.interval_seconds)
	var flee_ok: bool = future_bot.linear_velocity.x < 0.0
	future_bot.free()
	enemy.free()
	var ok: bool = init_ok and stats_ok and home_ok and flee_ok
	return _result(
		"future_bot_eca",
		"Future Bot homing & fleeing",
		ok,
		"Homed toward enemy when ACTIVE and fled when INACTIVE (~4s CD)" if ok else "Future Bot state-gated dash failed"
	)


static func _test_eca_runner_cleanup_and_profile_isolation() -> Dictionary:
	var profile: FighterProfile = load(FUTURE_BOT_PATH) as FighterProfile
	var original_event_count: int = profile.eca_events.size()
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var fighter_a := fighter_scene.instantiate() as Fighter
	var fighter_b := fighter_scene.instantiate() as Fighter
	fighter_a.initialize(profile)
	fighter_b.initialize(profile)
	var isolated_arrays: bool = fighter_a.runtime_state.eca_events.size() == original_event_count
	fighter_a.runtime_state.eca_events.clear()
	var profile_untouched: bool = profile.eca_events.size() == original_event_count and fighter_b.runtime_state.eca_events.size() == original_event_count
	fighter_a.eca_runner_component.cleanup()
	var cleaned_ok: bool = not fighter_a.eca_runner_component.is_initialized() and fighter_a.eca_runner_component.get_timer_event_count() == 0
	fighter_a.free()
	fighter_b.free()
	var ok: bool = isolated_arrays and profile_untouched and cleaned_ok
	return _result(
		"eca_cleanup_isolation",
		"ECA cleanup & profile isolation",
		ok,
		"Runtime ECA arrays isolated and runner cleared timers on cleanup" if ok else "ECA isolation or cleanup failed"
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
