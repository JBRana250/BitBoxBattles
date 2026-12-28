class_name BattleDemoView
extends Node2D
## Top-level Node2D coordinator for scenes/battle_demo.tscn.
## Wires the CanvasLayer UI controls (Dual Arenas toggle, Run Tests button, event log and test panel).

#region Properties
@export_group("Scene References")
@export var dual_arenas_button: Button
@export var run_tests_button: Button
@export var primary_panel: BattlePanel
@export var secondary_panel: BattlePanel
@export var event_log_panel: BattleEventLogPanel
@export var test_suite_panel: TestSuitePanel
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if not _validate_dependencies():
		return

	dual_arenas_button.pressed.connect(_on_toggle_dual_arenas)
	run_tests_button.pressed.connect(_on_run_tests_pressed)
	secondary_panel.visible = false
	_update_dual_button_text()

	primary_panel.initialize()
	if primary_panel.controller != null:
		event_log_panel.bind_battle(primary_panel.controller)
		primary_panel.controller.start_battle()
	_on_run_tests_pressed()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(dual_arenas_button, "BattleDemoView", "dual_arenas_button")
		and RequiredDependency.validate(run_tests_button, "BattleDemoView", "run_tests_button")
		and RequiredDependency.validate(primary_panel, "BattleDemoView", "primary_panel")
		and RequiredDependency.validate(secondary_panel, "BattleDemoView", "secondary_panel")
		and RequiredDependency.validate(event_log_panel, "BattleDemoView", "event_log_panel")
		and RequiredDependency.validate(test_suite_panel, "BattleDemoView", "test_suite_panel")
	)


func _exit_tree() -> void:
	if dual_arenas_button != null and dual_arenas_button.pressed.is_connected(_on_toggle_dual_arenas):
		dual_arenas_button.pressed.disconnect(_on_toggle_dual_arenas)
	if run_tests_button != null and run_tests_button.pressed.is_connected(_on_run_tests_pressed):
		run_tests_button.pressed.disconnect(_on_run_tests_pressed)
#endregion

#region Actions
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
