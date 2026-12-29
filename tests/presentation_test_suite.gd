class_name PresentationTestSuite
extends RefCounted
## Deterministic test suite for Phase 7 presentation and polish systems:
## white hit sparks, squash & stretch, ECA-driven VFX/SFX, wall glow and JSON round trips.

#region Constants
const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const HIT_SPARK_SCENE_PATH: String = "res://battle/effects/hit_spark_effect.tscn"
const WALL_GLOW_SCENE_PATH: String = "res://battle/effects/wall_glow_effect.tscn"
const SPEED_TRAIL_SCENE_PATH: String = "res://battle/effects/speed_trail_effect.tscn"
const DEATH_PULSE_SCENE_PATH: String = "res://battle/effects/post_death_pulse_effect.tscn"
const DEATH_EXPLOSION_SCENE_PATH: String = "res://battle/effects/fighter_death_explosion_effect.tscn"
const BLUE_PROFILE_PATH: String = "res://fighter/profiles/test/blue_fighter.tres"
const RED_PROFILE_PATH: String = "res://fighter/profiles/test/red_fighter.tres"
const WHITE_SPARK_1_PATH: String = "res://assets/vfx/hit_white_spark.png"
const WHITE_SPARK_2_PATH: String = "res://assets/vfx/hit_white_spark2.png"
#endregion

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	return [
		_test_hit_spark_animation_and_modulate(),
		_test_eca_hit_spark_requires_damage_and_uses_contact_point(),
		_test_squash_stretch_follows_collision_normal_and_recovers(),
		_test_eca_sfx_routing_for_collision_hit_and_big_hit(),
		_test_wall_collision_triggers_glow_and_collision_sfx(),
		_test_death_pulse_uses_killer_fighter_color(),
		_test_eca_speed_trail_thresholds_and_scales_with_speed(),
		_test_eca_hitstop_scales_with_damage_and_knockback(),
		_test_damage_variance_randomizes_within_bounds(),
		_test_ui_sfx_player_binds_and_cleans_up(),
		_test_phase_7_eca_json_round_trip(),
		_test_post_battle_keeps_trail_and_wall_glow_but_blocks_combat(),
		_test_death_explosion_shatter_and_particles_use_killer_color(),
		_test_eca_death_slowdown_holds_ramps_and_restores_time_scale(),
	]
#endregion

#region VFX & Squash Tests
static func _test_hit_spark_animation_and_modulate() -> Dictionary:
	var spark_scene: PackedScene = load(HIT_SPARK_SCENE_PATH) as PackedScene
	var has_white_tex: bool = ResourceLoader.exists(WHITE_SPARK_1_PATH) and ResourceLoader.exists(WHITE_SPARK_2_PATH)
	var spark := spark_scene.instantiate() as HitSparkEffect
	var default_alpha_ok: bool = spark != null and is_equal_approx(spark.spark_color.a, 0.5)
	var init_ok: bool = spark != null and spark.initialize(Vector2(40.0, -20.0), Vector2.RIGHT, Color(1.0, 0.2, 0.2, 0.5), 1.0, 0)
	var tint_ok: bool = spark != null and spark.spark_sprite.modulate.is_equal_approx(Color(1.0, 0.2, 0.2, 0.5))
	var start_frame_ok: bool = spark != null and spark.get_current_frame() == 2
	var custom_col := Color(0.2, 0.85, 1.0, 0.5)
	if spark != null:
		spark.set_modulate_color(custom_col)
	var recolor_ok: bool = spark != null and spark.spark_sprite.modulate.is_equal_approx(custom_col)
	if spark != null:
		spark.advance(1.0 / maxf(spark.fps, 1.0))
	var advanced_ok: bool = spark != null and spark.get_current_frame() == 3
	if spark != null:
		spark.free()
	var ok: bool = has_white_tex and default_alpha_ok and init_ok and tint_ok and start_frame_ok and recolor_ok and advanced_ok
	return _result(
		"phase7_hit_spark",
		"Hit spark VFX & modulate",
		ok,
		"Loaded white spark sheets, defaulted to 50% alpha, started on frame 2, recolored, and advanced frames" if ok else "Hit spark init, tint, alpha, or frame advance failed"
	)


static func _test_eca_hit_spark_requires_damage_and_uses_contact_point() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_spark_bus")
	var captured: Array[Dictionary] = []
	bus.hit_spark_requested.connect(func(pos: Vector2, normal: Vector2, color: Color, scale_m: float) -> void:
		captured.append({"pos": pos, "normal": normal, "color": color, "scale": scale_m})
	)

	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	var expected_rgb: Color = profile.fighter_color
	var expected_color := Color(expected_rgb.r, expected_rgb.g, expected_rgb.b, 0.5)

	var spark_action := EcaHitSparkAction.new()
	spark_action.use_owner_fighter_color = true
	spark_action.opacity = 0.5
	spark_action.scale_with_damage = true
	spark_action.require_damage_dealt = true

	var no_dmg_ctx := EcaContext.new()
	no_dmg_ctx.owner_fighter = fighter
	no_dmg_ctx.event_bus = bus
	no_dmg_ctx.contact_point = Vector2(55.0, -30.0)
	no_dmg_ctx.has_contact_point = true
	no_dmg_ctx.last_damage_dealt = 0
	var skipped_ok: bool = not spark_action.execute(no_dmg_ctx) and captured.is_empty()

	var low_dmg_ctx := EcaContext.new()
	low_dmg_ctx.owner_fighter = fighter
	low_dmg_ctx.event_bus = bus
	low_dmg_ctx.contact_point = Vector2(55.0, -30.0)
	low_dmg_ctx.contact_normal = Vector2(-1.0, 0.0)
	low_dmg_ctx.has_contact_point = true
	low_dmg_ctx.last_damage_dealt = 6
	var low_ok: bool = spark_action.execute(low_dmg_ctx) and captured.size() == 1

	var high_dmg_ctx := EcaContext.new()
	high_dmg_ctx.owner_fighter = fighter
	high_dmg_ctx.event_bus = bus
	high_dmg_ctx.contact_point = Vector2(55.0, -30.0)
	high_dmg_ctx.contact_normal = Vector2(-1.0, 0.0)
	high_dmg_ctx.has_contact_point = true
	high_dmg_ctx.last_damage_dealt = 38
	var high_ok: bool = spark_action.execute(high_dmg_ctx) and captured.size() == 2

	var pos_ok: bool = low_ok and (captured[0]["pos"] as Vector2).is_equal_approx(Vector2(55.0, -30.0))
	var color_ok: bool = low_ok and (captured[0]["color"] as Color).is_equal_approx(expected_color)
	var scale_ok: bool = high_ok and float(captured[1]["scale"]) > float(captured[0]["scale"])

	bus.clear_all_connections()
	fighter.cleanup_battle_services()
	fighter.eca_runner_component.cleanup()
	fighter.free()
	var ok: bool = skipped_ok and low_ok and high_ok and pos_ok and color_ok and scale_ok
	return _result(
		"phase7_eca_spark",
		"ECA hit spark tint & damage scale",
		ok,
		"Matched owner health bar color at 50% alpha, spawned at contact point, and scaled up with damage" if ok else "ECA hit spark gating, color, alpha, or damage scaling failed"
	)


static func _test_squash_stretch_follows_collision_normal_and_recovers() -> Dictionary:
	var sprite := Sprite2D.new()
	sprite.scale = Vector2(0.8, 0.8)
	var collision := FighterCollisionComponent.new()
	var timer := Timer.new()
	collision.contact_cooldown_timer = timer
	var squash := FighterSquashStretchComponent.new()
	var init_ok: bool = squash.initialize(sprite, collision)

	squash.apply_impact(Vector2.RIGHT, 420.0)
	var horiz_ok: bool = sprite.scale.x < 0.8 and sprite.scale.y > 0.8

	squash.apply_impact(Vector2.UP, 420.0)
	var vert_ok: bool = sprite.scale.y < 0.8 and sprite.scale.x > 0.8

	for _i: int in range(25):
		squash.step_recovery(0.05)
	var recovered_ok: bool = sprite.scale.is_equal_approx(Vector2(0.8, 0.8))

	squash.cleanup()
	squash.free()
	timer.free()
	collision.free()
	sprite.free()
	var ok: bool = init_ok and horiz_ok and vert_ok and recovered_ok
	return _result(
		"phase7_squash_stretch",
		"Squash & stretch by normal",
		ok,
		"Squashed perpendicular to horizontal/vertical normals and recovered to base scale" if ok else "Squash & stretch deformation or recovery failed"
	)
#endregion

#region SFX, Wall Glow & Persistence Tests
static func _test_eca_sfx_routing_for_collision_hit_and_big_hit() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_sfx_bus")
	var host := BattleSfxHost.new()
	host.collision_sfx = AudioStreamWAV.new()
	host.hit_sfx = AudioStreamWAV.new()
	host.big_hit_sfx = AudioStreamWAV.new()
	var init_ok: bool = host.initialize(bus)

	var collision_ev: EcaEvent = EcaBuiltInEvents.create_contact_attack_event()
	var played: Array[String] = []
	bus.sfx_requested.connect(func(sfx_id: String, _v: float, _p: float) -> void: played.append(sfx_id))

	var sfx_no_dmg := EcaPlaySfxAction.new()
	sfx_no_dmg.sfx_id = BattleSfxHost.SFX_COLLISION
	sfx_no_dmg.damage_mode = EcaPlaySfxAction.DamageMode.NO_DAMAGE_ONLY
	sfx_no_dmg.big_hit_threshold = 20

	var sfx_normal := EcaPlaySfxAction.new()
	sfx_normal.sfx_id = BattleSfxHost.SFX_HIT
	sfx_normal.damage_mode = EcaPlaySfxAction.DamageMode.NORMAL_HIT_ONLY
	sfx_normal.big_hit_threshold = 20

	var sfx_big := EcaPlaySfxAction.new()
	sfx_big.sfx_id = BattleSfxHost.SFX_BIG_HIT
	sfx_big.damage_mode = EcaPlaySfxAction.DamageMode.BIG_HIT_ONLY
	sfx_big.big_hit_threshold = 20

	var actions: Array[EcaAction] = [sfx_no_dmg, sfx_normal, sfx_big]
	for dmg: int in [0, 10, 25]:
		var ctx := EcaContext.new()
		ctx.event_bus = bus
		ctx.last_damage_dealt = dmg
		for act: EcaAction in actions:
			act.execute(ctx)

	var route_ok: bool = played == ["collision", "hit", "big_hit"] and host.get_played_count() == 3
	host.cleanup()
	bus.clear_all_connections()
	var cleanup_ok: bool = bus.get_total_connection_count() == 0
	host.free()
	var ok: bool = init_ok and collision_ev != null and route_ok and cleanup_ok
	return _result(
		"phase7_eca_sfx",
		"ECA collision/hit/big_hit SFX",
		ok,
		"Routed 0/10/25 damage to collision/hit/big_hit SFX and left 0 listeners" if ok else "SFX routing failed: %s" % [str(played)]
	)


static func _test_wall_collision_triggers_glow_and_collision_sfx() -> Dictionary:
	var profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var glow_scene: PackedScene = load(WALL_GLOW_SCENE_PATH) as PackedScene
	var glow := glow_scene.instantiate() as WallGlowEffect
	var glow_ok: bool = glow != null and glow.initialize(Vector2(0.0, -300.0), Vector2.DOWN, profile.fighter_color, 1.0)
	var glow_color_ok: bool = glow_ok and glow.get_glow_color().is_equal_approx(profile.fighter_color)
	var glow_rot_ok: bool = glow_ok and is_equal_approx(glow.rotation, Vector2.DOWN.angle() - PI * 0.5)
	if glow != null:
		glow.free()

	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_wall_bus")
	var glow_events: Array[Dictionary] = []
	var sfx_events: Array[String] = []
	bus.wall_glow_requested.connect(func(pos: Vector2, normal: Vector2, color: Color, _intensity: float) -> void:
		glow_events.append({"pos": pos, "normal": normal, "color": color})
	)
	bus.sfx_requested.connect(func(sfx_id: String, _v: float, _p: float) -> void: sfx_events.append(sfx_id))

	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	fighter.set_battle_services(bus, Callable())
	fighter.collision_component.trigger_wall_contact(Vector2(300.0, 0.0), Vector2.LEFT, 260.0)

	var ok: bool = (
		glow_color_ok
		and glow_rot_ok
		and glow_events.size() == 1
		and (glow_events[0]["pos"] as Vector2).is_equal_approx(Vector2(300.0, 0.0))
		and (glow_events[0]["color"] as Color).is_equal_approx(profile.fighter_color)
		and sfx_events == ["collision"]
		and fighter.squash_stretch_component != null
		and fighter.squash_stretch_component.get_current_factor().x < 1.0
	)
	fighter.cleanup_battle_services()
	fighter.eca_runner_component.cleanup()
	bus.clear_all_connections()
	fighter.free()
	return _result(
		"phase7_wall_collision",
		"ECA wall glow, SFX & squash",
		ok,
		"Wall contact lit up contacted segment in fighter color, played collision SFX, and squashed sprite" if ok else "Wall collision ECA dispatch failed"
	)


static func _test_ui_sfx_player_binds_and_cleans_up() -> Dictionary:
	var root := Control.new()
	var btn := Button.new()
	btn.name = "SaveButton"
	root.add_child(btn)
	var opt := OptionButton.new()
	root.add_child(opt)
	var ui_sfx := UiSfxPlayer.new()
	ui_sfx.auto_bind_parent = false
	ui_sfx.bind_controls_in(root)
	var connected_ok: bool = btn.pressed.get_connections().size() == 1 and opt.item_selected.get_connections().size() == 1
	ui_sfx.cleanup()
	var cleaned_ok: bool = btn.pressed.get_connections().is_empty() and opt.item_selected.get_connections().is_empty()
	ui_sfx.free()
	root.free()
	var ok: bool = connected_ok and cleaned_ok
	return _result(
		"phase7_ui_sfx",
		"UI SFX binding & cleanup",
		ok,
		"Connected button & OptionButton and disconnected all listeners on cleanup" if ok else "UI SFX binding or cleanup leaked"
	)


static func _test_death_pulse_uses_killer_fighter_color() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_PROFILE_PATH) as FighterProfile
	var killer := fighter_scene.instantiate() as Fighter
	var victim := fighter_scene.instantiate() as Fighter
	killer.name = "KillerBlue"
	victim.name = "VictimRed"
	killer.initialize(blue_profile)
	victim.initialize(red_profile)
	victim.health_component.take_damage(victim.runtime_state.max_health + 50, killer.runtime_state.fighter_color, String(killer.name))
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(victim, "pulse_test", String(victim.name))
	var pulse_scene: PackedScene = load(DEATH_PULSE_SCENE_PATH) as PackedScene
	var pulse := pulse_scene.instantiate() as PostDeathPulseEffect
	var init_ok: bool = pulse != null and pulse.initialize_from_snapshot(snap)
	var color_ok: bool = init_ok and snap.has_killer_color and pulse.get_pulse_color().is_equal_approx(blue_profile.fighter_color)
	if pulse != null:
		pulse.free()
	killer.free()
	victim.free()
	return _result(
		"phase7_killer_pulse",
		"Death pulse uses killer color",
		color_ok,
		"Post-death pulse modulated to the finishing attacker's fighter_color" if color_ok else "Death pulse did not adopt killer fighter_color"
	)


static func _test_eca_speed_trail_thresholds_and_scales_with_speed() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_trail_bus")
	var trails: Array[Dictionary] = []
	bus.speed_trail_requested.connect(func(pos: Vector2, rot: float, tex: Texture2D, scale_v: Vector2, col: Color, opacity: float, dur: float) -> void:
		trails.append({"pos": pos, "rot": rot, "tex": tex, "scale": scale_v, "color": col, "opacity": opacity, "duration": dur})
	)

	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	fighter.set_battle_services(bus, Callable())

	var trail_ev: EcaEvent = EcaBuiltInEvents.create_speed_trail_event()
	fighter.linear_velocity = Vector2(100.0, 0.0)
	EcaExecutor.execute_single_event(trail_ev, EcaContext.for_fighter(fighter, EcaEvent.EventType.REPEATING_TIMER, "phase7_trail_bus", bus))
	var skipped_slow: bool = trails.is_empty()

	fighter.linear_velocity = Vector2(300.0, 0.0)
	EcaExecutor.execute_single_event(trail_ev, EcaContext.for_fighter(fighter, EcaEvent.EventType.REPEATING_TIMER, "phase7_trail_bus", bus))
	fighter.linear_velocity = Vector2(850.0, 0.0)
	EcaExecutor.execute_single_event(trail_ev, EcaContext.for_fighter(fighter, EcaEvent.EventType.REPEATING_TIMER, "phase7_trail_bus", bus))

	var spawned_ok: bool = trails.size() == 2
	var scaled_ok: bool = spawned_ok and float(trails[1]["opacity"]) > float(trails[0]["opacity"]) and float(trails[1]["duration"]) > float(trails[0]["duration"])
	var color_ok: bool = spawned_ok and (trails[0]["color"] as Color).is_equal_approx(profile.fighter_color)
	var effect_scene: PackedScene = load(SPEED_TRAIL_SCENE_PATH) as PackedScene
	var effect := effect_scene.instantiate() as SpeedTrailEffect
	var effect_ok: bool = spawned_ok and effect != null and effect.initialize(
		trails[1]["pos"] as Vector2,
		float(trails[1]["rot"]),
		trails[1]["tex"] as Texture2D,
		trails[1]["scale"] as Vector2,
		trails[1]["color"] as Color,
		float(trails[1]["opacity"]),
		float(trails[1]["duration"])
	)
	if effect != null:
		effect.free()
	bus.clear_all_connections()
	fighter.cleanup_battle_services()
	fighter.eca_runner_component.cleanup()
	fighter.free()
	var ok: bool = skipped_slow and spawned_ok and scaled_ok and color_ok and effect_ok
	return _result(
		"phase7_speed_trail",
		"ECA speed trail & scaling",
		ok,
		"Skipped below threshold, tinted to fighter_color, and scaled opacity/duration with speed" if ok else "ECA speed trail check failed"
	)


static func _test_eca_hitstop_scales_with_damage_and_knockback() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_hitstop_bus")
	var host := BattleHitstopHost.new()
	var init_ok: bool = host.initialize(bus)
	var durations: Array[float] = []
	bus.hitstop_requested.connect(func(dur: float, _scale: float) -> void: durations.append(dur))

	var hs_action := EcaHitstopAction.new()
	hs_action.require_damage_dealt = true

	var no_dmg := EcaContext.new()
	no_dmg.event_bus = bus
	no_dmg.last_damage_dealt = 0
	var skipped_zero: bool = not hs_action.execute(no_dmg) and durations.is_empty()

	var light := EcaContext.new()
	light.event_bus = bus
	light.last_damage_dealt = 6
	light.last_knockback_applied = 100.0
	var light_ok: bool = hs_action.execute(light) and host.is_hitstop_active() and Engine.time_scale < 1.0

	var heavy := EcaContext.new()
	heavy.event_bus = bus
	heavy.last_damage_dealt = 38
	heavy.last_knockback_applied = 240.0
	var heavy_ok: bool = hs_action.execute(heavy) and durations.size() == 2 and durations[1] > durations[0]

	host.cleanup()
	var restored_ok: bool = not host.is_hitstop_active() and is_equal_approx(Engine.time_scale, 1.0)
	bus.clear_all_connections()
	host.free()
	var ok: bool = init_ok and skipped_zero and light_ok and heavy_ok and restored_ok
	return _result(
		"phase7_hitstop",
		"ECA hitstop scaling & cleanup",
		ok,
		"Scaled duration with damage & knockback and restored Engine.time_scale to 1.0 on cleanup" if ok else "ECA hitstop scaling or restoration failed"
	)


static func _test_damage_variance_randomizes_within_bounds() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var base: int = 40
	var variance: float = 0.2
	var min_expected: int = maxi(1, int(round(float(base) * (1.0 - variance))))
	var max_expected: int = maxi(1, int(round(float(base) * (1.0 + variance))))
	var distinct: Dictionary[int, bool] = {}
	var in_bounds: bool = true
	for _i: int in range(30):
		var rolled: int = FighterCollisionComponent.roll_damage(base, variance, rng)
		distinct[rolled] = true
		if rolled < min_expected or rolled > max_expected:
			in_bounds = false
	var zero_var_exact: bool = FighterCollisionComponent.roll_damage(base, 0.0, rng) == base
	var ok: bool = in_bounds and distinct.size() >= 3 and zero_var_exact
	return _result(
		"phase7_damage_variance",
		"Damage randomness bounds",
		ok,
		"Rolled %d distinct values in [%d, %d] and stayed exact at 0 variance" % [distinct.size(), min_expected, max_expected] if ok else "Damage variance out of bounds or constant"
	)


static func _test_phase_7_eca_json_round_trip() -> Dictionary:
	var wall_ev: EcaEvent = EcaBuiltInEvents.create_wall_collision_event()
	var spark_act := EcaHitSparkAction.new()
	spark_act.action_id = "custom_spark"
	spark_act.use_owner_fighter_color = false
	spark_act.spark_color = Color(0.25, 0.9, 1.0, 0.5)
	spark_act.opacity = 0.5
	spark_act.scale_multiplier = 1.35
	spark_act.scale_with_damage = true
	spark_act.reference_damage = 20.0
	spark_act.min_damage_scale = 0.5
	spark_act.max_damage_scale = 2.5
	spark_act.require_damage_dealt = false
	wall_ev.actions.append(spark_act)

	var trail_ev: EcaEvent = EcaBuiltInEvents.create_speed_trail_event()
	var hitstop_act := EcaHitstopAction.new()
	hitstop_act.action_id = "custom_hitstop"
	hitstop_act.base_duration = 0.03
	hitstop_act.damage_duration_scale = 0.0025
	hitstop_act.knockback_duration_scale = 0.0002
	wall_ev.actions.append(hitstop_act)

	var encoded: Array[Dictionary] = EcaJsonSerializer.events_to_array([wall_ev, trail_ev])
	var decoded: EcaJsonSerializer.DecodeResult = EcaJsonSerializer.events_from_array(encoded)
	var ok: bool = decoded.is_valid() and decoded.events.size() == 2
	if ok:
		var round_ev: EcaEvent = decoded.events[0]
		var round_trail_ev: EcaEvent = decoded.events[1]
		var round_spark: EcaHitSparkAction = round_ev.actions[2] as EcaHitSparkAction if round_ev.actions.size() == 4 else null
		var round_hs: EcaHitstopAction = round_ev.actions[3] as EcaHitstopAction if round_ev.actions.size() == 4 else null
		var round_trail: EcaSpeedTrailAction = round_trail_ev.actions[0] as EcaSpeedTrailAction if round_trail_ev.actions.size() == 1 else null
		ok = (
			round_ev.get_event_type() == EcaEvent.EventType.WALL_COLLISION
			and round_ev.actions.size() == 4
			and round_ev.actions[0] is EcaWallGlowAction
			and (round_ev.actions[0] as EcaWallGlowAction).use_owner_fighter_color
			and round_ev.actions[1] is EcaPlaySfxAction
			and round_spark != null
			and not round_spark.use_owner_fighter_color
			and round_spark.spark_color.is_equal_approx(Color(0.25, 0.9, 1.0, 0.5))
			and is_equal_approx(round_spark.opacity, 0.5)
			and is_equal_approx(round_spark.scale_multiplier, 1.35)
			and round_spark.scale_with_damage
			and is_equal_approx(round_spark.reference_damage, 20.0)
			and is_equal_approx(round_spark.min_damage_scale, 0.5)
			and is_equal_approx(round_spark.max_damage_scale, 2.5)
			and round_hs != null
			and is_equal_approx(round_hs.base_duration, 0.03)
			and round_trail != null
			and round_trail.conditions.size() == 1
			and round_trail.conditions[0] is EcaSpeedCondition
		)
	return _result(
		"phase7_eca_json",
		"Phase 7 ECA JSON round trip",
		ok,
		"Serialized wall glow, hit spark, hitstop, speed trail and speed condition cleanly" if ok else "Phase 7 ECA JSON round trip failed"
	)


static func _test_post_battle_keeps_trail_and_wall_glow_but_blocks_combat() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_PROFILE_PATH) as FighterProfile
	var winner := fighter_scene.instantiate() as Fighter
	var loser := fighter_scene.instantiate() as Fighter
	winner.name = "WinnerBlue"
	loser.name = "LoserRed"
	winner.initialize(blue_profile)
	loser.initialize(red_profile)

	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_post_battle")
	var trails: Array[Color] = []
	var wall_glows: Array[Color] = []
	var sfx: Array[String] = []
	var hitstops: Array[float] = []
	var rule_logs: Array[String] = []
	bus.speed_trail_requested.connect(func(_p: Vector2, _r: float, _t: Texture2D, _s: Vector2, col: Color, _o: float, _d: float) -> void:
		trails.append(col)
	)
	bus.wall_glow_requested.connect(func(_p: Vector2, _n: Vector2, col: Color, _i: float) -> void:
		wall_glows.append(col)
	)
	bus.sfx_requested.connect(func(sfx_id: String, _v: float, _p: float) -> void:
		sfx.append(sfx_id)
	)
	bus.hitstop_requested.connect(func(dur: float, _scale: float) -> void:
		hitstops.append(dur)
	)
	bus.eca_rule_executed.connect(func(_f: String, _l: String, id: String) -> void:
		rule_logs.append(id)
	)

	var lifecycle := BattleLifecycle.new()
	lifecycle.initialize("phase7_post_battle", bus)
	lifecycle.start({"blue": winner, "red": loser})
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(loser, "phase7_post_battle", "red")
	lifecycle.register_death_snapshot(snap, "red")

	var post_battle_set: bool = (
		lifecycle.get_state() == BattleLifecycle.State.ENDED
		and winner.eca_runner_component.is_post_battle()
	)
	winner.linear_velocity = Vector2(520.0, 0.0)
	winner.eca_runner_component.tick_timers(EcaBuiltInEvents.DEFAULT_TRAIL_INTERVAL_SECONDS + 0.005)
	winner.collision_component.trigger_wall_contact(Vector2(300.0, 0.0), Vector2.LEFT, 320.0)

	var effects_ok: bool = (
		trails.size() >= 1
		and trails[0].is_equal_approx(blue_profile.fighter_color)
		and wall_glows.size() == 1
		and wall_glows[0].is_equal_approx(blue_profile.fighter_color)
		and sfx == [BattleSfxHost.SFX_COLLISION]
		and rule_logs.is_empty()
	)

	var blocked_ctx := EcaContext.for_fighter(winner, EcaEvent.EventType.COLLISION, "phase7_post_battle", bus, Callable(), loser)
	blocked_ctx.is_post_battle = true
	blocked_ctx.last_damage_dealt = 25
	blocked_ctx.last_knockback_applied = 200.0
	var dmg_act := EcaDamageAction.new()
	var hs_act := EcaHitstopAction.new()
	var combat_blocked: bool = not dmg_act.execute(blocked_ctx) and not hs_act.execute(blocked_ctx) and hitstops.is_empty()

	lifecycle.cleanup()
	var cleaned_ok: bool = not winner.eca_runner_component.is_post_battle()
	bus.clear_all_connections()
	lifecycle.free()
	winner.free()
	loser.free()

	var ok: bool = post_battle_set and effects_ok and combat_blocked and cleaned_ok
	return _result(
		"phase7_post_battle_effects",
		"Post-battle trail & wall glow",
		ok,
		"Trail, wall glow and bounce SFX persisted after victory while combat/hitstop/logs stopped" if ok else "Post-battle effects check failed"
	)


static func _test_death_explosion_shatter_and_particles_use_killer_color() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_PROFILE_PATH) as FighterProfile
	var killer := fighter_scene.instantiate() as Fighter
	var victim := fighter_scene.instantiate() as Fighter
	killer.name = "KillerBlue"
	victim.name = "VictimRed"
	killer.initialize(blue_profile)
	victim.initialize(red_profile)
	victim.health_component.take_damage(victim.runtime_state.max_health + 50, killer.runtime_state.fighter_color, String(killer.name))
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(victim, "shatter_test", String(victim.name))
	killer.free()
	victim.free()

	var explosion_scene: PackedScene = load(DEATH_EXPLOSION_SCENE_PATH) as PackedScene
	var explosion := explosion_scene.instantiate() as FighterDeathExplosionEffect
	var init_ok: bool = explosion != null and explosion.initialize_from_snapshot(snap)
	var color_ok: bool = init_ok and explosion.get_explosion_color().is_equal_approx(blue_profile.fighter_color)
	var tex_captured: bool = snap != null and snap.sprite_texture != null
	var mat: ShaderMaterial = explosion.get_shader_material() if explosion != null else null
	var shader_ok: bool = (
		mat != null
		and mat.shader != null
		and explosion.get_shard_count() == explosion.shatter_grid_size * explosion.shatter_grid_size
		and (mat.get_shader_parameter("killer_color") as Color).is_equal_approx(blue_profile.fighter_color)
		and mat.get_shader_parameter("sprite_tex") == snap.sprite_texture
	)
	var particles_ok: bool = (
		explosion != null
		and explosion.burst_particles != null
		and explosion.burst_particles.color_ramp != null
		and explosion.ember_particles != null
		and explosion.ember_particles.color_ramp != null
	)
	if explosion != null:
		explosion.advance(explosion.shatter_duration * 0.5)
	var progress_ok: bool = explosion != null and explosion.get_shatter_progress() > 0.35 and explosion.get_shatter_progress() < 0.65
	if explosion != null:
		explosion.free()

	var ok: bool = init_ok and color_ok and tex_captured and shader_ok and particles_ok and progress_ok
	return _result(
		"phase7_death_explosion",
		"Death shatter shader & particles",
		ok,
		"Captured sprite after deletion, built shatter mesh & shader in killer color, configured particles" if ok else "Death explosion shatter or particle check failed"
	)


static func _test_eca_death_slowdown_holds_ramps_and_restores_time_scale() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_slowdown_bus")
	var host := BattleHitstopHost.new()
	var init_ok: bool = host.initialize(bus)

	var death_ev: EcaEvent = EcaBuiltInEvents.create_post_death_pulse_event()
	var snap := FighterDeathSnapshot.new()
	snap.battle_id = "phase7_slowdown_bus"
	snap.fighter_id = "victim"
	var ctx: EcaContext = EcaContext.for_death_snapshot(snap, bus)
	var ran: int = EcaExecutor.execute_event_type([death_ev], ctx)

	var started_slow: bool = ran == 1 and host.is_hitstop_active() and is_equal_approx(Engine.time_scale, 0.12)
	host.advance_realtime(0.14)
	var held_slow: bool = host.is_hitstop_active() and is_equal_approx(Engine.time_scale, 0.12)
	host.advance_realtime(0.14 + 0.275)
	var ramped_mid: bool = host.is_hitstop_active() and Engine.time_scale > 0.25 and Engine.time_scale < 0.9
	host.advance_realtime(0.35)
	var restored_ok: bool = not host.is_hitstop_active() and is_equal_approx(Engine.time_scale, 1.0)

	host.cleanup()
	bus.clear_all_connections()
	host.free()
	var ok: bool = init_ok and started_slow and held_slow and ramped_mid and restored_ok
	return _result(
		"phase7_death_slowdown",
		"ECA death slowdown & recovery",
		ok,
		"Held KO slow motion at 0.12x, eased smoothly back, and restored 1.0x cleanly" if ok else "Death slowdown hold or recovery failed"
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
