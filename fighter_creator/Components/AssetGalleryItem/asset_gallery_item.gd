class_name AssetGalleryItem
extends PanelContainer
## Displays one UserAssetRecord card with either an image thumbnail or audio preview controls.
## Emits user intent signals for selection, audio playback toggle and deletion.

#region Signals
signal select_requested(record: UserAssetRecord)
signal play_requested(record: UserAssetRecord)
signal delete_requested(record: UserAssetRecord)
#endregion

#region Properties
@export_group("Scene References")
@export var thumbnail_rect: TextureRect
@export var audio_badge_label: Label
@export var name_label: Label
@export var meta_label: Label
@export var select_button: Button
@export var play_button: Button
@export var delete_button: Button

var _record: UserAssetRecord
var _connected: bool = false
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_connect_signals()


func _connect_signals() -> void:
	if _connected:
		return
	if not _validate_dependencies():
		return
	select_button.pressed.connect(_on_select_pressed)
	play_button.pressed.connect(_on_play_pressed)
	delete_button.pressed.connect(_on_delete_pressed)
	_connected = true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(thumbnail_rect, "AssetGalleryItem", "thumbnail_rect")
		and RequiredDependency.validate(audio_badge_label, "AssetGalleryItem", "audio_badge_label")
		and RequiredDependency.validate(name_label, "AssetGalleryItem", "name_label")
		and RequiredDependency.validate(meta_label, "AssetGalleryItem", "meta_label")
		and RequiredDependency.validate(select_button, "AssetGalleryItem", "select_button")
		and RequiredDependency.validate(play_button, "AssetGalleryItem", "play_button")
		and RequiredDependency.validate(delete_button, "AssetGalleryItem", "delete_button")
	)


func cleanup() -> void:
	if is_instance_valid(select_button) and select_button.pressed.is_connected(_on_select_pressed):
		select_button.pressed.disconnect(_on_select_pressed)
	if is_instance_valid(play_button) and play_button.pressed.is_connected(_on_play_pressed):
		play_button.pressed.disconnect(_on_play_pressed)
	if is_instance_valid(delete_button) and delete_button.pressed.is_connected(_on_delete_pressed):
		delete_button.pressed.disconnect(_on_delete_pressed)
	_record = null
	_connected = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region Binding & Display
func bind_record(
	record: UserAssetRecord,
	thumbnail: Texture2D,
	show_select_button: bool,
	is_missing_file: bool
) -> void:
	_connect_signals()
	_record = record.duplicate_copy() if record != null else null
	if _record == null:
		return

	name_label.text = _record.display_name
	name_label.tooltip_text = "%s (%s)" % [_record.display_name, _record.asset_id]

	var ext_label: String = _record.extension.to_upper()
	var size_label: String = _format_byte_size(_record.byte_size)
	if is_missing_file:
		meta_label.text = "%s · MISSING" % ext_label
		meta_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.50, 1.0))
	else:
		meta_label.text = "%s · %s" % [ext_label, size_label]
		meta_label.add_theme_color_override("font_color", Color(0.557, 0.596, 0.678, 1.0))

	var is_image: bool = _record.kind == UserAssetRecord.AssetKind.IMAGE
	thumbnail_rect.visible = is_image and thumbnail != null
	thumbnail_rect.texture = thumbnail if is_image else null
	audio_badge_label.visible = not thumbnail_rect.visible
	if is_image:
		audio_badge_label.text = "MISSING" if is_missing_file else ext_label
	else:
		audio_badge_label.text = "AUDIO\n%s" % ext_label

	select_button.visible = show_select_button
	select_button.disabled = is_missing_file
	play_button.visible = not is_image
	play_button.disabled = is_missing_file
	set_playing(false)


func get_asset_id() -> String:
	return _record.asset_id if _record != null else ""


func set_playing(is_playing: bool) -> void:
	if is_instance_valid(play_button):
		play_button.text = "Stop" if is_playing else "Play"


static func _format_byte_size(byte_count: int) -> String:
	if byte_count < 1024:
		return "%d B" % byte_count
	if byte_count < 1024 * 1024:
		return "%.1f KB" % (float(byte_count) / 1024.0)
	return "%.1f MB" % (float(byte_count) / (1024.0 * 1024.0))
#endregion

#region Signal Handlers
func _on_select_pressed() -> void:
	if _record != null:
		select_requested.emit(_record.duplicate_copy())


func _on_play_pressed() -> void:
	if _record != null:
		play_requested.emit(_record.duplicate_copy())


func _on_delete_pressed() -> void:
	if _record != null:
		delete_requested.emit(_record.duplicate_copy())
#endregion
