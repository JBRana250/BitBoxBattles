class_name BattleEventBus
extends Resource
## Battle-scoped event bus injected into collaborators within a single battle.
## Never use as a global singleton; call clear_all_connections() on battle cleanup.

#region Signals
@warning_ignore_start("unused_signal")
signal battle_started(battle_id: String, fighter_count: int)
signal fighter_spawned(fighter_id: String, display_name: String, fighter: Fighter)
signal fighter_health_changed(fighter_id: String, current_health: int, max_health: int)
signal fighter_damaged(fighter_id: String, current_health: int, max_health: int, damage: int)
signal fighter_state_changed(fighter_id: String, state_label: String)
signal eca_rule_executed(fighter_id: String, event_label: String, rule_id: String)
signal fighter_died(snapshot: FighterDeathSnapshot)
signal post_death_effect_started(snapshot: FighterDeathSnapshot)
signal post_death_effect_finished(fighter_id: String, battle_id: String)
signal battle_ended(result: BattleResult)
signal battle_cleaned_up(battle_id: String)
signal hit_spark_requested(world_position: Vector2, normal: Vector2, color: Color, scale_multiplier: float)
signal wall_glow_requested(world_position: Vector2, normal: Vector2, color: Color, intensity: float)
signal speed_trail_requested(world_position: Vector2, world_rotation: float, texture: Texture2D, sprite_scale: Vector2, color: Color, opacity: float, duration_seconds: float)
signal hitstop_requested(duration_seconds: float, slow_time_scale: float)
signal slowdown_requested(hold_seconds: float, ramp_seconds: float, slow_time_scale: float)
signal sfx_requested(sfx_id: String, volume_db: float, pitch_scale: float)
#endregion

#region Properties
var battle_id: String = ""
#endregion

#region Creation
static func create_for_battle(p_battle_id: String) -> BattleEventBus:
	var bus := BattleEventBus.new()
	bus.battle_id = p_battle_id
	return bus
#endregion

#region Cleanup
func clear_all_connections() -> void:
	for signal_name: StringName in _all_signal_names():
		_disconnect_all(signal_name)


func _disconnect_all(signal_name: StringName) -> void:
	var connections: Array[Dictionary] = get_signal_connection_list(signal_name)
	for connection: Dictionary in connections:
		var callable_ref: Callable = connection["callable"] as Callable
		if is_connected(signal_name, callable_ref):
			disconnect(signal_name, callable_ref)


func get_total_connection_count() -> int:
	var count: int = 0
	for signal_name: StringName in _all_signal_names():
		count += get_signal_connection_list(signal_name).size()
	return count


func _all_signal_names() -> Array[StringName]:
	return [
		&"battle_started",
		&"fighter_spawned",
		&"fighter_health_changed",
		&"fighter_damaged",
		&"fighter_state_changed",
		&"eca_rule_executed",
		&"fighter_died",
		&"post_death_effect_started",
		&"post_death_effect_finished",
		&"battle_ended",
		&"battle_cleaned_up",
		&"hit_spark_requested",
		&"wall_glow_requested",
		&"speed_trail_requested",
		&"hitstop_requested",
		&"slowdown_requested",
		&"sfx_requested",
	]
#endregion
