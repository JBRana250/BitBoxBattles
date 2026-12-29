class_name EcaTestSuite
extends RefCounted
## Deterministic test suite for Phase 4 state machine, hitbox-safe appearance fitting,
## and Event->Action->Condition ECA mechanics using dedicated test-only fighter profiles.

const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const TEST_TEXTURE_A_PATH: String = "res://assets/fighters/test/fighter_blue.svg"
const TEST_TEXTURE_B_PATH: String = "res://assets/fighters/test/fighter_red.svg"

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
		_test_accel_dash_increases_velocity(),
		_test_enemy_dash_state_gating(),
		_test_eca_runner_cleanup_and_profile_isolation(),
	]
#endregion

#region Test Profile Builders
static func _make_test_profile(
	profile_id: String,
	cooldown: float = 0.5,
	use_distinct_inactive_texture: bool = false,
	events: Array[EcaEvent] = []
) -> FighterProfile:
	var profile := FighterProfile.new()
	profile.profile_id = profile_id
	profile.display_name = profile_id.capitalize()
	profile.max_health = 100
	profile.mass = 1.0
	profile.contact_damage = 10
	profile.contact_knockback = 120.0
	profile.contact_cooldown = cooldown
	profile.appearance_texture = load(TEST_TEXTURE_A_PATH) as Texture2D
	if use_distinct_inactive_texture:
		profile.inactive_texture = load(TEST_TEXTURE_B_PATH) as Texture2D
	profile.eca_events = events
	return profile


static func _make_accel_dash_event(interval: float = 0.45, dash_speed: float = 200.0, max_speed: float = 900.0) -> EcaRepeatingTimerEvent:
	var dash := EcaAccelDashAction.new()
	dash.action_id = "test_accel_dash"
	dash.dash_speed = dash_speed
	dash.max_speed = max_speed

	var timer_ev := EcaRepeatingTimerEvent.new()
	timer_ev.event_id = "test_accel_timer"
	timer_ev.interval_seconds = interval
	timer_ev.actions = [dash]
	return timer_ev


static func _make_state_gated_enemy_dash_event(interval: float = 0.45, dash_speed: float = 220.0) -> EcaRepeatingTimerEvent:
	var active_cond := EcaStateCondition.new()
	active_cond.required_state = FighterStateMachineComponent.State.ACTIVE
	var approach := EcaEnemyDashAction.new()
	approach.action_id = "test_approach"
	approach.dash_speed = dash_speed
	approach.conditions = [active_cond]

	var inactive_cond := EcaStateCondition.new()
	inactive_cond.required_state = FighterStateMachineComponent.State.INACTIVE
	var retreat := EcaEnemyDashAction.new()
	retreat.action_id = "test_retreat"
	retreat.dash_speed = -dash_speed
	retreat.conditions = [inactive_cond]

	var timer_ev := EcaRepeatingTimerEvent.new()
	timer_ev.event_id = "test_enemy_dash_timer"
	timer_ev.interval_seconds = interval
	timer_ev.actions = [approach, retreat]
	return timer_ev
#endregion

#region State Machine & Appearance Tests
static func _test_state_machine_cooldown_transitions() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var no_cd_profile: FighterProfile = _make_test_profile("test_zero_cd", 0.0)
	var cd_profile: FighterProfile = _make_test_profile("test_with_cd", 1.5)
	var no_cd_fighter := fighter_scene.instantiate() as Fighter
	var cd_fighter := fighter_scene.instantiate() as Fighter
	var init_ok: bool = no_cd_fighter.initialize(no_cd_profile) and cd_fighter.initialize(cd_profile)

	var transitions: Array[int] = []
	cd_fighter.state_machine_component.state_changed.connect(func(new_state: FighterStateMachineComponent.State, _prev: FighterStateMachineComponent.State) -> void:
		transitions.append(int(new_state))
	)
	var initial_active: bool = cd_fighter.state_machine_component.is_active() and no_cd_fighter.state_machine_component.is_active()
	no_cd_fighter.collision_component.start_cooldown()
	var zero_stays_active: bool = no_cd_fighter.state_machine_component.is_active() and not no_cd_fighter.collision_component.is_on_cooldown()
	cd_fighter.collision_component.start_cooldown()
	var entered_inactive: bool = cd_fighter.state_machine_component.is_inactive() and cd_fighter.collision_component.is_on_cooldown()
	cd_fighter.collision_component.finish_cooldown()
	var returned_active: bool = cd_fighter.state_machine_component.is_active() and not cd_fighter.collision_component.is_on_cooldown()
	var transitions_ok: bool = (
		transitions.size() == 2
		and transitions[0] == int(FighterStateMachineComponent.State.INACTIVE)
		and transitions[1] == int(FighterStateMachineComponent.State.ACTIVE)
	)
	no_cd_fighter.free()
	cd_fighter.free()
	var ok: bool = init_ok and initial_active and zero_stays_active and entered_inactive and returned_active and transitions_ok
	return _result(
		"state_machine_cooldown",
		"State machine cooldown gating",
		ok,
		"Zero-cooldown stayed ACTIVE; positive-cooldown toggled INACTIVE/ACTIVE" if ok else "State transitions failed"
	)


static func _test_appearance_variant_swap_and_hitbox_fit() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var variant_profile: FighterProfile = _make_test_profile("test_variants", 1.5, true)
	var single_profile: FighterProfile = _make_test_profile("test_single", 0.0, false)
	var variant_fighter := fighter_scene.instantiate() as Fighter
	var single_fighter := fighter_scene.instantiate() as Fighter
	var init_ok: bool = variant_fighter.initialize(variant_profile) and single_fighter.initialize(single_profile)
	var radius: float = variant_fighter.appearance_component.get_hitbox_radius()
	var idle_tex_ok: bool = variant_fighter.fighter_sprite.texture == variant_profile.appearance_texture
	var idle_fit_ok: bool = _sprite_fits_within_radius(variant_fighter.fighter_sprite, radius) and _sprite_fits_within_radius(single_fighter.fighter_sprite, radius)
	variant_fighter.collision_component.start_cooldown()
	var inactive_tex_ok: bool = variant_fighter.fighter_sprite.texture == variant_profile.inactive_texture
	var inactive_fit_ok: bool = _sprite_fits_within_radius(variant_fighter.fighter_sprite, radius)
	single_fighter.free()
	variant_fighter.free()
	var ok: bool = init_ok and idle_tex_ok and inactive_tex_ok and idle_fit_ok and inactive_fit_ok
	return _result(
		"appearance_hitbox_fit",
		"Sprite variants & hitbox fit",
		ok,
		"Swapped active/inactive test textures and kept sprites inside %.1fpx radius" % radius if ok else "Sprite swap or hitbox fit failed"
	)


static func _sprite_fits_within_radius(sprite: Sprite2D, hitbox_radius: float) -> bool:
	if sprite == null or sprite.texture == null:
		return false
	var texture: Texture2D = sprite.texture
	var tex_size: Vector2 = texture.get_size()
	var tex_center: Vector2 = tex_size * 0.5
	var tolerance: float = 0.5
	var image: Image = texture.get_image()
	if image != null and not image.is_empty() and not image.is_compressed():
		var used_rect: Rect2i = image.get_used_rect()
		var end_x: int = used_rect.position.x + used_rect.size.x
		var end_y: int = used_rect.position.y + used_rect.size.y
		for y: int in range(used_rect.position.y, end_y):
			for x: int in range(used_rect.position.x, end_x):
				if image.get_pixel(x, y).a > 0.06:
					var local_pos: Vector2 = (Vector2(float(x) + 0.5, float(y) + 0.5) - tex_center + sprite.offset) * sprite.scale
					if local_pos.length() > hitbox_radius + tolerance:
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
		if local_pos.length() > hitbox_radius + tolerance:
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
	var exec_log: Array[String] = []
	var custom_low := EcaTriggerEvent.new()
	custom_low.event_id = "custom_low"
	custom_low.origin = EcaEvent.Origin.CUSTOM
	custom_low.priority = 5
	custom_low.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	custom_low.actions = [_RecordAction.new(exec_log, "custom_low")]

	var custom_high := EcaTriggerEvent.new()
	custom_high.event_id = "custom_high"
	custom_high.origin = EcaEvent.Origin.CUSTOM
	custom_high.priority = 50
	custom_high.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	custom_high.actions = [_RecordAction.new(exec_log, "custom_high_a"), _RecordAction.new(exec_log, "custom_high_b")]

	var built_in := EcaTriggerEvent.new()
	built_in.event_id = "built_in"
	built_in.origin = EcaEvent.Origin.BUILT_IN
	built_in.priority = 1
	built_in.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
	built_in.actions = [_RecordAction.new(exec_log, "built_in")]

	var context := EcaContext.new()
	context.event_type = EcaEvent.EventType.BATTLE_START
	EcaExecutor.execute_event_type([custom_low, custom_high, built_in], context)
	var ok: bool = exec_log == ["built_in", "custom_high_a", "custom_high_b", "custom_low"]
	return _result(
		"eca_ordering",
		"ECA origin & priority ordering",
		ok,
		"BUILT_IN ran before CUSTOM, then descending priority and action order" if ok else "Unexpected execution order: %s" % [str(exec_log)]
	)


static func _test_eca_reentrancy_guard() -> Dictionary:
	var exec_log: Array[String] = []
	var event := EcaTriggerEvent.new()
	event.event_id = "reentrant"
	event.actions = [_RecordAction.new(exec_log, "ran")]
	var blocked_ctx := EcaContext.new()
	blocked_ctx.event_type = EcaEvent.EventType.BATTLE_START
	blocked_ctx.execution_depth = EcaExecutor.MAX_EXECUTION_DEPTH
	ProjectLog.begin_muted()
	var executed_blocked: int = EcaExecutor.execute_event_type([event], blocked_ctx)
	var blocked_warned: bool = not ProjectLog.get_suppressed_warnings().is_empty()
	ProjectLog.end_muted()
	var allowed_ctx := EcaContext.new()
	allowed_ctx.event_type = EcaEvent.EventType.BATTLE_START
	allowed_ctx.execution_depth = EcaExecutor.MAX_EXECUTION_DEPTH - 1
	var executed_allowed: int = EcaExecutor.execute_event_type([event], allowed_ctx)
	var ok: bool = executed_blocked == 0 and blocked_warned and executed_allowed == 1 and exec_log.size() == 1
	return _result(
		"eca_reentrancy",
		"ECA reentrancy depth guard",
		ok,
		"Blocked execution at depth %d and allowed below limit" % EcaExecutor.MAX_EXECUTION_DEPTH if ok else "Reentrancy guard failed"
	)


static func _test_eca_post_death_snapshot_survival() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = _make_test_profile("test_snapshot_fighter")
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(fighter, "eca_battle", "test_slot")
	fighter.free()
	var bus: BattleEventBus = BattleEventBus.create_for_battle("eca_battle")
	var bus_events: Array[String] = []
	bus.eca_rule_executed.connect(func(_id: String, _ev: String, rule_id: String) -> void: bus_events.append(rule_id))
	var exec_log: Array[String] = []
	var live_only := _RecordAction.new(exec_log, "live_only", false)
	var safe_post := _RecordAction.new(exec_log, "safe_post", true)
	var death_event: EcaEvent = EcaBuiltInEvents.create_post_death_pulse_event()
	death_event.actions.append(live_only)
	death_event.actions.append(safe_post)
	var context: EcaContext = EcaContext.for_death_snapshot(snap, bus)
	ProjectLog.begin_muted()
	EcaExecutor.execute_event_type([death_event], context)
	ProjectLog.end_muted()
	bus.clear_all_connections()
	var ok: bool = not is_instance_valid(fighter) and exec_log == ["safe_post"] and not bus_events.is_empty()
	return _result(
		"eca_post_death",
		"ECA post-death snapshot safety",
		ok,
		"Skipped live-only action and emitted pulse from surviving snapshot" if ok else "Post-death safety check failed"
	)


static func _test_eca_core_health_condition_and_actions() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = _make_test_profile("test_core_actions")
	var owner := fighter_scene.instantiate() as Fighter
	var target := fighter_scene.instantiate() as Fighter
	owner.initialize(profile)
	target.initialize(profile)
	target.position = Vector2(100.0, 0.0)
	var ctx: EcaContext = EcaContext.for_fighter(owner, EcaEvent.EventType.COLLISION, "core_test", null, Callable(), target)

	var target_before: int = target.runtime_state.current_health
	var dmg := EcaDamageAction.new()
	dmg.target_mode = EcaDamageAction.TargetMode.TARGET
	dmg.amount = maxi(1, int(round(float(target_before) * 0.25)))
	var dmg_ok: bool = dmg.execute(ctx) and target.runtime_state.current_health < target_before

	var owner_max: int = owner.runtime_state.max_health
	var half_hp := EcaHealthCondition.new()
	half_hp.comparison = EcaHealthCondition.Comparison.LESS_OR_EQUAL
	half_hp.threshold = 0.5
	half_hp.use_ratio = true
	var heal := EcaHealAction.new()
	heal.target_mode = EcaHealAction.TargetMode.SELF
	heal.amount = maxi(1, int(round(float(owner_max) * 0.2)))
	heal.conditions = [half_hp]
	var heal_blocked_above_threshold: bool = not heal.execute(ctx)

	var self_dmg := EcaDamageAction.new()
	self_dmg.target_mode = EcaDamageAction.TargetMode.SELF
	self_dmg.amount = maxi(1, int(round(float(owner_max) * 0.6)))
	self_dmg.execute(ctx)
	var owner_damaged_hp: int = owner.runtime_state.current_health
	var heal_increased_hp: bool = heal.execute(ctx) and owner.runtime_state.current_health > owner_damaged_hp and owner.runtime_state.current_health <= owner_max

	var impulse := EcaImpulseAction.new()
	impulse.target_mode = EcaImpulseAction.TargetMode.TARGET
	impulse.impulse_magnitude = 120.0
	var impulse_ok: bool = impulse.execute(ctx)

	var ok: bool = dmg_ok and heal_blocked_above_threshold and heal_increased_hp and impulse_ok
	owner.free()
	target.free()
	return _result(
		"eca_core_actions",
		"ECA health condition & actions",
		ok,
		"Damage reduced HP, heal respected <=50% threshold, and impulse executed" if ok else "Core ECA action/condition failed"
	)
#endregion

#region Intent-Based Movement Action Tests
static func _test_accel_dash_increases_velocity() -> Dictionary:
	var timer_ev: EcaRepeatingTimerEvent = _make_accel_dash_event(0.4, 200.0, 900.0)
	var profile: FighterProfile = _make_test_profile("test_accel_dash_fighter", 0.0, false, [timer_ev])
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var fighter := fighter_scene.instantiate() as Fighter
	var init_ok: bool = fighter.initialize(profile)

	var start_vel := Vector2(100.0, 0.0)
	fighter.linear_velocity = start_vel
	fighter.eca_runner_component.tick_timers(timer_ev.interval_seconds)

	var after_vel: Vector2 = fighter.linear_velocity
	var speed_gain: float = after_vel.length() - start_vel.length()
	var aligned: bool = after_vel.length() > 0.01 and after_vel.normalized().dot(start_vel.normalized()) > 0.95
	var increased_ok: bool = speed_gain > 10.0 and aligned
	fighter.free()
	var ok: bool = init_ok and increased_ok
	return _result(
		"accel_dash_intent",
		"Accel Dash increases velocity",
		ok,
		"Velocity increased along travel direction (+%.0f px/s)" % speed_gain if ok else "Accel Dash did not meaningfully increase velocity"
	)


static func _test_enemy_dash_state_gating() -> Dictionary:
	var timer_ev: EcaRepeatingTimerEvent = _make_state_gated_enemy_dash_event(0.4, 220.0)
	var seeker_profile: FighterProfile = _make_test_profile("test_seeker", 2.0, true, [timer_ev])
	var target_profile: FighterProfile = _make_test_profile("test_target", 0.0, false)
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var seeker := fighter_scene.instantiate() as Fighter
	var enemy := fighter_scene.instantiate() as Fighter
	var init_ok: bool = seeker.initialize(seeker_profile) and enemy.initialize(target_profile)

	seeker.position = Vector2.ZERO
	enemy.position = Vector2(200.0, 0.0)
	var toward_enemy: Vector2 = (enemy.position - seeker.position).normalized()
	var roster_cb: Callable = func(_req: Fighter) -> Array[Fighter]: return [enemy]
	seeker.set_battle_services(null, roster_cb)

	seeker.linear_velocity = Vector2.ZERO
	seeker.eca_runner_component.tick_timers(timer_ev.interval_seconds)
	var approach_ok: bool = seeker.linear_velocity.length() > 10.0 and seeker.linear_velocity.normalized().dot(toward_enemy) > 0.5

	seeker.linear_velocity = Vector2.ZERO
	seeker.collision_component.start_cooldown()
	seeker.eca_runner_component.tick_timers(timer_ev.interval_seconds)
	var retreat_ok: bool = seeker.linear_velocity.length() > 10.0 and seeker.linear_velocity.normalized().dot(toward_enemy) < -0.5

	seeker.free()
	enemy.free()
	var ok: bool = init_ok and approach_ok and retreat_ok
	return _result(
		"enemy_dash_intent",
		"Enemy Dash state gating",
		ok,
		"Moved toward enemy while ACTIVE and away while INACTIVE" if ok else "State-gated enemy dash failed direction check"
	)


static func _test_eca_runner_cleanup_and_profile_isolation() -> Dictionary:
	var profile: FighterProfile = _make_test_profile("test_isolation", 1.0, false, [_make_state_gated_enemy_dash_event()])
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
