class_name TestSuitePanel
extends PanelContainer
## Displays deterministic Phase 2 & 3 test results in debug builds.
## Loads res://tests/battle_test_suite.gd dynamically so release exports stay clean.

#region Properties
const TEST_SUITE_PATH: String = "res://tests/battle_test_suite.gd"

@export_group("Scene References")
@export var summary_label: Label
@export var results_container: VBoxContainer
#endregion

#region Execution & Rendering
func run_and_display() -> Vector2i:
	if not RequiredDependency.validate(results_container, "TestSuitePanel", "results_container"):
		return Vector2i.ZERO
	_clear_rows()

	if not OS.is_debug_build() or not ResourceLoader.exists(TEST_SUITE_PATH):
		if summary_label != null:
			summary_label.text = "debug only"
		_add_info_row("Tests are excluded from release exports.")
		return Vector2i.ZERO

	var suite_script: GDScript = load(TEST_SUITE_PATH) as GDScript
	if suite_script == null:
		if summary_label != null:
			summary_label.text = "unavailable"
		_add_info_row("Failed to load battle_test_suite.gd")
		return Vector2i.ZERO

	var results: Array = suite_script.call("run_all")
	var passed_count: int = 0
	for entry_variant: Variant in results:
		var entry: Dictionary = entry_variant as Dictionary
		var passed: bool = bool(entry.get("passed", false))
		if passed:
			passed_count += 1
		_add_result_row(
			str(entry.get("name", "Test")),
			str(entry.get("detail", "")),
			passed
		)

	var total: int = results.size()
	if summary_label != null:
		summary_label.text = "%d/%d passed" % [passed_count, total]
		summary_label.add_theme_color_override(
			"font_color",
			Color(0.549, 0.878, 0.702, 1.0) if passed_count == total else Color(0.878, 0.376, 0.376, 1.0)
		)
	return Vector2i(passed_count, total)


func _clear_rows() -> void:
	for child: Node in results_container.get_children():
		results_container.remove_child(child)
		child.queue_free()


func _add_info_row(message: String) -> void:
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.58, 0.624, 0.71, 1.0))
	results_container.add_child(label)


func _add_result_row(test_name: String, detail: String, passed: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var badge := Label.new()
	badge.text = "[OK]" if passed else "[X]"
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override(
		"font_color",
		Color(0.369, 0.788, 0.573, 1.0) if passed else Color(0.878, 0.376, 0.376, 1.0)
	)
	badge.custom_minimum_size = Vector2(30.0, 0.0)
	row.add_child(badge)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)

	var title := Label.new()
	title.text = test_name
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.902, 0.922, 0.961, 1.0))
	col.add_child(title)

	var desc := Label.new()
	desc.text = detail
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.58, 0.624, 0.71, 1.0))
	col.add_child(desc)

	row.add_child(col)
	results_container.add_child(row)
#endregion
