class_name BarracksWaveCoordinator
extends RefCounted
## Coordinates eternal Barracks arenas with periodic enemy spawning and per-kill gold rewards.
## Keeps BattleController running continuously with live deploy, recall, despawn, and auto-rejoin.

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
var _live_enemy_ids: Dictionary[String, Array] = {}
var _next_enemy_seq: int = 1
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
		bus.fighter_health_changed.connect(hp_cb)
		bus.fighter_died.connect(death_cb)
		_bus_bindings[arena_id] = bus
		_health_cbs[arena_id] = hp_cb
		_death_cbs[arena_id] = death_cb
		_live_enemy_ids[arena_id] = []


func start_eternal_arenas() -> void:
	for arena_id: String in _arena_cards.keys():
		var card: BarracksArenaCard = _arena_cards[arena_id]
		if card != null and card.controller != null:
			card.controller.start_eternal_battle()
		_live_enemy_ids[arena_id] = []


func cleanup() -> void:
	for arena_id: String in _bus_bindings.keys():
		var bus: BattleEventBus = _bus_bindings[arena_id]
		if bus == null:
			continue
		var hp_cb: Callable = _health_cbs.get(arena_id, Callable())
		var death_cb: Callable = _death_cbs.get(arena_id, Callable())
		if hp_cb.is_valid() and bus.fighter_health_changed.is_connected(hp_cb):
			bus.fighter_health_changed.disconnect(hp_cb)
		if death_cb.is_valid() and bus.fighter_died.is_connected(death_cb):
			bus.fighter_died.disconnect(death_cb)
	_bus_bindings.clear()
	_health_cbs.clear()
	_death_cbs.clear()
	_live_enemy_ids.clear()
#endregion

#region Eternal Spawning & Live Roster Sync
func build_arena_active_map() -> Dictionary[String, bool]:
	var active_map: Dictionary[String, bool] = {}
	for arena_id: String in _arena_states.keys():
		active_map[arena_id] = false
	return active_map


func get_alive_enemy_count(arena_id: String) -> int:
	if not _live_enemy_ids.has(arena_id):
		return 0
	return (_live_enemy_ids[arena_id] as Array).size()


func tick_spawns(delta: float) -> void:
	if delta <= 0.0:
		return
	for arena_id: String in _arena_states.keys():
		var slot: ArenaSlotState = _arena_states[arena_id]
		var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
		if slot == null or card == null or card.controller == null:
			continue
		if not card.controller.is_running():
			card.controller.start_eternal_battle()
		var alive_enemies: int = get_alive_enemy_count(arena_id)
		if not slot.can_spawn_enemy(alive_enemies):
			slot.enemy_spawn_timer = slot.enemy_spawn_interval
			continue
		slot.enemy_spawn_timer = maxf(slot.enemy_spawn_timer - delta, 0.0)
		if slot.enemy_spawn_timer <= 0.0:
			_spawn_enemy(arena_id)
			slot.enemy_spawn_timer = slot.enemy_spawn_interval


func _spawn_enemy(arena_id: String) -> bool:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if slot == null or card == null or card.controller == null:
		return false
	var entry: FighterSpawnEntry = _build_enemy_spawn_entry(slot)
	if entry == null:
		return false
	var spawned: Fighter = card.controller.hot_drop_fighter(entry)
	if spawned == null:
		return false
	var list: Array = _live_enemy_ids.get(arena_id, [])
	list.append(entry.fighter_id)
	_live_enemy_ids[arena_id] = list
	status_message.emit("%s spawned in %s." % [entry.profile.display_name, slot.display_name])
	state_changed.emit()
	return true


func deploy_gladiator(arena_id: String, record: GladiatorRecord) -> bool:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if slot == null or card == null or card.controller == null or record == null:
		return false
	if record.is_ko or record.hp <= 0:
		return false
	if not card.controller.is_running():
		card.controller.start_eternal_battle()

	recompute_arena_synergy(arena_id)
	var assigned: Array[GladiatorRecord] = _roster.get_arena_records(arena_id)
	var idx: int = maxi(assigned.find(record), 0)
	var entry: FighterSpawnEntry = _build_player_spawn_entry(record, idx, maxi(assigned.size(), 1))
	if entry == null:
		return false

	var deployed: Fighter = card.controller.hot_drop_fighter(entry)
	if deployed == null:
		return false

	# Keep in_combat false in eternal mode so alive fighters can always be recalled or sold.
	record.in_combat = false
	record.refresh_status(false)
	apply_live_upgrades_for_arena(arena_id)
	status_message.emit("Deployed %s into %s." % [record.get_display_title(), slot.display_name])
	state_changed.emit()
	return true


func remove_gladiator_from_arena(arena_id: String, gladiator_id: String) -> void:
	if arena_id.is_empty() or gladiator_id.is_empty():
		return
	var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
	if card != null and card.controller != null:
		card.controller.despawn_live_fighter(gladiator_id)


func rejoin_respawned_gladiators(respawned_ids: Array[String]) -> int:
	if _roster == null or respawned_ids.is_empty():
		return 0
	var rejoined_count: int = 0
	for gladiator_id: String in respawned_ids:
		var record: GladiatorRecord = _roster.get_record(gladiator_id)
		if record == null:
			continue
		var slot: ArenaSlotState = _arena_states.get(record.arena_id, null)
		if should_auto_rejoin(record, slot):
			if deploy_gladiator(record.arena_id, record):
				rejoined_count += 1
	return rejoined_count


static func should_auto_rejoin(record: GladiatorRecord, slot: ArenaSlotState) -> bool:
	return record != null and slot != null and not record.is_in_barracks() and not record.is_ko and record.hp > 0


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


func _build_enemy_spawn_entry(slot: ArenaSlotState) -> FighterSpawnEntry:
	var archetype: GladiatorArchetype = GladiatorCatalog.get_by_id(slot.enemy_archetype_id)
	var profile: FighterProfile = GladiatorCatalog.create_fixed_enemy_profile(slot.enemy_archetype_id)
	if archetype == null or profile == null:
		return null
	var seq: int = _next_enemy_seq
	_next_enemy_seq += 1
	var entry := FighterSpawnEntry.new()
	entry.fighter_id = "%s_enemy_%d" % [slot.arena_id, seq]
	entry.profile = profile
	entry.team_id = "enemy"
	entry.starting_health = profile.max_health
	entry.speed_multiplier = archetype.speed_scale
	var spread_y: float = 0.0 if (seq % 2 == 1) else -95.0
	entry.spawn_position = Vector2(190.0, spread_y)
	entry.initial_velocity = Vector2(-210.0, -55.0 if seq % 2 == 1 else 55.0)
	return entry
#endregion

#region Battle Event Sync
func _on_fighter_health_changed(fighter_id: String, current_health: int, _max_health: int, arena_id: String) -> void:
	var record: GladiatorRecord = _roster.get_record(fighter_id)
	if record == null or not record.is_in_arena(arena_id):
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
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var record: GladiatorRecord = _roster.get_record(snapshot.fighter_id)
	if record == null:
		var list: Array = _live_enemy_ids.get(arena_id, [])
		var idx: int = list.find(snapshot.fighter_id)
		if idx != -1:
			list.remove_at(idx)
			_live_enemy_ids[arena_id] = list
			var card: BarracksArenaCard = _arena_cards.get(arena_id, null)
			if card != null and card.controller != null:
				card.controller.remove_dynamic_hud(snapshot.fighter_id)
			if slot != null and _economy != null:
				slot.enemies_killed += 1
				_economy.add_gold(slot.kill_gold_reward)
				slot.last_gold_earned = slot.kill_gold_reward
				slot.last_outcome_label = "+%dg kill" % slot.kill_gold_reward
				status_message.emit("%s kill! +%dg (gold: %d)" % [snapshot.display_name, slot.kill_gold_reward, _economy.gold])
				state_changed.emit()
		return

	if not record.is_in_arena(arena_id):
		return
	record.hp = 0
	record.is_ko = true
	record.in_combat = false
	record.respawn_remaining = record.get_respawn_duration()
	record.refresh_status(false)
	status_message.emit("%s KO'd in %s — respawning (%.1fs)" % [record.get_display_title(), record.get_location_label(), record.respawn_remaining])
	state_changed.emit()
#endregion
