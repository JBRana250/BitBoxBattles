class_name BarracksRoster
extends RefCounted
## Single source of truth for all owned gladiators, enforcing the strict single-location invariant.
## Handles unified assignment commands, !inCombat drag-locking, tiered passive regen, and KO respawns.

#region Properties
var barracks_capacity: int = BarracksConfig.BASE_BARRACKS_CAPACITY
var _records: Dictionary[String, GladiatorRecord] = {}
var _order: Array[String] = []
var _next_instance_number: int = 1
#endregion

#region Creation & Queries
func add_gladiator(archetype: GladiatorArchetype) -> GladiatorRecord:
	if archetype == null:
		return null
	if get_barracks_count() >= barracks_capacity:
		return null
	var instance_id: String = "glad_%03d" % _next_instance_number
	_next_instance_number += 1
	var record: GladiatorRecord = GladiatorRecord.create_from_archetype(instance_id, archetype)
	_records[instance_id] = record
	_order.append(instance_id)
	return record


func get_record(instance_id: String) -> GladiatorRecord:
	return _records.get(instance_id, null)


func get_all_records() -> Array[GladiatorRecord]:
	var result: Array[GladiatorRecord] = []
	for id: String in _order:
		var record: GladiatorRecord = _records.get(id, null)
		if record != null:
			result.append(record)
	return result


func get_barracks_records() -> Array[GladiatorRecord]:
	var result: Array[GladiatorRecord] = []
	for id: String in _order:
		var record: GladiatorRecord = _records.get(id, null)
		if record != null and record.is_in_barracks():
			result.append(record)
	return result


func get_arena_records(arena_id: String) -> Array[GladiatorRecord]:
	var result: Array[GladiatorRecord] = []
	for id: String in _order:
		var record: GladiatorRecord = _records.get(id, null)
		if record != null and record.is_in_arena(arena_id):
			result.append(record)
	return result


func get_barracks_count() -> int:
	return get_barracks_records().size()


func has_barracks_space() -> bool:
	return get_barracks_count() < barracks_capacity


func can_pick_up(instance_id: String) -> bool:
	var record: GladiatorRecord = get_record(instance_id)
	return record != null and record.can_drag()


func can_sell_gladiator(instance_id: String) -> bool:
	var record: GladiatorRecord = get_record(instance_id)
	if record == null or record.in_combat:
		return false
	return _order.size() > 1


func remove_record(instance_id: String) -> GladiatorRecord:
	var record: GladiatorRecord = _records.get(instance_id, null)
	if record == null:
		return null
	_records.erase(instance_id)
	_order.erase(instance_id)
	return record


func upgrade_capacity() -> bool:
	if barracks_capacity >= BarracksConfig.MAX_BARRACKS_CAPACITY:
		return false
	barracks_capacity = mini(barracks_capacity + BarracksConfig.SLOT_UPGRADE_STEP, BarracksConfig.MAX_BARRACKS_CAPACITY)
	return true
#endregion

#region Unified Assignment Commands (Drag-Drop, Click-Assign, Hotkeys)
func assign_to_arena(
	instance_id: String,
	arena_id: String,
	arena_capacity: int,
	arena_round_active: bool
) -> bool:
	var record: GladiatorRecord = get_record(instance_id)
	if record == null or arena_id.strip_edges().is_empty():
		return false
	if not record.can_drag():
		return false
	if record.is_ko:
		return false
	if record.is_in_arena(arena_id):
		return false
	if arena_capacity > 0 and get_arena_records(arena_id).size() >= arena_capacity:
		return false

	record.location_kind = GladiatorRecord.LocationKind.ARENA
	record.arena_id = arena_id
	record.in_combat = false
	record.refresh_status(arena_round_active)
	return true


func recall_to_barracks(instance_id: String, bypass_capacity: bool = false) -> bool:
	var record: GladiatorRecord = get_record(instance_id)
	if record == null:
		return false
	if not record.can_drag():
		return false
	if record.is_in_barracks():
		return true
	if not bypass_capacity and not has_barracks_space():
		return false

	record.location_kind = GladiatorRecord.LocationKind.BARRACKS
	record.arena_id = ""
	record.in_combat = false
	record.refresh_status(false)
	return true


func merge_exact_copies(survivor_id: String, consumed_id: String) -> GladiatorMergeService.MergeResult:
	var survivor: GladiatorRecord = get_record(survivor_id)
	var consumed: GladiatorRecord = get_record(consumed_id)
	var res: GladiatorMergeService.MergeResult = GladiatorMergeService.merge_records(survivor, consumed, true)
	if res.ok:
		remove_record(consumed_id)
	return res


func verify_single_location_invariant() -> bool:
	var seen_ids: Dictionary[String, bool] = {}
	for id: String in _order:
		if seen_ids.has(id):
			return false
		seen_ids[id] = true
		var record: GladiatorRecord = _records.get(id, null)
		if record == null:
			return false
		if record.location_kind == GladiatorRecord.LocationKind.BARRACKS and not record.arena_id.is_empty():
			return false
		if record.location_kind == GladiatorRecord.LocationKind.ARENA and record.arena_id.strip_edges().is_empty():
			return false
	return seen_ids.size() == _records.size()
#endregion

#region Tiered Passive Regen & Strength-Scaled Respawn
func tick_recovery_and_regen(delta: float, arena_round_active_map: Dictionary[String, bool]) -> Array[String]:
	var respawned_ids: Array[String] = []
	if delta <= 0.0:
		return respawned_ids

	for id: String in _order:
		var record: GladiatorRecord = _records.get(id, null)
		if record == null:
			continue

		if record.is_ko:
			record.in_combat = false
			record.respawn_remaining = maxf(record.respawn_remaining - delta, 0.0)
			record.status = GladiatorRecord.Status.KO_RESPAWNING
			if record.respawn_remaining <= 0.0:
				record.is_ko = false
				record.hp = record.max_hp
				record.hp_regen_buffer = 0.0
				var active: bool = bool(arena_round_active_map.get(record.arena_id, false)) if not record.is_in_barracks() else false
				record.refresh_status(active)
				respawned_ids.append(id)
			continue

		var regen_rate: float = BarracksConfig.COMBAT_BASE_REGEN_HP_PER_SEC
		if record.is_in_barracks():
			regen_rate = BarracksConfig.BARRACKS_REGEN_HP_PER_SEC
			record.refresh_status(false)
		else:
			var arena_active: bool = bool(arena_round_active_map.get(record.arena_id, false))
			if not record.in_combat and not arena_active:
				regen_rate = BarracksConfig.ARENA_BETWEEN_ROUNDS_REGEN_HP_PER_SEC
			record.refresh_status(arena_active)

		if regen_rate > 0.0 and record.hp < record.max_hp:
			record.hp_regen_buffer += regen_rate * delta
			var whole_heal: int = int(floor(record.hp_regen_buffer))
			if whole_heal > 0:
				record.hp_regen_buffer -= float(whole_heal)
				record.hp = mini(record.hp + whole_heal, record.max_hp)
		else:
			record.hp_regen_buffer = 0.0

	return respawned_ids
#endregion
