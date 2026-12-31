class_name BarracksWaveCoordinator
extends RefCounted
## Coordinates BattleController waves, unfiltered live hot-drops, and BattleEventBus syncing.
## Propagates live HP/KO updates, synergy bonuses, and immediate mid-fight stat upgrades.

#region Signals
signal status_message(message: String)
signal state_changed()
#endregion

#region Properties
var _roster: BarracksRoster
var _economy: BarracksEconomyService
var _arena_states: Dictionary[String, ArenaSlotState] = {}
var _arena_cards: Dictionary[String, BarracksArenaCard] = {}
var _bus_bindings: Dictionary[String, BattleEventBus] = {}
var _health_cbs: Dictionary[String, Callable] = {}
var _death_cbs: Dictionary[String, Callable] = {}
var _ended_cbs: Dictionary[String, Callable] = {}
var _live_enemy_hps: Dictionary[String, Dictionary] = {}
#endregion

#region Initialization & Cleanup
func initialize(
	roster: BarracksRoster,
	economy: BarracksEconomyService,
	arena_states: Dictionary[String, ArenaSlotState],
	arena_cards: Dictionary[String, BarracksArenaCard]
) -> void:
	cleanup()
	_roster = roster
	_economy = economy
	_arena_states = arena_states
	_arena_cards = arena_cards

	for arena_id: String in _arena_cards.keys():
		var card: BarracksArenaCard = _arena_cards[arena_id]
		var bus: BattleEventBus = card.get_event_bus()
		if bus == null:
			continue
		var hp_cb: Callable = _on_fighter_health_changed.bind(arena_id)
		var death_cb: Callable = _on_fighter_died.bind(arena_id)
		var ended_cb: Callable = _on_battle_ended.bind(arena_id)
		bus.fighter_health_changed.connect(hp_cb)
		bus.fighter_died.connect(death_cb)
		bus.battle_ended.connect(ended_cb)
		_bus_bindings[arena_id] = bus
		_health_cbs[arena_id] = hp_cb
		_death_cbs[arena_id] = death_cb
		_ended_cbs[arena_id] = ended_cb


func cleanup() -> void:
	for arena_id: String in _bus_bindings.keys():
		var bus: BattleEventBus = _bus_bindings[arena_id]
		if bus == null:
			continue
		var hp_cb: Callable = _health_cbs.get(arena_id, Callable())
		var death_cb: Callable = _death_cbs.get(arena_id, Callable())
		var ended_cb: Callable = _ended_cbs.get(arena_id, Callable())
		if hp_cb.is_valid() and bus.fighter_health_changed.is_connected(hp_cb):
			bus.fighter_health_changed.disconnect(hp_cb)
		if death_cb.is_valid() and bus.fighter_died.is_connected(death_cb):
			bus.fighter_died.disconnect(death_cb)
		if ended_cb.is_valid() and bus.battle_ended.is_connected(ended_cb):
			bus.battle_ended.disconnect(ended_cb)
	_bus_bindings.clear()
	_health_cbs.clear()
	_death_cbs.clear()
	_ended_cbs.clear()
	_live_enemy_hps.clear()
#endregion

#region Wave Loop & Hot-Drops
func build_arena_active_map() -> Dictionary[String, bool]:
	var active_map: Dictionary[String, bool] = {}
	for arena_id: String in _arena_states.keys():
		active_map[arena_id] = _arena_states[arena_id].wave_active
	return active_map


func tick_waves(delta: float, auto_wave_enabled: bool) -> void:
	for arena_id: String in _arena_states.keys():
		var slot: ArenaSlotState = _arena_states[arena_id]
		if slot.wave_active or slot.enemy_phase_persisted:
			continue
		var living_assigned: Array[GladiatorRecord] = _get_ready_gladiators(arena_id)
		if living_assigned.is_empty():
			slot.wave_timer_remaining = BarracksConfig.WAVE_INTERVAL_SECONDS
			continue
		if not auto_wave_enabled:
			continue
		slot.wave_timer_remaining = maxf(slot.wave_timer_remaining - delta, 0.0)
		if slot.wave_timer_remaining <= 0.0:
			start_wave(arena_id)


func start_wave(arena_id: String) -> bool:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if slot == null or card == null or card.controller == null:
		return false
	if slot.wave_active:
		return false

	recompute_arena_synergy(arena_id)
	var ready_players: Array[GladiatorRecord] = _get_ready_gladiators(arena_id)
	if ready_players.is_empty():
		return false

	var entries: Array[FighterSpawnEntry] = []
	var player_count: int = ready_players.size()
	for i: int in range(player_count):
		var record: GladiatorRecord = ready_players[i]
		var entry: FighterSpawnEntry = _build_player_spawn_entry(record, slot, i, player_count)
		if entry != null:
			entries.append(entry)

	var is_rejoin: bool = slot.enemy_phase_persisted
	var enemy_hp_map: Dictionary = {}
	var enemy_count: int = slot.get_enemy_count()
	for e: int in range(enemy_count):
		var enemy_entry: FighterSpawnEntry = _build_enemy_spawn_entry(slot, e, enemy_count)
		if enemy_entry == null:
			continue
		if is_rejoin and not slot.has_persisted_enemy(enemy_entry.fighter_id):
			continue
		if is_rejoin:
			enemy_entry.starting_health = slot.get_persisted_enemy_hp(enemy_entry.fighter_id, enemy_entry.profile.max_health)
		enemy_hp_map[enemy_entry.fighter_id] = enemy_entry.starting_health
		entries.append(enemy_entry)

	if entries.size() < 2:
		return false

	card.controller.spawn_entries = entries
	if not card.controller.start_battle():
		return false

	_live_enemy_hps[arena_id] = enemy_hp_map
	slot.wave_active = true
	slot.wave_timer_remaining = 0.0
	for record: GladiatorRecord in ready_players:
		record.in_combat = true
		record.refresh_status(true)
	if is_rejoin:
		status_message.emit("Rejoined %s Wave %d (%dv%d · enemy HP preserved)" % [slot.display_name, slot.wave_number, player_count, enemy_hp_map.size()])
	else:
		status_message.emit("%s Wave %d started (%dv%d)" % [slot.display_name, slot.wave_number, player_count, enemy_hp_map.size()])
	state_changed.emit()
	return true


func preview_arena_huds(arena_id: String) -> void:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if slot == null or card == null or card.controller == null:
		return
	if slot.wave_active:
		return
	var entries: Array[FighterSpawnEntry] = []
	var assigned: Array[GladiatorRecord] = _roster.get_arena_records(arena_id)
	var ready_players: Array[GladiatorRecord] = _get_ready_gladiators(arena_id)
	var preview_players: Array[GladiatorRecord] = ready_players if not ready_players.is_empty() else assigned
	var player_count: int = preview_players.size()
	for i: int in range(player_count):
		var player_entry: FighterSpawnEntry = _build_player_spawn_entry(preview_players[i], slot, i, player_count)
		if player_entry != null:
			entries.append(player_entry)
	var enemy_count: int = slot.get_enemy_count()
	for e: int in range(enemy_count):
		var enemy_entry: FighterSpawnEntry = _build_enemy_spawn_entry(slot, e, enemy_count)
		if enemy_entry == null:
			continue
		if slot.enemy_phase_persisted:
			if not slot.has_persisted_enemy(enemy_entry.fighter_id):
				continue
			enemy_entry.starting_health = slot.get_persisted_enemy_hp(enemy_entry.fighter_id, enemy_entry.profile.max_health)
		entries.append(enemy_entry)
	card.controller.spawn_entries = entries
	card.controller.preview_fighter_huds()


func hot_drop_gladiator(arena_id: String, record: GladiatorRecord) -> bool:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if slot == null or card == null or card.controller == null or record == null:
		return false
	if not slot.wave_active or not card.controller.is_running():
		return false

	recompute_arena_synergy(arena_id)
	var assigned: Array[GladiatorRecord] = _roster.get_arena_records(arena_id)
	var idx: int = maxi(assigned.find(record), 0)
	var entry: FighterSpawnEntry = _build_player_spawn_entry(record, slot, idx, maxi(assigned.size(), 1))
	if entry == null:
		return false

	# Unfiltered live hot-drop: spawn straight into active combat with zero spawn protection / i-frames.
	var dropped: Fighter = card.controller.hot_drop_fighter(entry)
	if dropped == null:
		return false

	record.in_combat = true
	record.refresh_status(true)
	apply_live_upgrades_for_arena(arena_id)
	status_message.emit("Hot-dropped %s into %s (no i-frames!)" % [record.get_display_title(), slot.display_name])
	state_changed.emit()
	return true


func rejoin_respawned_gladiators(respawned_ids: Array[String]) -> int:
	if _roster == null or respawned_ids.is_empty():
		return 0
	var rejoined_count: int = 0
	for gladiator_id: String in respawned_ids:
		var record: GladiatorRecord = _roster.get_record(gladiator_id)
		if record == null:
			continue
		var slot: ArenaSlotState = _arena_states.get(record.arena_id, null)
		var action: String = get_auto_rejoin_action(record, slot)
		if action == "hot_drop":
			if hot_drop_gladiator(record.arena_id, record):
				rejoined_count += 1
		elif action == "rejoin_wave":
			if start_wave(record.arena_id):
				rejoined_count += 1
	return rejoined_count


static func get_auto_rejoin_action(record: GladiatorRecord, slot: ArenaSlotState) -> String:
	if record == null or slot == null or record.is_in_barracks() or record.is_ko or record.in_combat:
		return ""
	if slot.wave_active:
		return "hot_drop"
	if slot.enemy_phase_persisted:
		return "rejoin_wave"
	return ""


func recompute_arena_synergy(arena_id: String) -> void:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	if slot == null:
		return
	var assigned: Array[GladiatorRecord] = _roster.get_arena_records(arena_id)
	var syn: BarracksEconomyService.SynergyResult = BarracksEconomyService.evaluate_arena_synergy(assigned)
	slot.active_synergy_tag = syn.active_tag
	slot.synergy_hp_bonus_pct = syn.hp_bonus_pct
	slot.synergy_atk_bonus_pct = syn.atk_bonus_pct

	for record: GladiatorRecord in assigned:
		var has_bonus: bool = not syn.active_tag.is_empty() and record.synergy_tag == syn.active_tag
		record.recompute_effective_stats(
			syn.hp_bonus_pct if has_bonus else 0.0,
			syn.atk_bonus_pct if has_bonus else 0.0,
			true
		)


func apply_live_upgrades_for_record(record: GladiatorRecord) -> void:
	if record == null:
		return
	if record.is_in_barracks():
		record.recompute_effective_stats(0.0, 0.0, true)
		return
	recompute_arena_synergy(record.arena_id)
	var card: BarracksArenaCard = _arena_cards.get(record.arena_id, null)
	if card == null or card.controller == null:
		return
	var live_fighter: Fighter = card.controller.get_active_fighter(record.instance_id)
	if is_instance_valid(live_fighter):
		live_fighter.apply_live_stat_modifiers(
			record.max_hp,
			record.effective_damage,
			record.speed_multiplier
		)


func apply_live_upgrades_for_arena(arena_id: String) -> void:
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if card == null or card.controller == null:
		return
	for record: GladiatorRecord in _roster.get_arena_records(arena_id):
		var live_fighter: Fighter = card.controller.get_active_fighter(record.instance_id)
		if is_instance_valid(live_fighter):
			live_fighter.apply_live_stat_modifiers(
				record.max_hp,
				record.effective_damage,
				record.speed_multiplier
			)
#endregion

#region Spawn Builders
func _build_player_spawn_entry(
	record: GladiatorRecord,
	slot: ArenaSlotState,
	slot_index: int,
	total_count: int
) -> FighterSpawnEntry:
	var archetype: GladiatorArchetype = GladiatorCatalog.get_by_id(record.archetype_id)
	if archetype == null:
		return null
	var profile: FighterProfile = GladiatorCatalog.create_runtime_profile(
		archetype,
		record.get_display_title(),
		record.max_hp,
		record.effective_damage
	)
	if profile == null:
		return null
	var entry := FighterSpawnEntry.new()
	entry.fighter_id = record.instance_id
	entry.profile = profile
	entry.team_id = "player"
	entry.starting_health = clampi(record.hp, 1, maxi(record.max_hp, 1))
	entry.speed_multiplier = record.speed_multiplier
	var spread_y: float = (float(slot_index) - float(maxi(total_count - 1, 0)) * 0.5) * 145.0
	entry.spawn_position = Vector2(-190.0, spread_y)
	entry.initial_velocity = Vector2(210.0, 55.0 if slot_index % 2 == 0 else -55.0)
	return entry


func _build_enemy_spawn_entry(
	slot: ArenaSlotState,
	enemy_index: int,
	total_count: int
) -> FighterSpawnEntry:
	var archetype: GladiatorArchetype = GladiatorCatalog.get_enemy_archetype_for_wave(slot.wave_number, enemy_index)
	var profile: FighterProfile = GladiatorCatalog.create_enemy_profile(archetype, slot.wave_number)
	if profile == null:
		return null
	var entry := FighterSpawnEntry.new()
	entry.fighter_id = "%s_enemy_w%d_%d" % [slot.arena_id, slot.wave_number, enemy_index]
	entry.profile = profile
	entry.team_id = "enemy"
	entry.starting_health = profile.max_health
	entry.speed_multiplier = archetype.speed_scale
	var spread_y: float = (float(enemy_index) - float(maxi(total_count - 1, 0)) * 0.5) * 145.0
	entry.spawn_position = Vector2(190.0, spread_y)
	entry.initial_velocity = Vector2(-210.0, -55.0 if enemy_index % 2 == 0 else 55.0)
	return entry


func _get_ready_gladiators(arena_id: String) -> Array[GladiatorRecord]:
	var ready: Array[GladiatorRecord] = []
	for record: GladiatorRecord in _roster.get_arena_records(arena_id):
		if not record.is_ko and record.hp > 0:
			ready.append(record)
	return ready
#endregion

#region Battle Event Sync
func _on_fighter_health_changed(fighter_id: String, current_health: int, _max_health: int, arena_id: String) -> void:
	var record: GladiatorRecord = _roster.get_record(fighter_id)
	if record == null:
		var enemy_hps: Dictionary = _live_enemy_hps.get(arena_id, {})
		if enemy_hps.has(fighter_id):
			enemy_hps[fighter_id] = maxi(current_health, 0)
			_live_enemy_hps[arena_id] = enemy_hps
		return
	if not record.is_in_arena(arena_id):
		return
	record.hp = clampi(current_health, 0, maxi(record.max_hp, 1))
	if record.hp == 0:
		record.is_ko = true
		record.in_combat = false
		record.respawn_remaining = record.get_respawn_duration()
		record.refresh_status(false)


func _on_fighter_died(snapshot: FighterDeathSnapshot, arena_id: String) -> void:
	if snapshot == null:
		return
	var record: GladiatorRecord = _roster.get_record(snapshot.fighter_id)
	if record == null:
		var enemy_hps: Dictionary = _live_enemy_hps.get(arena_id, {})
		if enemy_hps.has(snapshot.fighter_id):
			enemy_hps[snapshot.fighter_id] = 0
			_live_enemy_hps[arena_id] = enemy_hps
		return
	if not record.is_in_arena(arena_id):
		return
	record.hp = 0
	record.is_ko = true
	record.in_combat = false
	record.respawn_remaining = record.get_respawn_duration()
	record.refresh_status(false)
	status_message.emit("%s KO'd in %s — recovering (%.1fs)" % [record.get_display_title(), record.get_location_label(), record.respawn_remaining])
	state_changed.emit()


func _on_battle_ended(result: BattleResult, arena_id: String) -> void:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	if slot == null:
		return
	slot.wave_active = false

	var player_survived: bool = false
	var is_draw: bool = result != null and result.outcome == BattleResult.Outcome.DRAW
	if result != null:
		for survivor_id: String in result.surviving_fighter_ids:
			var surviving_rec: GladiatorRecord = _roster.get_record(survivor_id)
			if surviving_rec != null and surviving_rec.is_in_arena(arena_id):
				player_survived = true
				break

	# All bout gold goes to the player regardless of hot-drop timing.
	var gold_earned: int = BarracksEconomyService.calculate_wave_reward(slot.wave_number, player_survived, is_draw)
	_economy.add_gold(gold_earned)
	slot.last_gold_earned = gold_earned
	if player_survived:
		slot.clear_persisted_enemies()
		_live_enemy_hps.erase(arena_id)
		slot.wave_timer_remaining = BarracksConfig.WAVE_INTERVAL_SECONDS
		slot.last_outcome_label = "Win +%dg" % gold_earned
		slot.wave_number += 1
	elif is_draw:
		slot.clear_persisted_enemies()
		_live_enemy_hps.erase(arena_id)
		slot.wave_timer_remaining = BarracksConfig.WAVE_INTERVAL_SECONDS
		slot.last_outcome_label = "Draw +%dg" % gold_earned
	else:
		slot.clear_persisted_enemies()
		var enemy_hps: Dictionary = _live_enemy_hps.get(arena_id, {})
		for raw_enemy_id: Variant in enemy_hps.keys():
			var enemy_id: String = str(raw_enemy_id)
			var remaining_hp: int = int(enemy_hps[raw_enemy_id])
			if remaining_hp > 0:
				slot.record_wiped_enemy_hp(enemy_id, remaining_hp)
		slot.wave_timer_remaining = 0.0
		slot.last_outcome_label = "Wiped +%dg" % gold_earned

	for record: GladiatorRecord in _roster.get_arena_records(arena_id):
		record.in_combat = false
		record.refresh_status(false)

	preview_arena_huds(arena_id)
	if slot.enemy_phase_persisted:
		status_message.emit("%s: %s — Wave %d held with low enemy HP; rejoin when ready (gold: %d)" % [
			slot.display_name,
			slot.last_outcome_label,
			slot.wave_number,
			_economy.gold,
		])
	else:
		status_message.emit("%s: %s (gold: %d)" % [slot.display_name, slot.last_outcome_label, _economy.gold])
	state_changed.emit()
#endregion
