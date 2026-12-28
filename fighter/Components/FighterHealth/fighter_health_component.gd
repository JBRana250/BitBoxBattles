class_name FighterHealthComponent
extends Node
## Handles health AND health bar display

#region Properties
signal health_changed(current_health: int, maximum_health: int)
signal died

@export var health_bar: ProgressBar

var runtime_state: FighterRuntimeState
var _death_emitted: bool = false
#endregion

#region Initialization
func initialize(state: FighterRuntimeState) -> bool:
	if not _validate_dependencies(state):
		return false
	_initialize_properties(state)
	return true

func _validate_dependencies(state: FighterRuntimeState) -> bool:
	return (
		RequiredDependency.validate(state, "FighterHealthComponent", "runtime_state")
		and RequiredDependency.validate(health_bar, "FighterHealthComponent", "health_bar")
	)

func _initialize_properties(state: FighterRuntimeState):
	runtime_state = state
	health_bar.min_value = 0
	health_bar.max_value = runtime_state.max_health
	_update_display()
#endregion

#region Health Alteration
func take_damage(amount: int) -> int:
	if runtime_state == null:
		ProjectLog.error("FighterHealthComponent", "take_damage called before initialize")
		return 0
	var applied_damage: int = runtime_state.apply_damage(amount)
	if applied_damage > 0:
		_update_display()
		if not runtime_state.is_alive and not _death_emitted:
			_death_emitted = true
			died.emit()
	return applied_damage


func heal(amount: int) -> int:
	if runtime_state == null:
		ProjectLog.error("FighterHealthComponent", "heal called before initialize")
		return 0
	var applied_healing: int = runtime_state.apply_healing(amount)
	if applied_healing > 0:
		_update_display()
	return applied_healing
#endregion

#region Display
func _update_display() -> void:
	health_bar.value = runtime_state.current_health
	health_changed.emit(runtime_state.current_health, runtime_state.max_health)
#endregion
