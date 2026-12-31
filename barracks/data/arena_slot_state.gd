class_name ArenaSlotState
extends RefCounted
## Holds state for one eternal arena on the Barracks dashboard.
## Tracks periodic enemy spawning, kill rewards, threshold gating, and active synergy.

#region Properties
var arena_id: String = ""
var display_name: String = ""
var max_player_slots: int = 0
var enemy_archetype_id: String = BarracksConfig.STARTING_ARENA_ENEMY_ARCHETYPE_ID
var enemy_spawn_threshold: int = BarracksConfig.STARTING_ARENA_ENEMY_THRESHOLD
var enemy_spawn_interval: float = BarracksConfig.ENEMY_SPAWN_INTERVAL_SECONDS
var enemy_spawn_timer: float = BarracksConfig.ENEMY_SPAWN_INTERVAL_SECONDS
var kill_gold_reward: int = BarracksConfig.ENEMY_KILL_GOLD_REWARD
var enemies_killed: int = 0
var last_outcome_label: String = "Eternal"
var last_gold_earned: int = 0
var active_synergy_tag: String = ""
var synergy_hp_bonus_pct: float = 0.0
var synergy_atk_bonus_pct: float = 0.0
#endregion

#region Factory & Rules
static func create(
	p_arena_id: String,
	p_display_name: String,
	p_max_player_slots: int = 0,
	p_enemy_archetype_id: String = BarracksConfig.STARTING_ARENA_ENEMY_ARCHETYPE_ID,
	p_enemy_spawn_threshold: int = BarracksConfig.STARTING_ARENA_ENEMY_THRESHOLD,
	p_enemy_spawn_interval: float = BarracksConfig.ENEMY_SPAWN_INTERVAL_SECONDS,
	p_kill_gold_reward: int = BarracksConfig.ENEMY_KILL_GOLD_REWARD
) -> ArenaSlotState:
	var slot := ArenaSlotState.new()
	slot.arena_id = p_arena_id
	slot.display_name = p_display_name
	slot.max_player_slots = maxi(p_max_player_slots, 0)
	slot.enemy_archetype_id = p_enemy_archetype_id
	slot.enemy_spawn_threshold = maxi(p_enemy_spawn_threshold, 0)
	slot.enemy_spawn_interval = maxf(p_enemy_spawn_interval, 0.25)
	slot.enemy_spawn_timer = slot.enemy_spawn_interval
	slot.kill_gold_reward = maxi(p_kill_gold_reward, 0)
	return slot


func is_flexible() -> bool:
	return max_player_slots <= 0


func can_accept_player(current_count: int) -> bool:
	return is_flexible() or current_count < max_player_slots


func can_spawn_enemy(alive_enemy_count: int) -> bool:
	# Do not spawn if alive enemies exceed the threshold (starting arena threshold = 1 stops at > 1).
	return maxi(alive_enemy_count, 0) <= enemy_spawn_threshold


func get_slot_summary(assigned_count: int) -> String:
	if is_flexible():
		return "%d assigned" % assigned_count
	return "%d/%d assigned" % [assigned_count, max_player_slots]
#endregion
