class_name EcaGraphNodeView
extends GraphNode
## Native Godot GraphNode visual editor bound to exactly one EcaNodeDefinition.
## Builds typed inline controls for every Event, Action and Condition property.

#region Signals
signal definition_changed(node_id: String)
signal delete_requested(node_id: String)
#endregion

#region Properties
var definition: EcaNodeDefinition
var _building: bool = false
var _close_button_added: bool = false
#endregion

#region Setup
func setup(node_def: EcaNodeDefinition) -> bool:
	if not RequiredDependency.validate(node_def, "EcaGraphNodeView", "node_def"):
		return false
	if not RequiredDependency.validate(node_def.eca_resource, "EcaGraphNodeView", "eca_resource"):
		return false

	_building = true
	definition = node_def
	name = node_def.node_id
	title = EcaNodeCatalog.get_display_title(node_def.kind)
	position_offset = node_def.position_offset
	resizable = false
	custom_minimum_size = Vector2(248.0, 0.0)

	if not _close_button_added:
		_add_titlebar_close_button()
		_close_button_added = true
	_clear_children()
	_build_slot_header()
	_build_property_controls()
	_apply_category_style()
	_building = false
	return true


func _add_titlebar_close_button() -> void:
	var titlebar: HBoxContainer = get_titlebar_hbox()
	if titlebar == null:
		return
	var close_btn := Button.new()
	close_btn.text = "x"
	close_btn.flat = true
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(22.0, 20.0)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_color_override("font_color", Color(0.604, 0.643, 0.722, 1.0))
	close_btn.pressed.connect(func() -> void:
		if definition != null:
			delete_requested.emit(definition.node_id)
	)
	titlebar.add_child(close_btn)


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func _apply_category_style() -> void:
	var border_col: Color = Color(0.24, 0.34, 0.48, 1.0)
	match definition.category:
		EcaNodeDefinition.Category.EVENT:
			border_col = Color(0.32, 0.56, 0.84, 1.0)
		EcaNodeDefinition.Category.ACTION:
			border_col = Color(0.30, 0.62, 0.48, 1.0)
		EcaNodeDefinition.Category.CONDITION:
			border_col = Color(0.76, 0.62, 0.30, 1.0)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.106, 0.137, 0.96)
	panel_style.border_color = border_col
	panel_style.set_border_width_all(1)
	panel_style.set_content_margin_all(8)
	panel_style.set_corner_radius_all(3)

	var selected_style: StyleBoxFlat = panel_style.duplicate() as StyleBoxFlat
	selected_style.border_color = border_col.lightened(0.32)
	selected_style.set_border_width_all(2)

	var title_style := StyleBoxFlat.new()
	title_style.bg_color = border_col.darkened(0.55)
	title_style.border_color = border_col
	title_style.border_width_bottom = 1
	title_style.content_margin_left = 8.0
	title_style.content_margin_right = 4.0
	title_style.content_margin_top = 4.0
	title_style.content_margin_bottom = 4.0

	add_theme_stylebox_override("panel", panel_style)
	add_theme_stylebox_override("panel_selected", selected_style)
	add_theme_stylebox_override("titlebar", title_style)
	add_theme_stylebox_override("titlebar_selected", title_style)
#endregion

#region Slot Header & Ports
func _build_slot_header() -> void:
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)

	var left_label := Label.new()
	left_label.add_theme_font_size_override("font_size", 10)
	left_label.add_theme_color_override("font_color", Color(0.604, 0.643, 0.722, 1.0))
	left_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var right_label := Label.new()
	right_label.add_theme_font_size_override("font_size", 10)
	right_label.add_theme_color_override("font_color", Color(0.604, 0.643, 0.722, 1.0))
	right_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	header_row.add_child(left_label)
	header_row.add_child(right_label)
	add_child(header_row)

	match definition.category:
		EcaNodeDefinition.Category.EVENT:
			left_label.text = "Trigger"
			right_label.text = "Actions"
			set_slot(
				0,
				false,
				0,
				Color.WHITE,
				true,
				EcaGraphConnection.PORT_TYPE_ACTION_FLOW,
				EcaNodeCatalog.COLOR_ACTION_FLOW
			)
		EcaNodeDefinition.Category.ACTION:
			left_label.text = "Event"
			right_label.text = "Conditions"
			set_slot(
				0,
				true,
				EcaGraphConnection.PORT_TYPE_ACTION_FLOW,
				EcaNodeCatalog.COLOR_ACTION_FLOW,
				true,
				EcaGraphConnection.PORT_TYPE_CONDITION_GATE,
				EcaNodeCatalog.COLOR_CONDITION_GATE
			)
		EcaNodeDefinition.Category.CONDITION:
			left_label.text = "Action"
			right_label.text = "Gate"
			set_slot(
				0,
				true,
				EcaGraphConnection.PORT_TYPE_CONDITION_GATE,
				EcaNodeCatalog.COLOR_CONDITION_GATE,
				false,
				0,
				Color.WHITE
			)
#endregion

#region Inline Property Editors
func _build_property_controls() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	add_child(body)

	var res: Resource = definition.eca_resource
	if res is EcaEvent:
		_build_event_controls(body, res as EcaEvent)
	elif res is EcaAction:
		_build_action_controls(body, res as EcaAction)
	elif res is EcaCondition:
		_build_condition_controls(body, res as EcaCondition)


func _build_event_controls(body: VBoxContainer, ev: EcaEvent) -> void:
	_add_line_edit(body, "ID", ev.event_id, func(val: String) -> void:
		ev.event_id = val
		_emit_changed()
	)
	_add_check(body, "Enabled", ev.enabled, func(val: bool) -> void:
		ev.enabled = val
		_emit_changed()
	)
	_add_int_spin(body, "Priority", ev.priority, -1000, 1000, 1, func(val: int) -> void:
		ev.priority = val
		_emit_changed()
	)
	_add_enum(body, "Origin", ["Built-In", "Custom"], int(ev.origin), func(idx: int) -> void:
		ev.origin = idx as EcaEvent.Origin
		_emit_changed()
	)
	if ev is EcaRepeatingTimerEvent:
		var timer_ev: EcaRepeatingTimerEvent = ev as EcaRepeatingTimerEvent
		_add_float_spin(body, "Interval (s)", timer_ev.interval_seconds, 0.05, 60.0, 0.05, func(val: float) -> void:
			timer_ev.interval_seconds = val
			_emit_changed()
		)
		_add_check(body, "Trigger Immediately", timer_ev.trigger_immediately, func(val: bool) -> void:
			timer_ev.trigger_immediately = val
			_emit_changed()
		)


func _build_action_controls(body: VBoxContainer, act: EcaAction) -> void:
	_add_line_edit(body, "ID", act.action_id, func(val: String) -> void:
		act.action_id = val
		_emit_changed()
	)
	_add_check(body, "Enabled", act.enabled, func(val: bool) -> void:
		act.enabled = val
		_emit_changed()
	)

	if act is EcaAccelDashAction:
		var dash: EcaAccelDashAction = act as EcaAccelDashAction
		_add_float_spin(body, "Dash Speed", dash.dash_speed, -5000.0, 5000.0, 10.0, func(val: float) -> void:
			dash.dash_speed = val
			_emit_changed()
		)
		_add_float_spin(body, "Max Speed", dash.max_speed, 0.0, 5000.0, 10.0, func(val: float) -> void:
			dash.max_speed = val
			_emit_changed()
		)
		_add_vector2(body, "Fallback Dir", dash.fallback_direction, func(val: Vector2) -> void:
			dash.fallback_direction = val
			_emit_changed()
		)
	elif act is EcaEnemyDashAction:
		var edash: EcaEnemyDashAction = act as EcaEnemyDashAction
		_add_float_spin(body, "Dash Speed", edash.dash_speed, -5000.0, 5000.0, 10.0, func(val: float) -> void:
			edash.dash_speed = val
			_emit_changed()
		)
		_add_float_spin(body, "Max Speed", edash.max_speed, 0.0, 5000.0, 10.0, func(val: float) -> void:
			edash.max_speed = val
			_emit_changed()
		)
	elif act is EcaDamageAction:
		var dmg: EcaDamageAction = act as EcaDamageAction
		_add_enum(body, "Target", ["Self", "Target"], int(dmg.target_mode), func(idx: int) -> void:
			dmg.target_mode = idx as EcaDamageAction.TargetMode
			_emit_changed()
		)
		_add_int_spin(body, "Amount", dmg.amount, 0, 100000, 1, func(val: int) -> void:
			dmg.amount = val
			_emit_changed()
		)
		_add_float_spin(body, "Variance", dmg.damage_variance, 0.0, 0.9, 0.05, func(val: float) -> void:
			dmg.damage_variance = val
			_emit_changed()
		)
	elif act is EcaHealAction:
		var heal: EcaHealAction = act as EcaHealAction
		_add_enum(body, "Target", ["Self", "Target"], int(heal.target_mode), func(idx: int) -> void:
			heal.target_mode = idx as EcaHealAction.TargetMode
			_emit_changed()
		)
		_add_int_spin(body, "Amount", heal.amount, 0, 100000, 1, func(val: int) -> void:
			heal.amount = val
			_emit_changed()
		)
	elif act is EcaImpulseAction:
		var imp: EcaImpulseAction = act as EcaImpulseAction
		_add_enum(body, "Target", ["Self", "Target"], int(imp.target_mode), func(idx: int) -> void:
			imp.target_mode = idx as EcaImpulseAction.TargetMode
			_emit_changed()
		)
		_add_float_spin(body, "Magnitude", imp.impulse_magnitude, -10000.0, 10000.0, 10.0, func(val: float) -> void:
			imp.impulse_magnitude = val
			_emit_changed()
		)
		_add_vector2(body, "Direction", imp.direction, func(val: Vector2) -> void:
			imp.direction = val
			_emit_changed()
		)
	elif act is EcaHitSparkAction:
		var spark: EcaHitSparkAction = act as EcaHitSparkAction
		_add_check(body, "Use Fighter Color", spark.use_owner_fighter_color, func(val: bool) -> void:
			spark.use_owner_fighter_color = val
			_emit_changed()
		)
		_add_color(body, "Color", spark.spark_color, func(val: Color) -> void:
			spark.spark_color = val
			_emit_changed()
		)
		_add_float_spin(body, "Opacity", spark.opacity, 0.0, 1.0, 0.05, func(val: float) -> void:
			spark.opacity = val
			_emit_changed()
		)
		_add_float_spin(body, "Scale", spark.scale_multiplier, 0.1, 5.0, 0.05, func(val: float) -> void:
			spark.scale_multiplier = val
			_emit_changed()
		)
		_add_check(body, "Scale w/ Damage", spark.scale_with_damage, func(val: bool) -> void:
			spark.scale_with_damage = val
			_emit_changed()
		)
		_add_float_spin(body, "Ref Damage", spark.reference_damage, 1.0, 500.0, 1.0, func(val: float) -> void:
			spark.reference_damage = val
			_emit_changed()
		)
		_add_float_spin(body, "Min Scale", spark.min_damage_scale, 0.1, 2.0, 0.05, func(val: float) -> void:
			spark.min_damage_scale = val
			_emit_changed()
		)
		_add_float_spin(body, "Max Scale", spark.max_damage_scale, 0.5, 5.0, 0.05, func(val: float) -> void:
			spark.max_damage_scale = val
			_emit_changed()
		)
		_add_check(body, "Require Damage", spark.require_damage_dealt, func(val: bool) -> void:
			spark.require_damage_dealt = val
			_emit_changed()
		)
	elif act is EcaWallGlowAction:
		var glow: EcaWallGlowAction = act as EcaWallGlowAction
		_add_check(body, "Use Fighter Color", glow.use_owner_fighter_color, func(val: bool) -> void:
			glow.use_owner_fighter_color = val
			_emit_changed()
		)
		_add_color(body, "Color", glow.glow_color, func(val: Color) -> void:
			glow.glow_color = val
			_emit_changed()
		)
		_add_float_spin(body, "Intensity", glow.intensity_multiplier, 0.1, 3.0, 0.05, func(val: float) -> void:
			glow.intensity_multiplier = val
			_emit_changed()
		)
		_add_float_spin(body, "Ref Speed", glow.reference_speed, 50.0, 1500.0, 10.0, func(val: float) -> void:
			glow.reference_speed = val
			_emit_changed()
		)
	elif act is EcaSpeedTrailAction:
		var trail: EcaSpeedTrailAction = act as EcaSpeedTrailAction
		_add_float_spin(body, "Min Speed", trail.min_speed, 0.0, 3000.0, 10.0, func(val: float) -> void:
			trail.min_speed = val
			_emit_changed()
		)
		_add_float_spin(body, "Max Speed", trail.max_speed, 10.0, 3000.0, 10.0, func(val: float) -> void:
			trail.max_speed = val
			_emit_changed()
		)
		_add_check(body, "Use Fighter Color", trail.use_owner_fighter_color, func(val: bool) -> void:
			trail.use_owner_fighter_color = val
			_emit_changed()
		)
		_add_color(body, "Color", trail.trail_color, func(val: Color) -> void:
			trail.trail_color = val
			_emit_changed()
		)
		_add_float_spin(body, "Opacity", trail.base_opacity, 0.05, 1.0, 0.05, func(val: float) -> void:
			trail.base_opacity = val
			_emit_changed()
		)
		_add_float_spin(body, "Duration", trail.base_duration, 0.05, 1.0, 0.02, func(val: float) -> void:
			trail.base_duration = val
			_emit_changed()
		)
		_add_float_spin(body, "Scale", trail.scale_multiplier, 0.25, 2.5, 0.05, func(val: float) -> void:
			trail.scale_multiplier = val
			_emit_changed()
		)
	elif act is EcaHitstopAction:
		var hs: EcaHitstopAction = act as EcaHitstopAction
		_add_float_spin(body, "Base (s)", hs.base_duration, 0.0, 0.5, 0.005, func(val: float) -> void:
			hs.base_duration = val
			_emit_changed()
		)
		_add_float_spin(body, "Dmg Scale", hs.damage_duration_scale, 0.0, 0.05, 0.0005, func(val: float) -> void:
			hs.damage_duration_scale = val
			_emit_changed()
		)
		_add_float_spin(body, "KB Scale", hs.knockback_duration_scale, 0.0, 0.01, 0.00005, func(val: float) -> void:
			hs.knockback_duration_scale = val
			_emit_changed()
		)
		_add_float_spin(body, "Max (s)", hs.max_duration, 0.01, 0.5, 0.01, func(val: float) -> void:
			hs.max_duration = val
			_emit_changed()
		)
		_add_float_spin(body, "Time Scale", hs.time_scale, 0.01, 0.5, 0.01, func(val: float) -> void:
			hs.time_scale = val
			_emit_changed()
		)
		_add_check(body, "Require Damage", hs.require_damage_dealt, func(val: bool) -> void:
			hs.require_damage_dealt = val
			_emit_changed()
		)
	elif act is EcaPlaySfxAction:
		var sfx: EcaPlaySfxAction = act as EcaPlaySfxAction
		_add_line_edit(body, "SFX ID", sfx.sfx_id, func(val: String) -> void:
			sfx.sfx_id = val
			_emit_changed()
		)
		_add_enum(body, "When", ["Any", "No Damage", "Normal Hit", "Big Hit"], int(sfx.damage_mode), func(idx: int) -> void:
			sfx.damage_mode = idx as EcaPlaySfxAction.DamageMode
			_emit_changed()
		)
		_add_int_spin(body, "Big Hit >=", sfx.big_hit_threshold, 1, 100000, 1, func(val: int) -> void:
			sfx.big_hit_threshold = val
			_emit_changed()
		)
		_add_float_spin(body, "Volume dB", sfx.volume_db, -40.0, 12.0, 0.5, func(val: float) -> void:
			sfx.volume_db = val
			_emit_changed()
		)
		_add_float_spin(body, "Pitch", sfx.pitch_scale, 0.25, 4.0, 0.05, func(val: float) -> void:
			sfx.pitch_scale = val
			_emit_changed()
		)
	elif act is EcaPostDeathPulseAction:
		_add_hint(body, "Post-death safe (uses snapshot)")
	elif act is EcaContactAttackAction:
		_add_hint(body, "Uses fighter contact stats")
	elif act is EcaQueueDeleteAction:
		_add_hint(body, "Queues owner fighter deletion")


func _build_condition_controls(body: VBoxContainer, cond: EcaCondition) -> void:
	if cond is EcaStateCondition:
		var sc: EcaStateCondition = cond as EcaStateCondition
		_add_enum(body, "State", ["Active", "Inactive"], int(sc.required_state), func(idx: int) -> void:
			sc.required_state = idx as FighterStateMachineComponent.State
			_emit_changed()
		)
	elif cond is EcaHealthCondition:
		var hc: EcaHealthCondition = cond as EcaHealthCondition
		_add_enum(body, "Compare", ["<", "<=", ">", ">=", "=="], int(hc.comparison), func(idx: int) -> void:
			hc.comparison = idx as EcaHealthCondition.Comparison
			_emit_changed()
		)
		_add_check(body, "Use Ratio (0..1)", hc.use_ratio, func(val: bool) -> void:
			hc.use_ratio = val
			_emit_changed()
		)
		_add_float_spin(body, "Threshold", hc.threshold, 0.0, 100000.0, 0.05, func(val: float) -> void:
			hc.threshold = val
			_emit_changed()
		)
		_add_hint(body, "Post-death safe")
	elif cond is EcaSpeedCondition:
		var spc: EcaSpeedCondition = cond as EcaSpeedCondition
		_add_enum(body, "Compare", [">=", ">", "<=", "<"], int(spc.comparison), func(idx: int) -> void:
			spc.comparison = idx as EcaSpeedCondition.Comparison
			_emit_changed()
		)
		_add_float_spin(body, "Speed", spc.threshold, 0.0, 5000.0, 10.0, func(val: float) -> void:
			spc.threshold = val
			_emit_changed()
		)
#endregion

#region Control Helpers
func _add_labeled_row(body: VBoxContainer, label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(78.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80, 1.0))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	row.add_child(control)
	body.add_child(row)


func _add_line_edit(body: VBoxContainer, label_text: String, initial: String, on_change: Callable) -> void:
	var edit := LineEdit.new()
	edit.text = initial
	edit.add_theme_font_size_override("font_size", 11)
	edit.text_changed.connect(on_change)
	_add_labeled_row(body, label_text, edit)


func _add_check(body: VBoxContainer, label_text: String, initial: bool, on_change: Callable) -> void:
	var check := CheckBox.new()
	check.text = label_text
	check.button_pressed = initial
	check.add_theme_font_size_override("font_size", 11)
	check.toggled.connect(on_change)
	body.add_child(check)


func _add_int_spin(
	body: VBoxContainer,
	label_text: String,
	initial: int,
	min_v: int,
	max_v: int,
	step_v: int,
	on_change: Callable
) -> void:
	var spin := SpinBox.new()
	spin.min_value = float(min_v)
	spin.max_value = float(max_v)
	spin.step = float(step_v)
	spin.value = float(initial)
	spin.add_theme_font_size_override("font_size", 11)
	spin.value_changed.connect(func(v: float) -> void:
		on_change.call(int(round(v)))
	)
	_add_labeled_row(body, label_text, spin)


func _add_float_spin(
	body: VBoxContainer,
	label_text: String,
	initial: float,
	min_v: float,
	max_v: float,
	step_v: float,
	on_change: Callable
) -> void:
	var spin := SpinBox.new()
	spin.min_value = min_v
	spin.max_value = max_v
	spin.step = step_v
	spin.allow_greater = false
	spin.value = initial
	spin.add_theme_font_size_override("font_size", 11)
	spin.value_changed.connect(on_change)
	_add_labeled_row(body, label_text, spin)


func _add_enum(body: VBoxContainer, label_text: String, items: Array[String], initial: int, on_change: Callable) -> void:
	var opt := OptionButton.new()
	opt.add_theme_font_size_override("font_size", 11)
	for item: String in items:
		opt.add_item(item)
	opt.selected = clampi(initial, 0, maxi(items.size() - 1, 0))
	opt.item_selected.connect(on_change)
	_add_labeled_row(body, label_text, opt)


func _add_vector2(body: VBoxContainer, label_text: String, initial: Vector2, on_change: Callable) -> void:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 4)
	var spin_x := SpinBox.new()
	spin_x.min_value = -10.0
	spin_x.max_value = 10.0
	spin_x.step = 0.1
	spin_x.value = initial.x
	spin_x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var spin_y := SpinBox.new()
	spin_y.min_value = -10.0
	spin_y.max_value = 10.0
	spin_y.step = 0.1
	spin_y.value = initial.y
	spin_y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var emit_vec := func(_v: float) -> void:
		on_change.call(Vector2(spin_x.value, spin_y.value))
	spin_x.value_changed.connect(emit_vec)
	spin_y.value_changed.connect(emit_vec)
	container.add_child(spin_x)
	container.add_child(spin_y)
	_add_labeled_row(body, label_text, container)


func _add_color(body: VBoxContainer, label_text: String, initial: Color, on_change: Callable) -> void:
	var picker := ColorPickerButton.new()
	picker.color = initial
	picker.custom_minimum_size = Vector2(0.0, 22.0)
	picker.color_changed.connect(on_change)
	_add_labeled_row(body, label_text, picker)


func _add_hint(body: VBoxContainer, text: String) -> void:
	var hint := Label.new()
	hint.text = text
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.557, 0.596, 0.678, 1.0))
	body.add_child(hint)


func _emit_changed() -> void:
	if _building or definition == null:
		return
	definition_changed.emit(definition.node_id)
#endregion
