class_name SandboxView
extends Control
## Top-level coordinator for scenes/sandbox.tscn.
## Wires fighter profile selection (built-in and custom), navigation, dual arenas and tests.

#region Constants
const TITLE_SCENE_PATH: String = "res://scenes/title_screen.tscn"
const FIGHTER_CREATOR_SCENE_PATH: String = "res://scenes/fighter_creator.tscn"
#endregion

#region Properties
@export_group("Scene References")
@export var back_button: Button
@export var fighter_creator_button: Button
@export var left_fighter_option: OptionButton
@export var right_fighter_option: OptionButton
@export var dual_arenas_button: Button
@export var run_tests_button: Button
@export var primary_panel: BattlePanel
@export var secondary_panel: BattlePanel
@export var event_log_panel: BattleEventLogPanel
@export var test_suite_panel: TestSuitePanel

var _entries: Array[FighterProfileStore.ProfileEntry] = []
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if not _validate_dependencies():
		return

	back_button.pressed.connect(_on_back_pressed)
	fighter_creator_button.pressed.connect(_on_fighter_creator_pressed)
	left_fighter_option.item_selected.connect(_on_left_fighter_selected)
	right_fighter_option.item_selected.connect(_on_right_fighter_selected)
	dual_arenas_button.pressed.connect(_on_toggle_dual_arenas)
	run_tests_button.pressed.connect(_on_run_tests_pressed)
	secondary_panel.visible = false
	_update_dual_button_text()

	primary_panel.initialize()
	_populate_fighter_selectors()
	if primary_panel.controller != null:
		event_log_panel.bind_battle(primary_panel.controller)
		primary_panel.controller.start_battle()
	_on_run_tests_pressed()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(back_button, "SandboxView", "back_button")
		and RequiredDependency.validate(fighter_creator_button, "SandboxView", "fighter_creator_button")
		and RequiredDependency.validate(left_fighter_option, "SandboxView", "left_fighter_option")
		and RequiredDependency.validate(right_fighter_option, "SandboxView", "right_fighter_option")
		and RequiredDependency.validate(dual_arenas_button, "SandboxView", "dual_arenas_button")
		and RequiredDependency.validate(run_tests_button, "SandboxView", "run_tests_button")
		and RequiredDependency.validate(primary_panel, "SandboxView", "primary_panel")
		and RequiredDependency.validate(secondary_panel, "SandboxView", "secondary_panel")
		and RequiredDependency.validate(event_log_panel, "SandboxView", "event_log_panel")
		and RequiredDependency.validate(test_suite_panel, "SandboxView", "test_suite_panel")
	)


func _exit_tree() -> void:
	if is_instance_valid(back_button) and back_button.pressed.is_connected(_on_back_pressed):
		back_button.pressed.disconnect(_on_back_pressed)
	if is_instance_valid(fighter_creator_button) and fighter_creator_button.pressed.is_connected(_on_fighter_creator_pressed):
		fighter_creator_button.pressed.disconnect(_on_fighter_creator_pressed)
	if is_instance_valid(left_fighter_option) and left_fighter_option.item_selected.is_connected(_on_left_fighter_selected):
		left_fighter_option.item_selected.disconnect(_on_left_fighter_selected)
	if is_instance_valid(right_fighter_option) and right_fighter_option.item_selected.is_connected(_on_right_fighter_selected):
		right_fighter_option.item_selected.disconnect(_on_right_fighter_selected)
	if is_instance_valid(dual_arenas_button) and dual_arenas_button.pressed.is_connected(_on_toggle_dual_arenas):
		dual_arenas_button.pressed.disconnect(_on_toggle_dual_arenas)
	if is_instance_valid(run_tests_button) and run_tests_button.pressed.is_connected(_on_run_tests_pressed):
		run_tests_button.pressed.disconnect(_on_run_tests_pressed)
#endregion

#region Fighter Selection
func _populate_fighter_selectors() -> void:
	_entries = FighterProfileStore.list_profiles()
	left_fighter_option.clear()
	right_fighter_option.clear()

	for i: int in range(_entries.size()):
		var entry: FighterProfileStore.ProfileEntry = _entries[i]
		var suffix: String = " *" if entry.is_custom else ""
		var label: String = "%s%s" % [entry.display_name, suffix]
		left_fighter_option.add_item(label, i)
		right_fighter_option.add_item(label, i)

	var left_id: String = _get_slot_profile_id(0)
	var right_id: String = _get_slot_profile_id(1)
	_select_by_profile_id(left_fighter_option, left_id, 0)
	_select_by_profile_id(right_fighter_option, right_id, mini(1, _entries.size() - 1))


func _get_slot_profile_id(slot_index: int) -> String:
	if primary_panel == null or slot_index < 0 or slot_index >= primary_panel.spawn_entries.size():
		return ""
	var entry: FighterSpawnEntry = primary_panel.spawn_entries[slot_index]
	if entry == null or entry.profile == null:
		return ""
	return entry.profile.profile_id


func _select_by_profile_id(option: OptionButton, profile_id: String, fallback_idx: int) -> void:
	if _entries.is_empty():
		option.selected = -1
		return
	for i: int in range(_entries.size()):
		if _entries[i].profile_id == profile_id:
			option.selected = i
			return
	option.selected = clampi(fallback_idx, 0, _entries.size() - 1)


func _on_left_fighter_selected(index: int) -> void:
	_apply_fighter_choice(0, index)


func _on_right_fighter_selected(index: int) -> void:
	_apply_fighter_choice(1, index)


func _apply_fighter_choice(slot_index: int, entry_index: int) -> void:
	if entry_index < 0 or entry_index >= _entries.size():
		return
	var selected: FighterProfileStore.ProfileEntry = _entries[entry_index]
	if selected == null or selected.profile == null:
		return
	if primary_panel.set_slot_profile(slot_index, selected.profile) and primary_panel.controller != null:
		primary_panel.controller.start_battle()
#endregion

#region Actions & Navigation
func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _on_fighter_creator_pressed() -> void:
	get_tree().change_scene_to_file(FIGHTER_CREATOR_SCENE_PATH)


func _on_toggle_dual_arenas() -> void:
	secondary_panel.visible = not secondary_panel.visible
	if secondary_panel.visible and secondary_panel.controller != null:
		secondary_panel.controller.start_battle()
	_update_dual_button_text()


func _update_dual_button_text() -> void:
	dual_arenas_button.text = "Dual Arenas: ON" if secondary_panel.visible else "Compare Dual Arenas"


func _on_run_tests_pressed() -> void:
	var counts: Vector2i = test_suite_panel.run_and_display()
	run_tests_button.text = "Run Tests (%d/%d)" % [counts.x, counts.y]
#endregion
