class_name AssetGalleryPanel
extends PanelContainer
## Minimalistic reusable User Asset Gallery for importing, previewing, filtering and deleting assets.
## Works both standalone and in picker mode for selecting image assets inside Fighter Creator.

#region Signals
signal asset_selected(record: UserAssetRecord)
signal assets_changed()
#endregion

#region Constants
const ITEM_SCENE_PATH: String = "res://fighter_creator/Components/AssetGalleryItem/asset_gallery_item.tscn"
const FILTER_ALL: int = -1
#endregion

#region Properties
@export_group("Scene References")
@export var filter_all_button: Button
@export var filter_images_button: Button
@export var filter_audio_button: Button
@export var import_image_button: Button
@export var import_audio_button: Button
@export var refresh_button: Button
@export var status_label: Label
@export var empty_label: Label
@export var asset_grid: HFlowContainer
@export var image_file_dialog: FileDialog
@export var audio_file_dialog: FileDialog
@export var audio_preview_player: AudioStreamPlayer

var _repository: UserAssetRepository
var _item_scene: PackedScene
var _filter_kind: int = FILTER_ALL
var _picker_mode: bool = false
var _playing_asset_id: String = ""
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not _initialized:
		initialize()


func initialize(repository: UserAssetRepository = null) -> bool:
	cleanup()
	if not _validate_dependencies():
		return false

	_repository = repository if repository != null else UserAssetRepository.new()
	_item_scene = ResourceLoader.load(ITEM_SCENE_PATH) as PackedScene
	if not RequiredDependency.validate(_item_scene, "AssetGalleryPanel", "item_scene"):
		return false

	filter_all_button.pressed.connect(_on_filter_all_pressed)
	filter_images_button.pressed.connect(_on_filter_images_pressed)
	filter_audio_button.pressed.connect(_on_filter_audio_pressed)
	import_image_button.pressed.connect(_on_import_image_pressed)
	import_audio_button.pressed.connect(_on_import_audio_pressed)
	refresh_button.pressed.connect(_on_refresh_pressed)
	image_file_dialog.file_selected.connect(_on_image_file_selected)
	audio_file_dialog.file_selected.connect(_on_audio_file_selected)
	audio_preview_player.finished.connect(_on_audio_finished)

	_initialized = true
	_sync_filter_buttons()
	refresh_gallery()
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(filter_all_button, "AssetGalleryPanel", "filter_all_button")
		and RequiredDependency.validate(filter_images_button, "AssetGalleryPanel", "filter_images_button")
		and RequiredDependency.validate(filter_audio_button, "AssetGalleryPanel", "filter_audio_button")
		and RequiredDependency.validate(import_image_button, "AssetGalleryPanel", "import_image_button")
		and RequiredDependency.validate(import_audio_button, "AssetGalleryPanel", "import_audio_button")
		and RequiredDependency.validate(refresh_button, "AssetGalleryPanel", "refresh_button")
		and RequiredDependency.validate(status_label, "AssetGalleryPanel", "status_label")
		and RequiredDependency.validate(empty_label, "AssetGalleryPanel", "empty_label")
		and RequiredDependency.validate(asset_grid, "AssetGalleryPanel", "asset_grid")
		and RequiredDependency.validate(image_file_dialog, "AssetGalleryPanel", "image_file_dialog")
		and RequiredDependency.validate(audio_file_dialog, "AssetGalleryPanel", "audio_file_dialog")
		and RequiredDependency.validate(audio_preview_player, "AssetGalleryPanel", "audio_preview_player")
	)


func cleanup() -> void:
	stop_audio_preview()
	_clear_items()
	if is_instance_valid(filter_all_button) and filter_all_button.pressed.is_connected(_on_filter_all_pressed):
		filter_all_button.pressed.disconnect(_on_filter_all_pressed)
	if is_instance_valid(filter_images_button) and filter_images_button.pressed.is_connected(_on_filter_images_pressed):
		filter_images_button.pressed.disconnect(_on_filter_images_pressed)
	if is_instance_valid(filter_audio_button) and filter_audio_button.pressed.is_connected(_on_filter_audio_pressed):
		filter_audio_button.pressed.disconnect(_on_filter_audio_pressed)
	if is_instance_valid(import_image_button) and import_image_button.pressed.is_connected(_on_import_image_pressed):
		import_image_button.pressed.disconnect(_on_import_image_pressed)
	if is_instance_valid(import_audio_button) and import_audio_button.pressed.is_connected(_on_import_audio_pressed):
		import_audio_button.pressed.disconnect(_on_import_audio_pressed)
	if is_instance_valid(refresh_button) and refresh_button.pressed.is_connected(_on_refresh_pressed):
		refresh_button.pressed.disconnect(_on_refresh_pressed)
	if is_instance_valid(image_file_dialog) and image_file_dialog.file_selected.is_connected(_on_image_file_selected):
		image_file_dialog.file_selected.disconnect(_on_image_file_selected)
	if is_instance_valid(audio_file_dialog) and audio_file_dialog.file_selected.is_connected(_on_audio_file_selected):
		audio_file_dialog.file_selected.disconnect(_on_audio_file_selected)
	if is_instance_valid(audio_preview_player) and audio_preview_player.finished.is_connected(_on_audio_finished):
		audio_preview_player.finished.disconnect(_on_audio_finished)
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region Mode & Refresh
func set_picker_mode(enabled: bool, forced_kind: int = FILTER_ALL) -> void:
	_picker_mode = enabled
	_filter_kind = forced_kind
	if is_instance_valid(filter_all_button):
		filter_all_button.visible = forced_kind == FILTER_ALL
	if is_instance_valid(filter_images_button):
		filter_images_button.visible = forced_kind == FILTER_ALL or forced_kind == UserAssetRecord.AssetKind.IMAGE
	if is_instance_valid(filter_audio_button):
		filter_audio_button.visible = forced_kind == FILTER_ALL or forced_kind == UserAssetRecord.AssetKind.AUDIO
	if is_instance_valid(import_audio_button):
		import_audio_button.visible = forced_kind != UserAssetRecord.AssetKind.IMAGE
	if is_instance_valid(import_image_button):
		import_image_button.visible = forced_kind != UserAssetRecord.AssetKind.AUDIO
	_sync_filter_buttons()
	if _initialized:
		refresh_gallery()


func get_repository() -> UserAssetRepository:
	return _repository


func refresh_gallery() -> void:
	if not _initialized or _repository == null:
		return
	stop_audio_preview()
	_clear_items()

	var records: Array[UserAssetRecord] = _repository.list_assets(_filter_kind)
	if _repository.is_manifest_corrupt():
		_set_status("Manifest error: %s" % _repository.get_last_error(), true)
	else:
		var count: int = records.size()
		_set_status("%d asset%s" % [count, "" if count == 1 else "s"], false)

	empty_label.visible = records.is_empty()
	asset_grid.visible = not records.is_empty()

	for record: UserAssetRecord in records:
		var item := _item_scene.instantiate() as AssetGalleryItem
		if item == null:
			continue
		var missing: bool = not _repository.asset_file_exists(record.asset_id)
		var thumb: Texture2D = null
		if not missing and record.kind == UserAssetRecord.AssetKind.IMAGE:
			thumb = _repository.load_texture(record.asset_id)
			if thumb == null:
				missing = true
		asset_grid.add_child(item)
		var show_select: bool = _picker_mode and record.kind == UserAssetRecord.AssetKind.IMAGE
		item.bind_record(record, thumb, show_select, missing)
		item.select_requested.connect(_on_item_select_requested)
		item.play_requested.connect(_on_item_play_requested)
		item.delete_requested.connect(_on_item_delete_requested)


func stop_audio_preview() -> void:
	if is_instance_valid(audio_preview_player):
		if audio_preview_player.playing:
			audio_preview_player.stop()
		audio_preview_player.stream = null
	_playing_asset_id = ""
	_sync_playing_badges()


func _clear_items() -> void:
	if not is_instance_valid(asset_grid):
		return
	for child: Node in asset_grid.get_children():
		if child is AssetGalleryItem:
			var item: AssetGalleryItem = child as AssetGalleryItem
			if item.select_requested.is_connected(_on_item_select_requested):
				item.select_requested.disconnect(_on_item_select_requested)
			if item.play_requested.is_connected(_on_item_play_requested):
				item.play_requested.disconnect(_on_item_play_requested)
			if item.delete_requested.is_connected(_on_item_delete_requested):
				item.delete_requested.disconnect(_on_item_delete_requested)
			item.cleanup()
		asset_grid.remove_child(child)
		child.queue_free()
#endregion

#region Filters & Import
func _sync_filter_buttons() -> void:
	if is_instance_valid(filter_all_button):
		filter_all_button.button_pressed = _filter_kind == FILTER_ALL
	if is_instance_valid(filter_images_button):
		filter_images_button.button_pressed = _filter_kind == UserAssetRecord.AssetKind.IMAGE
	if is_instance_valid(filter_audio_button):
		filter_audio_button.button_pressed = _filter_kind == UserAssetRecord.AssetKind.AUDIO


func _on_filter_all_pressed() -> void:
	_filter_kind = FILTER_ALL
	_sync_filter_buttons()
	refresh_gallery()


func _on_filter_images_pressed() -> void:
	_filter_kind = UserAssetRecord.AssetKind.IMAGE
	_sync_filter_buttons()
	refresh_gallery()


func _on_filter_audio_pressed() -> void:
	_filter_kind = UserAssetRecord.AssetKind.AUDIO
	_sync_filter_buttons()
	refresh_gallery()


func _on_import_image_pressed() -> void:
	image_file_dialog.popup_centered_ratio(0.65)


func _on_import_audio_pressed() -> void:
	audio_file_dialog.popup_centered_ratio(0.65)


func _on_refresh_pressed() -> void:
	if _repository != null:
		_repository.reload()
	refresh_gallery()


func _on_image_file_selected(file_path: String) -> void:
	_import_file(file_path, UserAssetRecord.AssetKind.IMAGE)


func _on_audio_file_selected(file_path: String) -> void:
	_import_file(file_path, UserAssetRecord.AssetKind.AUDIO)


func _import_file(file_path: String, kind: UserAssetRecord.AssetKind) -> void:
	if _repository == null:
		return
	var res: UserAssetRepository.ImportResult = _repository.import_asset(file_path, kind)
	if not res.ok:
		_set_status("Import failed: %s" % res.error, true)
		return
	refresh_gallery()
	_set_status("Imported '%s'" % res.record.display_name, false)
	assets_changed.emit()
#endregion

#region Item Callbacks
func _on_item_select_requested(record: UserAssetRecord) -> void:
	asset_selected.emit(record)


func _on_item_play_requested(record: UserAssetRecord) -> void:
	if _repository == null or record == null:
		return
	if _playing_asset_id == record.asset_id and audio_preview_player.playing:
		stop_audio_preview()
		return
	var stream: AudioStream = _repository.load_audio_stream(record.asset_id)
	if stream == null:
		_set_status("Could not play '%s'" % record.display_name, true)
		return
	stop_audio_preview()
	audio_preview_player.stream = stream
	audio_preview_player.play()
	_playing_asset_id = record.asset_id
	_sync_playing_badges()
	_set_status("Playing '%s'" % record.display_name, false)


func _on_item_delete_requested(record: UserAssetRecord) -> void:
	if _repository == null or record == null:
		return
	if _playing_asset_id == record.asset_id:
		stop_audio_preview()
	if not _repository.delete_asset(record.asset_id):
		_set_status("Failed to delete '%s'" % record.display_name, true)
		return
	refresh_gallery()
	_set_status("Deleted '%s'" % record.display_name, false)
	assets_changed.emit()


func _on_audio_finished() -> void:
	_playing_asset_id = ""
	_sync_playing_badges()


func _sync_playing_badges() -> void:
	if not is_instance_valid(asset_grid):
		return
	for child: Node in asset_grid.get_children():
		if child is AssetGalleryItem:
			var item: AssetGalleryItem = child as AssetGalleryItem
			item.set_playing(not _playing_asset_id.is_empty() and item.get_asset_id() == _playing_asset_id)


func _set_status(text: String, is_error: bool) -> void:
	if not is_instance_valid(status_label):
		return
	status_label.text = text
	status_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.62, 0.56, 1.0) if is_error else Color(0.557, 0.596, 0.678, 1.0)
	)
#endregion
