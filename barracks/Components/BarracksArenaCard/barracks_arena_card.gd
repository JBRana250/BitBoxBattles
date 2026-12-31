class_name BarracksArenaCard
extends PanelContainer
## Hosts one live BattleController inside an isolated SubViewport for the Barracks dashboard.
## Accepts gladiator drag-and-drop for staging or unfiltered hot-drops and displays arena metadata.

#region Signals
signal gladiator_dropped(arena_id: String, gladiator_id: String)
signal tier_changed(arena_id: String, tier: ArenaSlotState.CapacityTier)
signal start_wave_requested(arena_id: String)
signal assign_selected_requested(arena_id: String)
#endregion

#region Scene References
@export_group("Scene References")
@export var controller: BattleController
@export var title_label: Label
@export var tier_option: OptionButton
@export var wave_label: Label
@export var synergy_label: Label
@export var status_label: Label
@export var assign_button: Button
@export var wave_button: Button
@export var assigned_container: VBoxContainer
@export var drop_overlay: ColorRect

var arena_id: String = ""
var _initialized: bool = false
var _can_accept_drop_cb: Callable = Callable()
#endregion

#region Lifecycle & Initialization
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if is_instance_valid(tier_option):
		_populate_tiers()
		tier_option.item_selected.connect(_on_tier_selected)
	if is_instance_valid(wave_button):
		wave_button.pressed.connect(_on_wave_pressed)
	if is_instance_valid(assign_button):
		assign_button.pressed.connect(_on_assign_pressed)
	if is_instance_valid(drop_overlay):
		drop_overlay.visible = false


func initialize(slot_state: ArenaSlotState, can_accept_drop_cb: Callable) -> bool:
	if _initialized:
		return true
	if not _validate_dependencies() or slot_state == null:
		return false
	arena_id = slot_state.arena_id
	_can_accept_drop_cb = can_accept_drop_cb
	title_label.text = slot_state.display_name
	if is_instance_valid(tier_option):
		tier_option.selected = int(slot_state.capacity_tier)
	controller.battle_id = arena_id
	controller.auto_start = false
	if not controller.initialize():
		return false
	_initialized = true
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(controller, "BarracksArenaCard", "controller")
		and RequiredDependency.validate(title_label, "BarracksArenaCard", "title_label")
		and RequiredDependency.validate(wave_label, "BarracksArenaCard", "wave_label")
		and RequiredDependency.validate(synergy_label, "BarracksArenaCard", "synergy_label")
		and RequiredDependency.validate(status_label, "BarracksArenaCard", "status_label")
		and RequiredDependency.validate(assigned_container, "BarracksArenaCard", "assigned_container")
	)


func _exit_tree() -> void:
	if is_instance_valid(tier_option) and tier_option.item_selected.is_connected(_on_tier_selected):
		tier_option.item_selected.disconnect(_on_tier_selected)
	if is_instance_valid(wave_button) and wave_button.pressed.is_connected(_on_wave_pressed):
		wave_button.pressed.disconnect(_on_wave_pressed)
	if is_instance_valid(assign_button) and assign_button.pressed.is_connected(_on_assign_pressed):
		assign_button.pressed.disconnect(_on_assign_pressed)
	_initialized = false
#endregion

#region Frame & Display
func _process(_delta: float) -> void:
	if not _initialized:
		return
	_fit_camera_to_viewport()


func _fit_camera_to_viewport() -> void:
	if controller == null or controller.arena == null:
		return
	var viewport: Viewport = controller.get_viewport()
	if viewport == null:
		return
	var vp_size: Vector2 = viewport.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var target_size: Vector2 = controller.arena.arena_size + Vector2(36.0, 36.0)
	var fit_zoom: float = minf(vp_size.x / target_size.x, vp_size.y / target_size.y)
	var camera: Camera2D = viewport.get_camera_2d()
	if camera != null and not is_equal_approx(camera.zoom.x, fit_zoom):
		camera.zoom = Vector2(fit_zoom, fit_zoom)


func update_header(slot_state: ArenaSlotState, assigned_count: int, can_assign_selected: bool) -> void:
	if slot_state == null:
		return
	wave_label.text = "Wave %d · %d/%d slots" % [slot_state.wave_number, assigned_count, slot_state.get_player_capacity()]
	if slot_state.active_synergy_tag.is_empty():
		synergy_label.text = "No synergy"
		synergy_label.add_theme_color_override("font_color", Color(0.557, 0.596, 0.678, 1.0))
	else:
		var hp_pct: int = int(round(slot_state.synergy_hp_bonus_pct * 100.0))
		var atk_pct: int = int(round(slot_state.synergy_atk_bonus_pct * 100.0))
		synergy_label.text = "%s +%d%% HP / +%d%% ATK" % [slot_state.active_synergy_tag, hp_pct, atk_pct]
		synergy_label.add_theme_color_override("font_color", Color(0.549, 0.878, 0.702, 1.0))

	if slot_state.wave_active:
		status_label.text = "LIVE · %s (hot-drop OK, no i-frames)" % slot_state.get_tier_label()
		status_label.add_theme_color_override("font_color", Color(0.98, 0.78, 0.42, 1.0))
	else:
		status_label.text = "%s · Next wave in %.1fs" % [slot_state.last_outcome_label, maxf(slot_state.wave_timer_remaining, 0.0)]
		status_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.85, 1.0))

	if is_instance_valid(wave_button):
		wave_button.text = "Active" if slot_state.wave_active else "Next Wave"
		wave_button.disabled = slot_state.wave_active
	if is_instance_valid(assign_button):
		assign_button.disabled = not can_assign_selected
		assign_button.text = "Hot-Drop" if slot_state.wave_active else "Assign"


func clear_assigned_chips() -> void:
	if not is_instance_valid(assigned_container):
		return
	for child: Node in assigned_container.get_children():
		assigned_container.remove_child(child)
		child.queue_free()


func get_event_bus() -> BattleEventBus:
	return controller.event_bus if controller != null else null
#endregion

#region Drag-and-Drop Target
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_instance_valid(drop_overlay):
		drop_overlay.visible = false


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var accepted: bool = false
	if data is Dictionary:
		var payload: Dictionary = data as Dictionary
		if str(payload.get("type", "")) == "gladiator":
			var gladiator_id: String = str(payload.get("gladiator_id", ""))
			if not gladiator_id.is_empty():
				if _can_accept_drop_cb.is_valid():
					accepted = bool(_can_accept_drop_cb.call(arena_id, gladiator_id))
				else:
					accepted = true
	if is_instance_valid(drop_overlay):
		drop_overlay.visible = accepted
	return accepted


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var payload: Dictionary = data as Dictionary
	var gladiator_id: String = str(payload.get("gladiator_id", ""))
	if not gladiator_id.is_empty():
		gladiator_dropped.emit(arena_id, gladiator_id)
	if is_instance_valid(drop_overlay):
		drop_overlay.visible = false
#endregion

#region Signal Handlers
func _populate_tiers() -> void:
	tier_option.clear()
	tier_option.add_item("1v1", ArenaSlotState.CapacityTier.MODE_1V1)
	tier_option.add_item("2v1", ArenaSlotState.CapacityTier.MODE_2V1)
	tier_option.add_item("2v2", ArenaSlotState.CapacityTier.MODE_2V2)
	tier_option.add_item("FFA", ArenaSlotState.CapacityTier.MODE_FFA)


func _on_tier_selected(index: int) -> void:
	var tier_id: int = tier_option.get_item_id(index)
	tier_changed.emit(arena_id, tier_id as ArenaSlotState.CapacityTier)


func _on_wave_pressed() -> void:
	start_wave_requested.emit(arena_id)


func _on_assign_pressed() -> void:
	assign_selected_requested.emit(arena_id)
#endregion
