class_name ArenaSlotState
extends RefCounted
## Holds state for one flexible arena on the Barracks dashboard.
## Allows dynamic player staging and wave progression without rigid 1v1/2v1 tier locks.

#region Properties
var arena_id: String = ""
var display_name: String = ""
var max_player_slots: int = 0
var default_enemy_count: int = 1
var wave_number: int = 1
var wave_timer_remaining: float = 0.0
var wave_active: bool = false
var last_outcome_label: String = "Ready"
var last_gold_earned: int = 0
var active_synergy_tag: String = ""
var synergy_hp_bonus_pct: float = 0.0
var synergy_atk_bonus_pct: float = 0.0
var enemy_phase_persisted: bool = false
var persisted_enemy_hps: Dictionary[String, int] = {}
#endregion

#region Factory & Rules
static func create(
	p_arena_id: String,
	p_display_name: String,
	p_max_player_slots: int = 0,
	p_default_enemy_count: int = 1
) -> ArenaSlotState:
	var slot := ArenaSlotState.new()
	slot.arena_id = p_arena_id
	slot.display_name = p_display_name
	slot.max_player_slots = maxi(p_max_player_slots, 0)
	slot.default_enemy_count = maxi(p_default_enemy_count, 1)
	slot.wave_timer_remaining = 0.6
	return slot


func is_flexible() -> bool:
	return max_player_slots <= 0


func can_accept_player(current_count: int) -> bool:
	return is_flexible() or current_count < max_player_slots


func get_enemy_count() -> int:
	return maxi(default_enemy_count, 1)


func get_slot_summary(assigned_count: int) -> String:
	if is_flexible():
		return "%d assigned" % assigned_count
	return "%d/%d assigned" % [assigned_count, max_player_slots]


func record_wiped_enemy_hp(enemy_id: String, current_hp: int) -> void:
	if enemy_id.is_empty() or current_hp <= 0:
		return
	persisted_enemy_hps[enemy_id] = current_hp
	enemy_phase_persisted = true


func get_persisted_enemy_hp(enemy_id: String, fallback_max_hp: int) -> int:
	if enemy_phase_persisted and persisted_enemy_hps.has(enemy_id):
		return clampi(int(persisted_enemy_hps[enemy_id]), 1, maxi(fallback_max_hp, 1))
	return maxi(fallback_max_hp, 1)


func has_persisted_enemy(enemy_id: String) -> bool:
	return enemy_phase_persisted and int(persisted_enemy_hps.get(enemy_id, 0)) > 0


func clear_persisted_enemies() -> void:
	persisted_enemy_hps.clear()
	enemy_phase_persisted = false
#endregion
