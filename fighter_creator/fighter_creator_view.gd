class_name FighterCreatorView
extends Control
## Top-level coordinator for scenes/fighter_creator.tscn.
## Wires profile management, FighterProfileInspector, EcaGraphWorkspace, battle preview and navigation.

#region Constants
const TITLE_SCENE_PATH: String = "res://scenes/title_screen.tscn"
const SANDBOX_SCENE_PATH: String = "res://scenes/sandbox.tscn"
const DEFAULT_OPPONENT_PATH: String = "res://fighter/profiles/past_bot.tres"
#endregion

#region Properties
@export_group("Scene References")
@export var back_button: Button
@export var sandbox_button: Button
@export var profile_option: OptionButton
@export var new_button: Button
@export var save_button: Button
@export var delete_button: Button
@export var assets_button: Button
@export var preview_button: Button
@export var feedback_label: Label
@export var inspector: FighterProfileInspector
@export var graph_workspace: EcaGraphWorkspace
@export var preview_container: Control
@export var preview_battle_panel: BattlePanel
@export var asset_gallery_overlay: Control
@export var close_gallery_button: Button
@export var asset_gallery_panel: AssetGalleryPanel

var _asset_repository: UserAssetRepository
var _entries: Array[FighterProfileStore.ProfileEntry] = []
var _current_profile: FighterProfile
var _current_is_custom: bool = false
var _current_saved_id: String = ""
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if not _validate_dependencies():
		return

	back_button.pressed.connect(_on_back_pressed)
	sandbox_button.pressed.connect(_on_sandbox_pressed)
	profile_option.item_selected.connect(_on_profile_selected)
	new_button.pressed.connect(_on_new_pressed)
	save_button.pressed.connect(_on_save_pressed)
	delete_button.pressed.connect(_on_delete_pressed)
	assets_button.pressed.connect(_on_assets_pressed)
	close_gallery_button.pressed.connect(_on_close_gallery_pressed)
	preview_button.pressed.connect(_on_preview_toggled)
	inspector.profile_changed.connect(_on_profile_changed)
	inspector.assets_imported.connect(_on_inspector_assets_imported)
	graph_workspace.graph_changed.connect(_on_graph_changed)
	asset_gallery_panel.assets_changed.connect(_on_gallery_assets_changed)

	_asset_repository = UserAssetRepository.new()
	preview_container.visible = false
	asset_gallery_overlay.visible = false
	inspector.initialize(_asset_repository)
	asset_gallery_panel.set_picker_mode(false, AssetGalleryPanel.FILTER_ALL)
	asset_gallery_panel.initialize(_asset_repository)
	graph_workspace.initialize()
	_refresh_profile_list("")
	if not _entries.is_empty():
		_load_entry(_entries[0])
	else:
		_on_new_pressed()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(back_button, "FighterCreatorView", "back_button")
		and RequiredDependency.validate(sandbox_button, "FighterCreatorView", "sandbox_button")
		and RequiredDependency.validate(profile_option, "FighterCreatorView", "profile_option")
		and RequiredDependency.validate(new_button, "FighterCreatorView", "new_button")
		and RequiredDependency.validate(save_button, "FighterCreatorView", "save_button")
		and RequiredDependency.validate(delete_button, "FighterCreatorView", "delete_button")
		and RequiredDependency.validate(assets_button, "FighterCreatorView", "assets_button")
		and RequiredDependency.validate(preview_button, "FighterCreatorView", "preview_button")
		and RequiredDependency.validate(feedback_label, "FighterCreatorView", "feedback_label")
		and RequiredDependency.validate(inspector, "FighterCreatorView", "inspector")
		and RequiredDependency.validate(graph_workspace, "FighterCreatorView", "graph_workspace")
		and RequiredDependency.validate(preview_container, "FighterCreatorView", "preview_container")
		and RequiredDependency.validate(preview_battle_panel, "FighterCreatorView", "preview_battle_panel")
		and RequiredDependency.validate(asset_gallery_overlay, "FighterCreatorView", "asset_gallery_overlay")
		and RequiredDependency.validate(close_gallery_button, "FighterCreatorView", "close_gallery_button")
		and RequiredDependency.validate(asset_gallery_panel, "FighterCreatorView", "asset_gallery_panel")
	)


func _exit_tree() -> void:
	if is_instance_valid(back_button) and back_button.pressed.is_connected(_on_back_pressed):
		back_button.pressed.disconnect(_on_back_pressed)
	if is_instance_valid(sandbox_button) and sandbox_button.pressed.is_connected(_on_sandbox_pressed):
		sandbox_button.pressed.disconnect(_on_sandbox_pressed)
	if is_instance_valid(profile_option) and profile_option.item_selected.is_connected(_on_profile_selected):
		profile_option.item_selected.disconnect(_on_profile_selected)
	if is_instance_valid(new_button) and new_button.pressed.is_connected(_on_new_pressed):
		new_button.pressed.disconnect(_on_new_pressed)
	if is_instance_valid(save_button) and save_button.pressed.is_connected(_on_save_pressed):
		save_button.pressed.disconnect(_on_save_pressed)
	if is_instance_valid(delete_button) and delete_button.pressed.is_connected(_on_delete_pressed):
		delete_button.pressed.disconnect(_on_delete_pressed)
	if is_instance_valid(assets_button) and assets_button.pressed.is_connected(_on_assets_pressed):
		assets_button.pressed.disconnect(_on_assets_pressed)
	if is_instance_valid(close_gallery_button) and close_gallery_button.pressed.is_connected(_on_close_gallery_pressed):
		close_gallery_button.pressed.disconnect(_on_close_gallery_pressed)
	if is_instance_valid(preview_button) and preview_button.pressed.is_connected(_on_preview_toggled):
		preview_button.pressed.disconnect(_on_preview_toggled)
	if is_instance_valid(inspector) and inspector.profile_changed.is_connected(_on_profile_changed):
		inspector.profile_changed.disconnect(_on_profile_changed)
	if is_instance_valid(inspector) and inspector.assets_imported.is_connected(_on_inspector_assets_imported):
		inspector.assets_imported.disconnect(_on_inspector_assets_imported)
	if is_instance_valid(graph_workspace) and graph_workspace.graph_changed.is_connected(_on_graph_changed):
		graph_workspace.graph_changed.disconnect(_on_graph_changed)
	if is_instance_valid(asset_gallery_panel) and asset_gallery_panel.assets_changed.is_connected(_on_gallery_assets_changed):
		asset_gallery_panel.assets_changed.disconnect(_on_gallery_assets_changed)
#endregion

#region Profile Management
func _refresh_profile_list(select_id: String) -> void:
	_entries = FighterProfileStore.list_profiles(FighterProfileStore.DEFAULT_CUSTOM_DIR, _asset_repository)
	profile_option.clear()
	var selected_idx: int = -1
	for i: int in range(_entries.size()):
		var entry: FighterProfileStore.ProfileEntry = _entries[i]
		var tag: String = " [Custom]" if entry.is_custom else " [Built-in]"
		profile_option.add_item("%s%s" % [entry.display_name, tag], i)
		if not select_id.is_empty() and entry.profile_id == select_id:
			selected_idx = i
	if selected_idx >= 0:
		profile_option.selected = selected_idx
	elif not _entries.is_empty():
		profile_option.selected = 0


func _load_entry(entry: FighterProfileStore.ProfileEntry) -> void:
	if entry == null or entry.profile == null:
		return
	_current_profile = entry.profile.duplicate(true) as FighterProfile
	_current_is_custom = entry.is_custom
	_current_saved_id = entry.profile_id
	var graph: EcaGraphData = null
	if entry.is_custom:
		graph = FighterProfileStore.load_custom_graph(entry.profile_id)
	if graph == null:
		graph = EcaGraphCompiler.from_events(_current_profile.eca_events)
	inspector.bind_profile(_current_profile)
	graph_workspace.load_graph_data(graph)
	delete_button.disabled = not _current_is_custom
	if not entry.warnings.is_empty():
		_set_feedback("Loaded '%s' (%s)" % [_current_profile.display_name, entry.warnings[0]], true)
	else:
		_set_feedback("Loaded '%s'" % _current_profile.display_name, false)


func _on_profile_selected(index: int) -> void:
	if index >= 0 and index < _entries.size():
		_load_entry(_entries[index])


func _on_new_pressed() -> void:
	_current_profile = FighterProfileStore.create_default_profile()
	_current_is_custom = false
	_current_saved_id = ""
	inspector.bind_profile(_current_profile)
	graph_workspace.load_graph_data(EcaGraphData.new())
	delete_button.disabled = true
	profile_option.selected = -1
	_set_feedback("New unsaved fighter", false)


func _on_save_pressed() -> void:
	if _current_profile == null:
		return
	var compile_result: EcaGraphCompiler.CompileResult = graph_workspace.compile()
	if not compile_result.is_valid():
		_set_feedback("Save blocked: %s" % compile_result.errors[0], true)
		return
	_current_profile.eca_events = compile_result.events
	var graph_data: EcaGraphData = graph_workspace.get_graph_data()
	var err: String = FighterProfileStore.save_custom_profile(_current_profile, graph_data)
	if not err.is_empty():
		_set_feedback("Save failed: %s" % err, true)
		return
	_current_is_custom = true
	_current_saved_id = _current_profile.profile_id
	delete_button.disabled = false
	_refresh_profile_list(_current_saved_id)
	_set_feedback("Saved '%s' — available in Sandbox" % _current_profile.display_name, false)


func _on_delete_pressed() -> void:
	if not _current_is_custom or _current_saved_id.is_empty():
		return
	var removed_name: String = _current_profile.display_name if _current_profile != null else _current_saved_id
	FighterProfileStore.delete_custom_profile(_current_saved_id)
	_refresh_profile_list("")
	if not _entries.is_empty():
		_load_entry(_entries[0])
	else:
		_on_new_pressed()
	_set_feedback("Deleted '%s'" % removed_name, false)


func _on_profile_changed() -> void:
	_set_feedback("Unsaved changes", false)


func _on_graph_changed() -> void:
	_set_feedback("Unsaved changes", false)


func _on_assets_pressed() -> void:
	if _asset_repository != null:
		_asset_repository.reload()
	asset_gallery_panel.refresh_gallery()
	asset_gallery_overlay.visible = true


func _on_close_gallery_pressed() -> void:
	asset_gallery_panel.stop_audio_preview()
	asset_gallery_overlay.visible = false


func _on_gallery_assets_changed() -> void:
	inspector.refresh_asset_options()


func _on_inspector_assets_imported() -> void:
	asset_gallery_panel.refresh_gallery()
#endregion

#region Battle Preview & Navigation
func _on_preview_toggled() -> void:
	if preview_container.visible:
		preview_container.visible = false
		preview_button.text = "Preview Battle"
		if preview_battle_panel.controller != null:
			preview_battle_panel.controller.reset_battle()
		return

	var compile_result: EcaGraphCompiler.CompileResult = graph_workspace.compile()
	if not compile_result.is_valid():
		_set_feedback("Preview blocked: %s" % compile_result.errors[0], true)
		return

	var preview_profile: FighterProfile = _current_profile.duplicate(true) as FighterProfile
	preview_profile.eca_events = compile_result.events
	var profile_errors: PackedStringArray = preview_profile.validate()
	if not profile_errors.is_empty():
		_set_feedback("Preview blocked: %s" % profile_errors[0], true)
		return

	var opponent: FighterProfile = load(DEFAULT_OPPONENT_PATH) as FighterProfile
	if opponent == null:
		_set_feedback("Preview opponent not found", true)
		return

	var left_entry := FighterSpawnEntry.new()
	left_entry.fighter_id = "creator_preview"
	left_entry.profile = preview_profile
	left_entry.spawn_position = Vector2(-210.0, -15.0)
	left_entry.initial_velocity = Vector2(205.0, 70.0)

	var right_entry := FighterSpawnEntry.new()
	right_entry.fighter_id = "preview_opponent"
	right_entry.profile = opponent
	right_entry.spawn_position = Vector2(210.0, 15.0)
	right_entry.initial_velocity = Vector2(-205.0, -70.0)

	var preview_entries: Array[FighterSpawnEntry] = [left_entry, right_entry]
	preview_battle_panel.spawn_entries = preview_entries
	preview_battle_panel.initialize()
	if preview_battle_panel.controller != null:
		preview_battle_panel.controller.spawn_entries = preview_entries
		preview_battle_panel.controller.start_battle()

	preview_container.visible = true
	preview_button.text = "Close Preview"
	_set_feedback("Previewing '%s'" % preview_profile.display_name, false)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _on_sandbox_pressed() -> void:
	get_tree().change_scene_to_file(SANDBOX_SCENE_PATH)


func _set_feedback(text: String, is_error: bool) -> void:
	if feedback_label == null:
		return
	feedback_label.text = text
	feedback_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.62, 0.56, 1.0) if is_error else Color(0.68, 0.72, 0.80, 1.0)
	)
#endregion
