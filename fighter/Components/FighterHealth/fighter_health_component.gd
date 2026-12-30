class_name FighterHealthComponent
extends Node
## Handles fighter health mutations and emits health_changed, damaged, and single died signals.

#region Properties
signal health_changed(current_health: int, maximum_health: int)
signal damaged(amount: int, current_health: int, maximum_health: int)
signal died

var runtime_state: FighterRuntimeState
var _death_emitted: bool = false
var _last_attacker_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
var _last_attacker_id: String = ""
#endregion

#region Initialization
func initialize(state: FighterRuntimeState) -> bool:
	if not _validate_dependencies(state):
		return false
	_initialize_properties(state)
	return true


func _validate_dependencies(state: FighterRuntimeState) -> bool:
	return RequiredDependency.validate(state, "FighterHealthComponent", "runtime_state")


func _initialize_properties(state: FighterRuntimeState) -> void:
	runtime_state = state
	_death_emitted = false
	_last_attacker_color = Color(-1.0, -1.0, -1.0, 1.0)
	_last_attacker_id = ""
	health_changed.emit(runtime_state.current_health, runtime_state.max_health)
#endregion

#region Health Alteration
func take_damage(
	amount: int,
	attacker_color: Color = Color(-1.0, -1.0, -1.0, 1.0),
	attacker_id: String = ""
) -> int:
	if runtime_state == null:
		ProjectLog.error("FighterHealthComponent", "take_damage called before initialize")
		return 0
	var applied_damage: int = runtime_state.apply_damage(amount)
	if applied_damage > 0:
		if attacker_color.r >= 0.0:
			_last_attacker_color = Color(attacker_color.r, attacker_color.g, attacker_color.b, 1.0)
			_last_attacker_id = attacker_id
		health_changed.emit(runtime_state.current_health, runtime_state.max_health)
		damaged.emit(applied_damage, runtime_state.current_health, runtime_state.max_health)
		if not runtime_state.is_alive and not _death_emitted:
			_death_emitted = true
			died.emit()
	return applied_damage


func has_last_attacker_color() -> bool:
	return _last_attacker_color.r >= 0.0


func get_last_attacker_color() -> Color:
	return _last_attacker_color


func get_last_attacker_id() -> String:
	return _last_attacker_id


func heal(amount: int) -> int:
	if runtime_state == null:
		ProjectLog.error("FighterHealthComponent", "heal called before initialize")
		return 0
	var applied_healing: int = runtime_state.apply_healing(amount)
	if applied_healing > 0:
		health_changed.emit(runtime_state.current_health, runtime_state.max_health)
	return applied_healing


func emit_health_snapshot() -> void:
	if runtime_state == null:
		return
	health_changed.emit(runtime_state.current_health, runtime_state.max_health)
#endregion
