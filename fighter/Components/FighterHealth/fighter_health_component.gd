class_name FighterHealthComponent
extends Node
## Handles fighter health changes, styled health bar display and HP readout label.

#region Properties
signal health_changed(current_health: int, maximum_health: int)
signal damaged(amount: int, current_health: int, maximum_health: int)
signal died

@export var health_bar: ProgressBar
@export var health_label: Label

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


func _initialize_properties(state: FighterRuntimeState) -> void:
	runtime_state = state
	_death_emitted = false
	health_bar.min_value = 0
	health_bar.max_value = runtime_state.max_health
	_apply_bar_style()
	_update_display()


func _apply_bar_style() -> void:
	var bg_box := StyleBoxFlat.new()
	bg_box.bg_color = Color(0.059, 0.071, 0.094, 1.0)
	bg_box.border_color = Color(0.231, 0.267, 0.337, 1.0)
	bg_box.set_border_width_all(1)

	var fill_box := StyleBoxFlat.new()
	fill_box.bg_color = runtime_state.health_bar_color
	fill_box.set_content_margin_all(1)

	health_bar.add_theme_stylebox_override("background", bg_box)
	health_bar.add_theme_stylebox_override("fill", fill_box)
#endregion

#region Health Alteration
func take_damage(amount: int) -> int:
	if runtime_state == null:
		ProjectLog.error("FighterHealthComponent", "take_damage called before initialize")
		return 0
	var applied_damage: int = runtime_state.apply_damage(amount)
	if applied_damage > 0:
		_update_display()
		damaged.emit(applied_damage, runtime_state.current_health, runtime_state.max_health)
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
	if health_label != null:
		health_label.text = "%d/%d HP" % [runtime_state.current_health, runtime_state.max_health]
	health_changed.emit(runtime_state.current_health, runtime_state.max_health)
#endregion
