class_name BattlePanel
extends PanelContainer
## Reusable UI panel hosting one isolated BattleController inside its own World2D.
## Displays status metadata, Start/Pause/KO Test/Clean controls, and outcome overlays.

#region Properties
@export var battle_id: String = "demo_battle"
@export var panel_title: String = "BATTLE: demo_battle"
@export var auto_start_on_ready: bool = true
@export var spawn_entries: Array[FighterSpawnEntry] = []

@export_group("Scene References")
@export var controller: BattleController
@export var title_label: Label
@export var status_label: Label
@export var start_button: Button
@export var pause_button: Button
@export var ko_test_button: Button
@export var clean_button: Button
@export var outcome_banner: PanelContainer
@export var outcome_label: Label
@export var cleaned_label: Label

var _initialized: bool = false
var _status_refresh_accum: float = 0.0
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	initialize()


func initialize() -> bool:
	if _initialized:
		return true
	if not _validate_dependencies():
		return false

	title_label.text = panel_title
	controller.battle_id = battle_id
	controller.spawn_entries = spawn_entries
	controller.auto_start = false
	if not controller.initialize():
		return false

	start_button.pressed.connect(_on_start_pressed)
	pause_button.pressed.connect(_on_pause_pressed)
	ko_test_button.pressed.connect(_on_ko_test_pressed)
	clean_button.pressed.connect(_on_clean_pressed)

	_initialized = true
	if auto_start_on_ready:
		controller.start_battle()
	_refresh_ui()
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(controller, "BattlePanel", "controller")
		and RequiredDependency.validate(title_label, "BattlePanel", "title_label")
		and RequiredDependency.validate(status_label, "BattlePanel", "status_label")
		and RequiredDependency.validate(start_button, "BattlePanel", "start_button")
		and RequiredDependency.validate(pause_button, "BattlePanel", "pause_button")
		and RequiredDependency.validate(ko_test_button, "BattlePanel", "ko_test_button")
		and RequiredDependency.validate(clean_button, "BattlePanel", "clean_button")
		and RequiredDependency.validate(outcome_banner, "BattlePanel", "outcome_banner")
		and RequiredDependency.validate(outcome_label, "BattlePanel", "outcome_label")
		and RequiredDependency.validate(cleaned_label, "BattlePanel", "cleaned_label")
	)


func _exit_tree() -> void:
	if start_button != null and start_button.pressed.is_connected(_on_start_pressed):
		start_button.pressed.disconnect(_on_start_pressed)
	if pause_button != null and pause_button.pressed.is_connected(_on_pause_pressed):
		pause_button.pressed.disconnect(_on_pause_pressed)
	if ko_test_button != null and ko_test_button.pressed.is_connected(_on_ko_test_pressed):
		ko_test_button.pressed.disconnect(_on_ko_test_pressed)
	if clean_button != null and clean_button.pressed.is_connected(_on_clean_pressed):
		clean_button.pressed.disconnect(_on_clean_pressed)
	_initialized = false
#endregion

#region Commands & Refresh
func get_event_bus() -> BattleEventBus:
	if controller == null:
		return null
	return controller.event_bus


func set_slot_profile(slot_index: int, profile: FighterProfile) -> bool:
	if profile == null or slot_index < 0 or slot_index >= spawn_entries.size():
		return false
	var current_entry: FighterSpawnEntry = spawn_entries[slot_index]
	if current_entry == null:
		return false
	var updated_entry := FighterSpawnEntry.new()
	updated_entry.fighter_id = current_entry.fighter_id
	updated_entry.profile = profile
	updated_entry.spawn_position = current_entry.spawn_position
	updated_entry.spawn_rotation = current_entry.spawn_rotation
	updated_entry.initial_velocity = current_entry.initial_velocity
	spawn_entries[slot_index] = updated_entry
	if controller != null:
		controller.spawn_entries = spawn_entries
		controller.preview_fighter_huds()
	return true


func _process(delta: float) -> void:
	if not _initialized:
		return
	_fit_camera_to_viewport()
	_status_refresh_accum += delta
	if _status_refresh_accum >= 0.08:
		_status_refresh_accum = 0.0
		_refresh_ui()


func _fit_camera_to_viewport() -> void:
	if controller == null or controller.arena == null:
		return
	var viewport: Viewport = controller.get_viewport()
	if viewport == null:
		return
	var vp_size: Vector2 = viewport.get_visible_rect().size
	var target_size: Vector2 = controller.arena.arena_size + Vector2(36.0, 36.0)
	if controller.has_side_huds():
		target_size = Vector2(controller.arena.arena_size.x + 530.0, controller.arena.arena_size.y + 40.0)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var fit_zoom: float = minf(vp_size.x / target_size.x, vp_size.y / target_size.y)
	var camera: Camera2D = viewport.get_camera_2d()
	if camera != null and not is_equal_approx(camera.zoom.x, fit_zoom):
		camera.zoom = Vector2(fit_zoom, fit_zoom)


func _refresh_ui() -> void:
	if controller == null or controller.lifecycle == null:
		return
	var state: BattleLifecycle.State = controller.lifecycle.get_state()
	var state_text: String = controller.lifecycle.get_state_label()
	var run_num: int = controller.lifecycle.get_run_count()
	var elapsed: float = controller.lifecycle.get_elapsed_seconds()
	var subs: int = controller.event_bus.get_total_connection_count() if controller.event_bus != null else 0

	status_label.text = "%s · run #%d · %.1fs · subs: %d" % [state_text, run_num, elapsed, subs]
	var running: bool = state == BattleLifecycle.State.RUNNING
	start_button.text = "Rematch" if running else "Start"
	pause_button.disabled = not running
	pause_button.text = "Resume" if controller.is_paused() else "Pause"
	ko_test_button.disabled = not running

	cleaned_label.visible = state == BattleLifecycle.State.CLEANED_UP
	var result: BattleResult = controller.lifecycle.get_last_result()
	if state == BattleLifecycle.State.ENDED and result != null:
		outcome_banner.visible = true
		if result.outcome == BattleResult.Outcome.VICTORY:
			outcome_label.text = "VICTORY — %s" % result.winner_display_name
		elif result.outcome == BattleResult.Outcome.DRAW:
			outcome_label.text = "DRAW — NO SURVIVORS"
		else:
			outcome_label.text = "ENDED"
	else:
		outcome_banner.visible = false


func _on_start_pressed() -> void:
	if controller != null:
		controller.start_battle()
		_refresh_ui()


func _on_pause_pressed() -> void:
	if controller != null:
		controller.set_paused(not controller.is_paused())
		_refresh_ui()


func _on_ko_test_pressed() -> void:
	if controller != null:
		controller.trigger_ko_test()
		_refresh_ui()


func _on_clean_pressed() -> void:
	if controller != null:
		controller.reset_battle()
		_refresh_ui()
#endregion
