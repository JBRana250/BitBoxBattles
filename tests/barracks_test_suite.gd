class_name BarracksTestSuite
extends RefCounted
## Deterministic unit test suite for Milestone 1 Barracks invariants and shared battle hooks.
## Returns structured results compatible with both test_runner.gd and Sandbox's TestSuitePanel.

#region Constants
const BASE_FIGHTER_PATH: String = "res://fighter/fighter.tscn"
const BLUE_FIGHTER_PATH: String = "res://fighter/profiles/test/blue_fighter.tres"
const RED_FIGHTER_PATH: String = "res://fighter/profiles/test/red_fighter.tres"
#endregion

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	return [
		_test_single_location_invariant_and_capacity(),
		_test_drag_lock_blocks_in_combat_moves(),
		_test_tiered_passive_regen_rates(),
		_test_strength_scaled_respawn_timers(),
		_test_seeded_rolls_synergy_and_weighted_rng(),
		_test_exact_copy_merge_and_barracks_snap(),
		_test_cumulative_cost_sell_refund(),
		_test_hot_drop_no_iframes_and_team_victory(),
		_test_live_mid_fight_stat_modifiers(),
		_test_starting_gold_is_zero(),
		_test_gladiator_pen_hit_testing_and_drag_lock(),
		_test_last_fighter_sell_guard(),
		_test_flexible_arena_accepts_multiple_fighters(),
		_test_eternal_spawn_threshold_and_fixed_enemy(),
		_test_fighter_team_outline_colors(),
		_test_dynamic_side_hud_partition_and_layout(),
		_test_eternal_battle_lifecycle_never_ends(),
		_test_auto_rejoin_decision_rules(),
	]
#endregion

#region Tests
static func _test_single_location_invariant_and_capacity() -> Dictionary:
	var roster := BarracksRoster.new()
	var anchor: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var first: GladiatorRecord = roster.add_gladiator(anchor)
	var assigned_ok: bool = roster.assign_to_arena(first.instance_id, "arena_1", 1, false)
	var dup_assign_blocked: bool = not roster.assign_to_arena(first.instance_id, "arena_1", 2, false)
	var barracks_empty: bool = roster.get_barracks_count() == 0
	var arena_count: int = roster.get_arena_records("arena_1").size()
	var moved_ok: bool = roster.assign_to_arena(first.instance_id, "arena_2", 1, false)
	var old_empty: bool = roster.get_arena_records("arena_1").is_empty()
	var new_count: int = roster.get_arena_records("arena_2").size()
	var second: GladiatorRecord = roster.add_gladiator(anchor)
	var cap_blocked: bool = not roster.assign_to_arena(second.instance_id, "arena_2", 1, false)
	var recalled_ok: bool = roster.recall_to_barracks(first.instance_id)
	var invariant_ok: bool = roster.verify_single_location_invariant()
	var ok: bool = (
		assigned_ok
		and dup_assign_blocked
		and barracks_empty
		and arena_count == 1
		and moved_ok
		and old_empty
		and new_count == 1
		and cap_blocked
		and recalled_ok
		and invariant_ok
	)
	return _result(
		"m1_location_invariant",
		"M1 single-location invariant",
		ok,
		"Moved gladiators cleanly with zero duplicates and enforced arena capacity" if ok else "Location invariant or capacity check failed"
	)


static func _test_drag_lock_blocks_in_combat_moves() -> Dictionary:
	var roster := BarracksRoster.new()
	var rec: GladiatorRecord = roster.add_gladiator(GladiatorCatalog.get_by_id("rogue"))
	var idle_pick_ok: bool = roster.can_pick_up(rec.instance_id)
	var enter_arena_ok: bool = roster.assign_to_arena(rec.instance_id, "arena_1", 1, true)
	rec.in_combat = true
	var locked_pick: bool = not roster.can_pick_up(rec.instance_id)
	var locked_recall: bool = not roster.recall_to_barracks(rec.instance_id)
	var locked_reassign: bool = not roster.assign_to_arena(rec.instance_id, "arena_2", 1, false)
	rec.in_combat = false
	var unlocked_pick: bool = roster.can_pick_up(rec.instance_id)
	var unlocked_recall: bool = roster.recall_to_barracks(rec.instance_id)
	var ok: bool = idle_pick_ok and enter_arena_ok and locked_pick and locked_recall and locked_reassign and unlocked_pick and unlocked_recall
	return _result(
		"m1_drag_lock",
		"M1 !inCombat drag-lock",
		ok,
		"Blocked pickup, recall, and reassign while in combat; allowed when idle" if ok else "Drag-lock failed to gate in_combat moves"
	)


static func _test_tiered_passive_regen_rates() -> Dictionary:
	var roster := BarracksRoster.new()
	var arch: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var in_barracks: GladiatorRecord = roster.add_gladiator(arch)
	var between_rounds: GladiatorRecord = roster.add_gladiator(arch)
	var in_combat: GladiatorRecord = roster.add_gladiator(arch)
	in_barracks.hp = 20
	between_rounds.hp = 20
	in_combat.hp = 20
	roster.assign_to_arena(between_rounds.instance_id, "arena_1", 2, false)
	roster.assign_to_arena(in_combat.instance_id, "arena_2", 2, true)
	in_combat.in_combat = true

	var active_map: Dictionary[String, bool] = {"arena_1": false, "arena_2": true}
	roster.tick_recovery_and_regen(2.0, active_map)

	var barracks_gain: int = in_barracks.hp - 20
	var between_gain: int = between_rounds.hp - 20
	var combat_gain: int = in_combat.hp - 20
	var ok: bool = barracks_gain > between_gain and between_gain > 0 and combat_gain == 0
	return _result(
		"m1_regen_tiers",
		"M1 tiered passive regen",
		ok,
		"Regen gained Barracks +%d > Between +%d > Combat +%d" % [barracks_gain, between_gain, combat_gain] if ok else "Regen tier ordering failed"
	)


static func _test_strength_scaled_respawn_timers() -> Dictionary:
	var roster := BarracksRoster.new()
	var weak: GladiatorRecord = roster.add_gladiator(GladiatorCatalog.get_by_id("rogue"))
	var strong: GladiatorRecord = roster.add_gladiator(GladiatorCatalog.get_by_id("rook"))
	strong.star_tier = 2
	strong.power_upgrade_lvl = 2
	strong.recompute_effective_stats(0.0, 0.0, false)

	var weak_duration: float = weak.get_respawn_duration()
	var strong_duration: float = strong.get_respawn_duration()
	weak.hp = 0
	weak.is_ko = true
	weak.respawn_remaining = weak_duration
	strong.hp = 0
	strong.is_ko = true
	strong.respawn_remaining = strong_duration

	var active_map: Dictionary[String, bool] = {}
	var first_tick: Array[String] = roster.tick_recovery_and_regen(weak_duration + 0.05, active_map)
	var weak_respawned: bool = first_tick.has(weak.instance_id) and not weak.is_ko and weak.hp == weak.max_hp
	var strong_still_ko: bool = strong.is_ko and strong.respawn_remaining > 0.0
	var ok: bool = strong_duration > weak_duration and weak_respawned and strong_still_ko
	return _result(
		"m1_respawn_scaling",
		"M1 strength-scaled respawns",
		ok,
		"Weak (%.1fs) respawned full HP while stronger (%.1fs) kept recovering" % [weak_duration, strong_duration] if ok else "Respawn scaling or full-HP recovery failed"
	)


static func _test_seeded_rolls_synergy_and_weighted_rng() -> Dictionary:
	var econ := BarracksEconomyService.new(1337)
	var r1: GladiatorArchetype = econ.roll_next_archetype()
	var r2: GladiatorArchetype = econ.roll_next_archetype()
	var r3: GladiatorArchetype = econ.roll_next_archetype()
	var r4: GladiatorArchetype = econ.roll_next_archetype()
	var seeded_ok: bool = (
		r1 != null and r1.role_label == "Anchor"
		and r2 != null and r2.role_label == "Partner" and r2.synergy_tag == r1.synergy_tag
		and r3 != null and r3.role_label == "Flex"
		and r4 != null
	)
	var g1: GladiatorRecord = GladiatorRecord.create_from_archetype("s1", r1)
	var g2: GladiatorRecord = GladiatorRecord.create_from_archetype("s2", r2)
	var syn: BarracksEconomyService.SynergyResult = BarracksEconomyService.evaluate_arena_synergy([g1, g2])
	var syn_ok: bool = syn.active_tag == r1.synergy_tag and syn.hp_bonus_pct > 0.0 and syn.atk_bonus_pct > 0.0
	var ok: bool = seeded_ok and syn_ok
	return _result(
		"m1_seeded_synergy",
		"M1 seeded rolls & synergy",
		ok,
		"Rolls 1-3 guaranteed Anchor->Partner->Flex and activated flat HP%%/ATK%% synergy" if ok else "Seeded onboarding or synergy bonus failed"
	)


static func _test_exact_copy_merge_and_barracks_snap() -> Dictionary:
	var roster := BarracksRoster.new()
	var penitent: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var rogue: GladiatorArchetype = GladiatorCatalog.get_by_id("rogue")
	var copy_a: GladiatorRecord = roster.add_gladiator(penitent)
	var copy_b: GladiatorRecord = roster.add_gladiator(penitent)
	var other: GladiatorRecord = roster.add_gladiator(rogue)

	copy_a.speed_upgrade_lvl = 1
	copy_a.power_upgrade_lvl = 3
	copy_b.speed_upgrade_lvl = 4
	copy_b.power_upgrade_lvl = 1
	roster.assign_to_arena(copy_a.instance_id, "arena_1", 2, false)

	var wrong_arch_blocked: bool = not roster.merge_exact_copies(copy_a.instance_id, other.instance_id).ok
	var merged: GladiatorMergeService.MergeResult = roster.merge_exact_copies(copy_a.instance_id, copy_b.instance_id)
	var wrong_star_blocked: bool = not GladiatorMergeService.can_merge(copy_a, GladiatorRecord.create_from_archetype("p_star1", penitent))

	var ok: bool = (
		wrong_arch_blocked
		and merged.ok
		and wrong_star_blocked
		and copy_a.star_tier == 2
		and copy_a.speed_upgrade_lvl == 4
		and copy_a.power_upgrade_lvl == 3
		and copy_a.is_in_barracks()
		and roster.get_record(copy_b.instance_id) == null
		and roster.verify_single_location_invariant()
	)
	return _result(
		"m1_exact_merge",
		"M1 exact-copy merge & snap",
		ok,
		"Kept max SPD/PWR levels, bumped to ★2, snapped back to Barracks, rejected mismatches" if ok else "Exact-copy merge validation or snap failed"
	)


static func _test_cumulative_cost_sell_refund() -> Dictionary:
	var econ := BarracksEconomyService.new(99)
	econ.sell_refund_ratio = 0.70
	var rec: GladiatorRecord = GladiatorRecord.create_from_archetype("sell_1", GladiatorCatalog.get_by_id("adventurer"))
	var spd_cost: int = BarracksConfig.get_speed_upgrade_cost(0)
	var pwr_cost: int = BarracksConfig.get_power_upgrade_cost(0)
	rec.speed_upgrade_lvl = 1
	rec.power_upgrade_lvl = 1
	rec.cumulative_cost = rec.base_cost + spd_cost + pwr_cost
	var expected_refund: int = int(floor(float(rec.cumulative_cost) * 0.70))
	var actual_refund: int = econ.calculate_sell_refund(rec)
	var ok: bool = actual_refund == expected_refund and actual_refund > int(floor(float(rec.base_cost) * 0.70))
	return _result(
		"m1_sell_refund",
		"M1 cumulative sell refund",
		ok,
		"Refunded %dg (70%% of cumulative %dg)" % [actual_refund, rec.cumulative_cost] if ok else "Sell refund mismatch"
	)


static func _test_hot_drop_no_iframes_and_team_victory() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var red_profile: FighterProfile = load(RED_FIGHTER_PATH) as FighterProfile

	var p1 := fighter_scene.instantiate() as Fighter
	var p2 := fighter_scene.instantiate() as Fighter
	var e1 := fighter_scene.instantiate() as Fighter
	p1.initial_team_id = "player"
	p2.initial_team_id = "player"
	e1.initial_team_id = "enemy"
	p1.initialize(blue_profile)
	p2.initialize(blue_profile)
	e1.initialize(red_profile)

	var bus: BattleEventBus = BattleEventBus.create_for_battle("m1_team_test")
	var lifecycle := BattleLifecycle.new()
	lifecycle.initialize("m1_team_test", bus)
	lifecycle.start({"p1": p1, "e1": e1})

	var friendly_dmg: int = p1.collision_component.apply_contact_to_with_damage(p2)
	var dropped_ok: bool = lifecycle.register_hot_drop_fighter("p2", p2)
	var hot_dmg: int = p2.health_component.take_damage(9999)
	var p2_snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(p2, "m1_team_test", "p2")
	lifecycle.register_death_snapshot(p2_snap, "p2")
	var still_running: bool = lifecycle.get_state() == BattleLifecycle.State.RUNNING
	var enemy_list: Array[Fighter] = lifecycle.get_alive_enemies_for(p1)

	var e1_snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(e1, "m1_team_test", "e1")
	lifecycle.register_death_snapshot(e1_snap, "e1")
	var won: bool = lifecycle.get_state() == BattleLifecycle.State.ENDED and lifecycle.get_last_result().outcome == BattleResult.Outcome.VICTORY

	lifecycle.cleanup()
	bus.clear_all_connections()
	lifecycle.free()
	p1.free()
	p2.free()
	e1.free()
	var ok: bool = friendly_dmg == 0 and dropped_ok and hot_dmg > 0 and still_running and enemy_list.size() == 1 and won
	return _result(
		"m1_hotdrop_teams",
		"M1 hot-drop & team rules",
		ok,
		"Hot-drop took instant lethal damage (no i-frames), blocked ally fire, kept team fight live" if ok else "Hot-drop or team victory evaluation failed"
	)


static func _test_live_mid_fight_stat_modifiers() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var fighter := fighter_scene.instantiate() as Fighter
	fighter.initialize(profile)
	fighter.linear_velocity = Vector2(200.0, 0.0)
	var old_hp: int = fighter.runtime_state.current_health
	fighter.apply_live_stat_modifiers(profile.max_health + 40, profile.contact_damage + 10, 1.5)
	var ok: bool = (
		fighter.runtime_state.max_health == profile.max_health + 40
		and fighter.runtime_state.current_health == old_hp + 40
		and fighter.runtime_state.contact_damage == profile.contact_damage + 10
		and is_equal_approx(fighter.runtime_state.speed_multiplier, 1.5)
		and is_equal_approx(fighter.linear_velocity.x, 300.0)
	)
	fighter.free()
	return _result(
		"m1_live_upgrades",
		"M1 mid-fight live upgrades",
		ok,
		"Updated live Fighter HP, damage, speed multiplier, and velocity immediately" if ok else "Live mid-fight upgrade did not propagate"
	)


static func _test_starting_gold_is_zero() -> Dictionary:
	var econ := BarracksEconomyService.new(123)
	var ok: bool = BarracksConfig.STARTING_GOLD == 0 and econ.gold == 0
	return _result(
		"m1_starting_gold_zero",
		"M1 starting gold is zero",
		ok,
		"New BarracksEconomyService started with 0 gold" if ok else "Expected starting gold 0, got %d" % econ.gold
	)


static func _test_gladiator_pen_hit_testing_and_drag_lock() -> Dictionary:
	var fighter_pos := Vector2(40.0, -20.0)
	var pick_radius: float = 90.0
	var inside_hit: bool = GladiatorPen.can_start_drag_at(true, Vector2(80.0, 0.0), fighter_pos, pick_radius)
	var outside_miss: bool = not GladiatorPen.can_start_drag_at(true, Vector2(200.0, 120.0), fighter_pos, pick_radius)
	var locked_miss: bool = not GladiatorPen.can_start_drag_at(false, fighter_pos, fighter_pos, pick_radius)
	var ok: bool = inside_hit and outside_miss and locked_miss
	return _result(
		"m1_gladiator_pen_drag",
		"M1 pen gladiator hit-test drag",
		ok,
		"Allowed drag on the gladiator body only and blocked empty pen space or locked state" if ok else "GladiatorPen hit-test or drag lock failed"
	)


static func _test_last_fighter_sell_guard() -> Dictionary:
	var roster := BarracksRoster.new()
	var arch: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var first: GladiatorRecord = roster.add_gladiator(arch)
	var single_blocked: bool = not roster.can_sell_gladiator(first.instance_id)
	var second: GladiatorRecord = roster.add_gladiator(arch)
	var idle_allowed: bool = roster.can_sell_gladiator(first.instance_id)
	first.in_combat = true
	var combat_blocked: bool = not roster.can_sell_gladiator(first.instance_id)
	first.in_combat = false
	roster.remove_record(second.instance_id)
	var back_to_one_blocked: bool = not roster.can_sell_gladiator(first.instance_id)
	var ok: bool = single_blocked and idle_allowed and combat_blocked and back_to_one_blocked
	return _result(
		"m1_last_fighter_sell_guard",
		"M1 last-fighter sell guard",
		ok,
		"Blocked selling the sole remaining fighter or an in-combat fighter" if ok else "Sell softlock guard failed"
	)


static func _test_flexible_arena_accepts_multiple_fighters() -> Dictionary:
	var slot: ArenaSlotState = ArenaSlotState.create("arena_1", "Arena 1", 0)
	var roster := BarracksRoster.new()
	var arch: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var g1: GladiatorRecord = roster.add_gladiator(arch)
	var g2: GladiatorRecord = roster.add_gladiator(arch)
	var g3: GladiatorRecord = roster.add_gladiator(arch)
	var a1: bool = roster.assign_to_arena(g1.instance_id, slot.arena_id, slot.max_player_slots, false)
	var a2: bool = roster.assign_to_arena(g2.instance_id, slot.arena_id, slot.max_player_slots, false)
	var a3: bool = roster.assign_to_arena(g3.instance_id, slot.arena_id, slot.max_player_slots, false)
	var ok: bool = slot.is_flexible() and slot.can_accept_player(3) and a1 and a2 and a3 and roster.get_arena_records(slot.arena_id).size() == 3
	return _result(
		"m1_flexible_arena",
		"M1 flexible arena staging",
		ok,
		"Assigned 3 fighters to one flexible arena without rigid 1v1/2v1 tier locks" if ok else "Flexible arena assignment failed"
	)


static func _test_eternal_spawn_threshold_and_fixed_enemy() -> Dictionary:
	var slot: ArenaSlotState = ArenaSlotState.create("arena_1", "Arena 1", 0)
	var arch: GladiatorArchetype = GladiatorCatalog.get_by_id("adventurer")
	var base_stats: Dictionary = GladiatorCatalog.build_base_stats_for(arch)
	var enemy_profile: FighterProfile = GladiatorCatalog.create_fixed_enemy_profile(slot.enemy_archetype_id)
	var ok: bool = (
		slot.enemy_archetype_id == "adventurer"
		and slot.enemy_spawn_threshold == 1
		and is_equal_approx(slot.enemy_spawn_interval, 3.0)
		and slot.kill_gold_reward == 10
		and slot.can_spawn_enemy(0)
		and slot.can_spawn_enemy(1)
		and not slot.can_spawn_enemy(2)
		and enemy_profile != null
		and enemy_profile.display_name == "Adventurer"
		and enemy_profile.max_health == int(base_stats["max_hp"])
		and enemy_profile.contact_damage == int(base_stats["damage"])
	)
	return _result(
		"m1_eternal_spawn_threshold",
		"M1 eternal spawn threshold & Adventurer",
		ok,
		"Spawns fixed-stat Adventurer every 3s (+10g kill) while alive enemies <= 1 and stops at > 1" if ok else "Eternal spawn threshold or fixed enemy profile failed"
	)


static func _test_fighter_team_outline_colors() -> Dictionary:
	var player_col: Color = FighterHitFlashComponent.get_outline_color_for_team("player")
	var enemy_col: Color = FighterHitFlashComponent.get_outline_color_for_team("enemy")
	var neutral_col: Color = FighterHitFlashComponent.get_outline_color_for_team("")
	var is_white: bool = (
		is_equal_approx(player_col.r, 1.0)
		and is_equal_approx(player_col.g, 1.0)
		and is_equal_approx(player_col.b, 1.0)
	)
	var ok: bool = player_col.a > 0.0 and is_white and enemy_col.a == 0.0 and neutral_col.a == 0.0
	return _result(
		"m1_team_outline_colors",
		"M1 fighter team outline colors",
		ok,
		"Returned subtle white outline for player and transparent for enemy/neutral" if ok else "Team outline color mapping failed"
	)


static func _test_dynamic_side_hud_partition_and_layout() -> Dictionary:
	var p1 := FighterSpawnEntry.new()
	p1.team_id = "player"
	var p2 := FighterSpawnEntry.new()
	p2.team_id = "player"
	var p3 := FighterSpawnEntry.new()
	p3.team_id = "player"
	var e1 := FighterSpawnEntry.new()
	e1.team_id = "enemy"
	var partitioned: Dictionary = BattleController.partition_hud_entries([p1, p2, p3, e1])
	var left: Array[FighterSpawnEntry] = partitioned["left"]
	var right: Array[FighterSpawnEntry] = partitioned["right"]
	var single_y: float = BattleController.compute_hud_slot_y(0, 1, 78.0)
	var pair_top: float = BattleController.compute_hud_slot_y(0, 2, 78.0)
	var pair_bot: float = BattleController.compute_hud_slot_y(1, 2, 78.0)
	var crowd_top: float = BattleController.compute_hud_slot_y(0, 10, 78.0, 480.0)
	var crowd_bot: float = BattleController.compute_hud_slot_y(9, 10, 78.0, 480.0)
	var ok: bool = (
		left.size() == 3
		and right.size() == 1
		and is_equal_approx(single_y, -238.0)
		and is_equal_approx(pair_top, -238.0)
		and is_equal_approx(pair_bot, -160.0)
		and is_equal_approx(crowd_top, -238.0)
		and crowd_bot <= 242.1
	)
	return _result(
		"m1_dynamic_side_huds",
		"M1 dynamic side HUD stacks",
		ok,
		"Partitioned 3 player / 1 enemy HUDs and stacked downward from below the header label" if ok else "Dynamic side HUD partitioning or layout failed"
	)


static func _test_eternal_battle_lifecycle_never_ends() -> Dictionary:
	var fighter_scene: PackedScene = load(BASE_FIGHTER_PATH) as PackedScene
	var blue_profile: FighterProfile = load(BLUE_FIGHTER_PATH) as FighterProfile
	var p1 := fighter_scene.instantiate() as Fighter
	p1.initial_team_id = "player"
	p1.initialize(blue_profile)

	var bus: BattleEventBus = BattleEventBus.create_for_battle("eternal_test")
	var lifecycle := BattleLifecycle.new()
	lifecycle.initialize("eternal_test", bus)
	var started_empty: bool = lifecycle.start_eternal() and lifecycle.get_state() == BattleLifecycle.State.RUNNING
	var added: bool = lifecycle.register_hot_drop_fighter("p1", p1)
	var snap: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(p1, "eternal_test", "p1")
	lifecycle.register_death_snapshot(snap, "p1")
	var still_running_after_wipe: bool = lifecycle.get_state() == BattleLifecycle.State.RUNNING and lifecycle.get_active_fighter_count() == 0

	var p2 := fighter_scene.instantiate() as Fighter
	p2.initial_team_id = "player"
	p2.initialize(blue_profile)
	var readded: bool = lifecycle.register_hot_drop_fighter("p2", p2)
	var removed: bool = lifecycle.remove_fighter("p2")
	var still_running_after_remove: bool = lifecycle.get_state() == BattleLifecycle.State.RUNNING and lifecycle.get_active_fighter_count() == 0

	lifecycle.cleanup()
	bus.clear_all_connections()
	lifecycle.free()
	p1.free()
	var ok: bool = started_empty and added and still_running_after_wipe and readded and removed and still_running_after_remove
	return _result(
		"m1_eternal_lifecycle",
		"M1 eternal lifecycle never ends",
		ok,
		"Started empty, stayed RUNNING after wipe and live removal, and cleaned up safely" if ok else "Eternal lifecycle check failed"
	)


static func _test_auto_rejoin_decision_rules() -> Dictionary:
	var arch: GladiatorArchetype = GladiatorCatalog.get_by_id("penitent")
	var rec: GladiatorRecord = GladiatorRecord.create_from_archetype("r1", arch)
	var slot: ArenaSlotState = ArenaSlotState.create("arena_1", "Arena 1", 0)

	var barracks_ignored: bool = not BarracksWaveCoordinator.should_auto_rejoin(rec, slot)
	rec.location_kind = GladiatorRecord.LocationKind.ARENA
	rec.arena_id = "arena_1"
	var arena_rejoins: bool = BarracksWaveCoordinator.should_auto_rejoin(rec, slot)
	rec.is_ko = true
	var ko_ignored: bool = not BarracksWaveCoordinator.should_auto_rejoin(rec, slot)
	rec.is_ko = false
	rec.hp = 0
	var zero_hp_ignored: bool = not BarracksWaveCoordinator.should_auto_rejoin(rec, slot)

	var ok: bool = barracks_ignored and arena_rejoins and ko_ignored and zero_hp_ignored
	return _result(
		"m1_auto_rejoin_rules",
		"M1 auto-rejoin on respawn",
		ok,
		"Auto-rejoined ready arena fighters and skipped barracks/KO/0-HP records" if ok else "Auto-rejoin decision rules failed"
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
