class_name ArenaSlotState
extends RefCounted
## Holds state and capacity tier rules for one arena on the Barracks multi-arena dashboard.
## Supports 1v1, 2v1, 2v2, and FFA wave setups without owning battle scene nodes.

#region Enums
enum CapacityTier {
	MODE_1V1,
	MODE_2V1,
	MODE_2V2,
	MODE_FFA,
}
#endregion

#region Properties
var arena_id: String = ""
var display_name: String = ""
var capacity_tier: CapacityTier = CapacityTier.MODE_1V1
var wave_number: int = 1
var wave_timer_remaining: float = 0.0
var wave_active: bool = false
var last_outcome_label: String = "Ready"
var last_gold_earned: int = 0
var active_synergy_tag: String = ""
var synergy_hp_bonus_pct: float = 0.0
var synergy_atk_bonus_pct: float = 0.0
#endregion

#region Factory & Rules
static func create(p_arena_id: String, p_display_name: String, p_tier: CapacityTier) -> ArenaSlotState:
	var slot := ArenaSlotState.new()
	slot.arena_id = p_arena_id
	slot.display_name = p_display_name
	slot.capacity_tier = p_tier
	slot.wave_timer_remaining = 0.6
	return slot


func get_player_capacity() -> int:
	match capacity_tier:
		CapacityTier.MODE_1V1:
			return 1
		CapacityTier.MODE_2V1:
			return 2
		CapacityTier.MODE_2V2:
			return 2
		CapacityTier.MODE_FFA:
			return 2
	return 1


func get_enemy_count() -> int:
	match capacity_tier:
		CapacityTier.MODE_1V1:
			return 1
		CapacityTier.MODE_2V1:
			return 1
		CapacityTier.MODE_2V2:
			return 2
		CapacityTier.MODE_FFA:
			return 2
	return 1


func uses_ffa_teams() -> bool:
	return capacity_tier == CapacityTier.MODE_FFA


func get_tier_label() -> String:
	match capacity_tier:
		CapacityTier.MODE_1V1:
			return "1v1"
		CapacityTier.MODE_2V1:
			return "2v1"
		CapacityTier.MODE_2V2:
			return "2v2"
		CapacityTier.MODE_FFA:
			return "FFA"
	return "1v1"
#endregion
