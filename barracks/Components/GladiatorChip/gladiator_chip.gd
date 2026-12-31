class_name GladiatorChip
extends PanelContainer
## Displays one gladiator's identity, location, status, live HP bar, and immediate action buttons.
## Enforces the !inCombat drag-and-drop lock when picked up from the Barracks or an idle arena.

#region Signals
signal selected(instance_id: String)
signal upgrade_speed_requested(instance_id: String)
signal upgrade_power_requested(instance_id: String)
signal merge_requested(instance_id: String)
signal sell_requested(instance_id: String)
signal recall_requested(instance_id: String)
#endregion

#region Scene References
@export_group("Scene References")
@export var title_label: Label
@export var meta_label: Label
@export var status_label: Label
@export var gladiator_pen: GladiatorPen
@export var hp_bar: ProgressBar
@export var hp_label: Label
@export var speed_button: Button
@export var power_button: Button
@export var merge_button: Button
@export var recall_button: Button
@export var sell_button: Button

var _instance_id: String = ""
var _can_drag: bool = false
var _selected: bool = false
var _display_summary: String = ""
var _normal_style: StyleBoxFlat
var _selected_style: StyleBoxFlat
var _locked_style: StyleBoxFlat
#endregion

#region Lifecycle
func _ready() -> void:
	_normal_style = _make_panel_style(Color(0.102, 0.122, 0.161, 1.0), Color(0.2, 0.235, 0.306, 1.0))
	_selected_style = _make_panel_style(Color(0.129, 0.173, 0.247, 1.0), Color(0.45, 0.72, 1.0, 1.0))
	_locked_style = _make_panel_style(Color(0.118, 0.11, 0.129, 1.0), Color(0.48, 0.28, 0.28, 1.0))

	gui_input.connect(_on_gui_input)
	if is_instance_valid(gladiator_pen):
		gladiator_pen.gladiator_selected.connect(_on_pen_gladiator_selected)
	if is_instance_valid(speed_button):
		speed_button.pressed.connect(_on_speed_pressed)
	if is_instance_valid(power_button):
		power_button.pressed.connect(_on_power_pressed)
	if is_instance_valid(merge_button):
		merge_button.pressed.connect(_on_merge_pressed)
	if is_instance_valid(recall_button):
		recall_button.pressed.connect(_on_recall_pressed)
	if is_instance_valid(sell_button):
		sell_button.pressed.connect(_on_sell_pressed)


func _exit_tree() -> void:
	if gui_input.is_connected(_on_gui_input):
		gui_input.disconnect(_on_gui_input)
	if is_instance_valid(gladiator_pen) and gladiator_pen.gladiator_selected.is_connected(_on_pen_gladiator_selected):
		gladiator_pen.gladiator_selected.disconnect(_on_pen_gladiator_selected)
	if is_instance_valid(speed_button) and speed_button.pressed.is_connected(_on_speed_pressed):
		speed_button.pressed.disconnect(_on_speed_pressed)
	if is_instance_valid(power_button) and power_button.pressed.is_connected(_on_power_pressed):
		power_button.pressed.disconnect(_on_power_pressed)
	if is_instance_valid(merge_button) and merge_button.pressed.is_connected(_on_merge_pressed):
		merge_button.pressed.disconnect(_on_merge_pressed)
	if is_instance_valid(recall_button) and recall_button.pressed.is_connected(_on_recall_pressed):
		recall_button.pressed.disconnect(_on_recall_pressed)
	if is_instance_valid(sell_button) and sell_button.pressed.is_connected(_on_sell_pressed):
		sell_button.pressed.disconnect(_on_sell_pressed)
#endregion

#region Rendering
func bind_record(
	record: GladiatorRecord,
	is_selected: bool,
	can_merge_now: bool,
	speed_cost: int,
	power_cost: int,
	sell_refund: int,
	gold: int,
	compact: bool = false
) -> void:
	if record == null:
		return
	_instance_id = record.instance_id
	_can_drag = record.can_drag()
	_selected = is_selected
	_display_summary = "%s (%s)" % [record.get_display_title(), record.synergy_tag]

	if is_instance_valid(title_label):
		title_label.text = record.get_display_title()
		title_label.add_theme_color_override("font_color", record.accent_color)
	if is_instance_valid(meta_label):
		meta_label.text = "%s · %s · %s" % [record.get_location_label(), record.synergy_tag, record.role_label]
	if is_instance_valid(status_label):
		var lock_tag: String = " [LOCKED]" if record.in_combat else ""
		status_label.text = "%s%s" % [record.get_status_label(), lock_tag]
		status_label.add_theme_color_override("font_color", _status_color(record))
	if is_instance_valid(gladiator_pen):
		gladiator_pen.visible = not compact
		if compact:
			gladiator_pen.clear_fighter()
		else:
			gladiator_pen.bind_record(record)

	if is_instance_valid(hp_bar):
		hp_bar.min_value = 0.0
		hp_bar.max_value = float(maxi(record.max_hp, 1))
		hp_bar.value = float(clampi(record.hp, 0, maxi(record.max_hp, 1)))
		_apply_bar_fill(record.fighter_color if not record.is_ko else Color(0.65, 0.25, 0.25, 1.0))
	if is_instance_valid(hp_label):
		hp_label.text = "%d/%d HP · DMG %d · SPD %.2fx" % [
			clampi(record.hp, 0, maxi(record.max_hp, 1)),
			maxi(record.max_hp, 1),
			record.effective_damage,
			record.speed_multiplier,
		]

	if is_instance_valid(speed_button):
		speed_button.text = "SPD+%d (%dg)" % [record.speed_upgrade_lvl, speed_cost]
		speed_button.disabled = gold < speed_cost
	if is_instance_valid(power_button):
		power_button.text = "PWR+%d (%dg)" % [record.power_upgrade_lvl, power_cost]
		power_button.disabled = gold < power_cost
	if is_instance_valid(merge_button):
		merge_button.visible = not compact or can_merge_now
		merge_button.disabled = not can_merge_now
		merge_button.text = "Merge ★" if can_merge_now else "Merge"
	if is_instance_valid(recall_button):
		recall_button.visible = not record.is_in_barracks()
		recall_button.disabled = record.in_combat
		recall_button.text = "Recall"
	if is_instance_valid(sell_button):
		sell_button.visible = not compact
		sell_button.disabled = record.in_combat
		sell_button.text = "Sell +%dg" % sell_refund

	if _selected and _selected_style != null:
		add_theme_stylebox_override("panel", _selected_style)
	elif record.in_combat and _locked_style != null:
		add_theme_stylebox_override("panel", _locked_style)
	elif _normal_style != null:
		add_theme_stylebox_override("panel", _normal_style)

	tooltip_text = (
		"In active combat — drag and recall locked (upgrades still apply live!)"
		if record.in_combat
		else (
			"Drag the gladiator in its pen to the arena (or click to select, then press 1)"
			if not compact
			else "Drag to Barracks to recall (or click Recall)"
		)
	)


func get_instance_id_value() -> String:
	return _instance_id
#endregion

#region Drag & Input
func _get_drag_data(_at_position: Vector2) -> Variant:
	if _instance_id.is_empty() or not _can_drag:
		return null
	# In the Barracks roster, dragging must start on the gladiator itself inside its pen.
	if is_instance_valid(gladiator_pen) and gladiator_pen.visible:
		return null
	var preview := Label.new()
	preview.text = "  %s  " % _display_summary
	preview.add_theme_font_size_override("font_size", 12)
	preview.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 1.0))
	set_drag_preview(preview)
	return {"type": "gladiator", "gladiator_id": _instance_id}


func _on_pen_gladiator_selected(instance_id: String) -> void:
	selected.emit(instance_id)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			selected.emit(_instance_id)


func _on_speed_pressed() -> void:
	upgrade_speed_requested.emit(_instance_id)


func _on_power_pressed() -> void:
	upgrade_power_requested.emit(_instance_id)


func _on_merge_pressed() -> void:
	merge_requested.emit(_instance_id)


func _on_recall_pressed() -> void:
	recall_requested.emit(_instance_id)


func _on_sell_pressed() -> void:
	sell_requested.emit(_instance_id)
#endregion

#region Style Helpers
func _status_color(record: GladiatorRecord) -> Color:
	if record.is_ko:
		return Color(1.0, 0.56, 0.52, 1.0)
	match record.status:
		GladiatorRecord.Status.FIGHTING:
			return Color(0.98, 0.78, 0.42, 1.0)
		GladiatorRecord.Status.BETWEEN_ROUNDS:
			return Color(0.58, 0.80, 1.0, 1.0)
		_:
			return Color(0.55, 0.88, 0.70, 1.0)


func _apply_bar_fill(color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	hp_bar.add_theme_stylebox_override("fill", fill)


func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_content_margin_all(7)
	return box
#endregion
