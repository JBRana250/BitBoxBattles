class_name PresentationTestSuite
extends RefCounted
## Deterministic test suite for Phase 7 presentation and polish systems:
## white hit sparks, squash & stretch, ECA-driven VFX/SFX, wall dust and JSON round trips.

#region Constants
const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const HIT_SPARK_SCENE_PATH: String = "res://battle/effects/hit_spark_effect.tscn"
const WALL_DUST_SCENE_PATH: String = "res://battle/effects/wall_dust_effect.tscn"
const BLUE_PROFILE_PATH: String = "res://fighter/profiles/test/blue_fighter.tres"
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
		_test_wall_collision_triggers_dust_and_collision_sfx(),
		_test_ui_sfx_player_binds_and_cleans_up(),
		_test_phase_7_eca_json_round_trip(),
	]
#endregion

#region VFX & Squash Tests
static func _test_hit_spark_animation_and_modulate() -> Dictionary:
	var spark_scene: PackedScene = load(HIT_SPARK_SCENE_PATH) as PackedScene
	var has_white_tex: bool = ResourceLoader.exists(WHITE_SPARK_1_PATH) and ResourceLoader.exists(WHITE_SPARK_2_PATH)
	var spark := spark_scene.instantiate() as HitSparkEffect
	var init_ok: bool = spark != null and spark.initialize(Vector2(40.0, -20.0), Vector2.RIGHT, Color(1.0, 0.2, 0.2, 1.0), 1.0, 0)
	var red_ok: bool = spark != null and spark.spark_sprite.modulate.is_equal_approx(Color(1.0, 0.2, 0.2, 1.0))
	var start_frame_ok: bool = spark != null and spark.get_current_frame() == 2
	var custom_col := Color(0.2, 0.85, 1.0, 1.0)
	if spark != null:
		spark.set_modulate_color(custom_col)
	var recolor_ok: bool = spark != null and spark.spark_sprite.modulate.is_equal_approx(custom_col)
	if spark != null:
		spark.advance(1.0 / maxf(spark.fps, 1.0))
	var advanced_ok: bool = spark != null and spark.get_current_frame() == 3
	if spark != null:
		spark.free()
	var ok: bool = has_white_tex and init_ok and red_ok and start_frame_ok and recolor_ok and advanced_ok
	return _result(
		"phase7_hit_spark",
		"Hit spark VFX & modulate",
		ok,
		"Loaded white spark sheets, started on frame 2, tinted red & recolored, and advanced frames" if ok else "Hit spark init, tint, or frame advance failed"
	)


static func _test_eca_hit_spark_requires_damage_and_uses_contact_point() -> Dictionary:
	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_spark_bus")
	var captured: Array[Dictionary] = []
	bus.hit_spark_requested.connect(func(pos: Vector2, normal: Vector2, color: Color, scale_m: float) -> void:
		captured.append({"pos": pos, "normal": normal, "color": color, "scale": scale_m})
	)

	var spark_action := EcaHitSparkAction.new()
	spark_action.spark_color = Color(1.0, 0.2, 0.2, 1.0)
	spark_action.require_damage_dealt = true

	var no_dmg_ctx := EcaContext.new()
	no_dmg_ctx.event_bus = bus
	no_dmg_ctx.contact_point = Vector2(55.0, -30.0)
	no_dmg_ctx.has_contact_point = true
	no_dmg_ctx.last_damage_dealt = 0
	var skipped_ok: bool = not spark_action.execute(no_dmg_ctx) and captured.is_empty()

	var dmg_ctx := EcaContext.new()
	dmg_ctx.event_bus = bus
	dmg_ctx.contact_point = Vector2(55.0, -30.0)
	dmg_ctx.contact_normal = Vector2(-1.0, 0.0)
	dmg_ctx.has_contact_point = true
	dmg_ctx.last_damage_dealt = 12
	var fired_ok: bool = spark_action.execute(dmg_ctx) and captured.size() == 1
	var pos_ok: bool = fired_ok and (captured[0]["pos"] as Vector2).is_equal_approx(Vector2(55.0, -30.0))
	var color_ok: bool = fired_ok and (captured[0]["color"] as Color).is_equal_approx(Color(1.0, 0.2, 0.2, 1.0))

	bus.clear_all_connections()
	var ok: bool = skipped_ok and fired_ok and pos_ok and color_ok
	return _result(
		"phase7_eca_spark",
		"ECA hit spark at contact point",
		ok,
		"Skipped on 0 damage and emitted red spark at exact contact point on damage" if ok else "ECA hit spark gating or position failed"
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

#region SFX, Wall Dust & Persistence Tests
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


static func _test_wall_collision_triggers_dust_and_collision_sfx() -> Dictionary:
	var dust_scene: PackedScene = load(WALL_DUST_SCENE_PATH) as PackedScene
	var dust := dust_scene.instantiate() as WallDustEffect
	var dust_ok: bool = dust != null and dust.initialize(Vector2(0.0, -300.0), Vector2.DOWN, 1.0)
	if dust != null:
		dust.free()

	var bus: BattleEventBus = BattleEventBus.create_for_battle("phase7_wall_bus")
	var dust_events: Array[Vector2] = []
	var sfx_events: Array[String] = []
	bus.wall_dust_requested.connect(func(pos: Vector2, _normal: Vector2, _intensity: float) -> void: dust_events.append(pos))
	bus.sfx_requested.connect(func(sfx_id: String, _v: float, _p: float) -> void: sfx_events.append(sfx_id))

	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_PROFILE_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	fighter.set_battle_services(bus, Callable())
	fighter.collision_component.trigger_wall_contact(Vector2(300.0, 0.0), Vector2.LEFT, 260.0)

	var ok: bool = (
		dust_ok
		and dust_events.size() == 1
		and dust_events[0].is_equal_approx(Vector2(300.0, 0.0))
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
		"ECA wall dust, SFX & squash",
		ok,
		"Wall contact emitted dust at impact point, played collision SFX, and squashed sprite" if ok else "Wall collision ECA dispatch failed"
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


static func _test_phase_7_eca_json_round_trip() -> Dictionary:
	var wall_ev: EcaEvent = EcaBuiltInEvents.create_wall_collision_event()
	var spark_act := EcaHitSparkAction.new()
	spark_act.action_id = "custom_spark"
	spark_act.spark_color = Color(0.25, 0.9, 1.0, 0.95)
	spark_act.scale_multiplier = 1.35
	spark_act.require_damage_dealt = false
	wall_ev.actions.append(spark_act)

	var encoded: Array[Dictionary] = EcaJsonSerializer.events_to_array([wall_ev])
	var decoded: EcaJsonSerializer.DecodeResult = EcaJsonSerializer.events_from_array(encoded)
	var ok: bool = decoded.is_valid() and decoded.events.size() == 1
	if ok:
		var round_ev: EcaEvent = decoded.events[0]
		ok = (
			round_ev.get_event_type() == EcaEvent.EventType.WALL_COLLISION
			and round_ev.actions.size() == 3
			and round_ev.actions[0] is EcaWallDustAction
			and round_ev.actions[1] is EcaPlaySfxAction
			and round_ev.actions[2] is EcaHitSparkAction
			and (round_ev.actions[2] as EcaHitSparkAction).spark_color.is_equal_approx(Color(0.25, 0.9, 1.0, 0.95))
			and is_equal_approx((round_ev.actions[2] as EcaHitSparkAction).scale_multiplier, 1.35)
		)
	return _result(
		"phase7_eca_json",
		"Phase 7 ECA JSON round trip",
		ok,
		"Serialized WALL_COLLISION, wall dust, play SFX and tinted hit spark cleanly" if ok else "Phase 7 ECA JSON round trip failed"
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
