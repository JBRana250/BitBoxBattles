class_name FighterProfileInspector
extends PanelContainer
## Edits every non-ECA property of a FighterProfile (identity, stats, colors and textures).
## Emits profile_changed whenever the player modifies any field without touching saved files.

#region Signals
signal profile_changed()
#endregion

#region Properties
@export_group("Scene References")
@export var profile_id_edit: LineEdit
@export var display_name_edit: LineEdit
@export var max_health_spin: SpinBox
@export var mass_spin: SpinBox
@export var contact_damage_spin: SpinBox
@export var contact_knockback_spin: SpinBox
@export var contact_cooldown_spin: SpinBox
@export var accent_color_picker: ColorPickerButton
@export var health_bar_color_picker: ColorPickerButton
@export var idle_texture_option: OptionButton
@export var idle_browse_button: Button
@export var idle_preview: TextureRect
@export var inactive_texture_option: OptionButton
@export var inactive_browse_button: Button
@export var inactive_preview: TextureRect
@export var file_dialog: FileDialog

var _profile: FighterProfile
var _texture_paths: Array[String] = []
var _picking_inactive: bool = false
var _loading: bool = false
var _initialized: bool = false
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

	_populate_texture_options()
	profile_id_edit.text_changed.connect(_on_profile_id_changed)
	display_name_edit.text_changed.connect(_on_display_name_changed)
	max_health_spin.value_changed.connect(_on_max_health_changed)
	mass_spin.value_changed.connect(_on_mass_changed)
	contact_damage_spin.value_changed.connect(_on_contact_damage_changed)
	contact_knockback_spin.value_changed.connect(_on_contact_knockback_changed)
	contact_cooldown_spin.value_changed.connect(_on_contact_cooldown_changed)
	accent_color_picker.color_changed.connect(_on_accent_color_changed)
	health_bar_color_picker.color_changed.connect(_on_health_bar_color_changed)
	idle_texture_option.item_selected.connect(_on_idle_texture_selected)
	inactive_texture_option.item_selected.connect(_on_inactive_texture_selected)
	idle_browse_button.pressed.connect(_on_browse_idle_pressed)
	inactive_browse_button.pressed.connect(_on_browse_inactive_pressed)
	file_dialog.file_selected.connect(_on_image_file_selected)

	_initialized = true
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(profile_id_edit, "FighterProfileInspector", "profile_id_edit")
		and RequiredDependency.validate(display_name_edit, "FighterProfileInspector", "display_name_edit")
		and RequiredDependency.validate(max_health_spin, "FighterProfileInspector", "max_health_spin")
		and RequiredDependency.validate(mass_spin, "FighterProfileInspector", "mass_spin")
		and RequiredDependency.validate(contact_damage_spin, "FighterProfileInspector", "contact_damage_spin")
		and RequiredDependency.validate(contact_knockback_spin, "FighterProfileInspector", "contact_knockback_spin")
		and RequiredDependency.validate(contact_cooldown_spin, "FighterProfileInspector", "contact_cooldown_spin")
		and RequiredDependency.validate(accent_color_picker, "FighterProfileInspector", "accent_color_picker")
		and RequiredDependency.validate(health_bar_color_picker, "FighterProfileInspector", "health_bar_color_picker")
		and RequiredDependency.validate(idle_texture_option, "FighterProfileInspector", "idle_texture_option")
		and RequiredDependency.validate(idle_browse_button, "FighterProfileInspector", "idle_browse_button")
		and RequiredDependency.validate(idle_preview, "FighterProfileInspector", "idle_preview")
		and RequiredDependency.validate(inactive_texture_option, "FighterProfileInspector", "inactive_texture_option")
		and RequiredDependency.validate(inactive_browse_button, "FighterProfileInspector", "inactive_browse_button")
		and RequiredDependency.validate(inactive_preview, "FighterProfileInspector", "inactive_preview")
		and RequiredDependency.validate(file_dialog, "FighterProfileInspector", "file_dialog")
	)


func _exit_tree() -> void:
	if is_instance_valid(profile_id_edit) and profile_id_edit.text_changed.is_connected(_on_profile_id_changed):
		profile_id_edit.text_changed.disconnect(_on_profile_id_changed)
	if is_instance_valid(display_name_edit) and display_name_edit.text_changed.is_connected(_on_display_name_changed):
		display_name_edit.text_changed.disconnect(_on_display_name_changed)
	if is_instance_valid(max_health_spin) and max_health_spin.value_changed.is_connected(_on_max_health_changed):
		max_health_spin.value_changed.disconnect(_on_max_health_changed)
	if is_instance_valid(mass_spin) and mass_spin.value_changed.is_connected(_on_mass_changed):
		mass_spin.value_changed.disconnect(_on_mass_changed)
	if is_instance_valid(contact_damage_spin) and contact_damage_spin.value_changed.is_connected(_on_contact_damage_changed):
		contact_damage_spin.value_changed.disconnect(_on_contact_damage_changed)
	if is_instance_valid(contact_knockback_spin) and contact_knockback_spin.value_changed.is_connected(_on_contact_knockback_changed):
		contact_knockback_spin.value_changed.disconnect(_on_contact_knockback_changed)
	if is_instance_valid(contact_cooldown_spin) and contact_cooldown_spin.value_changed.is_connected(_on_contact_cooldown_changed):
		contact_cooldown_spin.value_changed.disconnect(_on_contact_cooldown_changed)
	if is_instance_valid(accent_color_picker) and accent_color_picker.color_changed.is_connected(_on_accent_color_changed):
		accent_color_picker.color_changed.disconnect(_on_accent_color_changed)
	if is_instance_valid(health_bar_color_picker) and health_bar_color_picker.color_changed.is_connected(_on_health_bar_color_changed):
		health_bar_color_picker.color_changed.disconnect(_on_health_bar_color_changed)
	if is_instance_valid(idle_texture_option) and idle_texture_option.item_selected.is_connected(_on_idle_texture_selected):
		idle_texture_option.item_selected.disconnect(_on_idle_texture_selected)
	if is_instance_valid(inactive_texture_option) and inactive_texture_option.item_selected.is_connected(_on_inactive_texture_selected):
		inactive_texture_option.item_selected.disconnect(_on_inactive_texture_selected)
	if is_instance_valid(idle_browse_button) and idle_browse_button.pressed.is_connected(_on_browse_idle_pressed):
		idle_browse_button.pressed.disconnect(_on_browse_idle_pressed)
	if is_instance_valid(inactive_browse_button) and inactive_browse_button.pressed.is_connected(_on_browse_inactive_pressed):
		inactive_browse_button.pressed.disconnect(_on_browse_inactive_pressed)
	if is_instance_valid(file_dialog) and file_dialog.file_selected.is_connected(_on_image_file_selected):
		file_dialog.file_selected.disconnect(_on_image_file_selected)
	_initialized = false
#endregion

#region Profile Binding
func bind_profile(profile: FighterProfile) -> void:
	if not _initialized and not initialize():
		return
	_loading = true
	_profile = profile
	if _profile != null:
		profile_id_edit.text = _profile.profile_id
		display_name_edit.text = _profile.display_name
		max_health_spin.value = float(_profile.max_health)
		mass_spin.value = _profile.mass
		contact_damage_spin.value = float(_profile.contact_damage)
		contact_knockback_spin.value = _profile.contact_knockback
		contact_cooldown_spin.value = _profile.contact_cooldown
		accent_color_picker.color = _profile.accent_color
		health_bar_color_picker.color = _profile.health_bar_color
		_sync_texture_selection(idle_texture_option, _profile.appearance_texture, false)
		_sync_texture_selection(inactive_texture_option, _profile.inactive_texture, true)
		idle_preview.texture = _profile.appearance_texture
		inactive_preview.texture = _profile.inactive_texture if _profile.inactive_texture != null else _profile.appearance_texture
	_loading = false


func _populate_texture_options() -> void:
	_texture_paths.clear()
	idle_texture_option.clear()
	inactive_texture_option.clear()
	inactive_texture_option.add_item("None (reuse idle)", 0)

	var entries: Array[Dictionary] = FighterProfileStore.list_built_in_textures()
	for i: int in range(entries.size()):
		var entry: Dictionary = entries[i]
		var label: String = str(entry["label"])
		var path: String = str(entry["path"])
		_texture_paths.append(path)
		idle_texture_option.add_item(label, i)
		inactive_texture_option.add_item(label, i + 1)


func _sync_texture_selection(option: OptionButton, texture: Texture2D, has_none_option: bool) -> void:
	if texture == null:
		option.selected = 0 if has_none_option else -1
		return
	var tex_path: String = texture.resource_path
	for i: int in range(_texture_paths.size()):
		if _texture_paths[i] == tex_path:
			option.selected = i + (1 if has_none_option else 0)
			return
	option.selected = -1
#endregion

#region Field Callbacks
func _on_profile_id_changed(text: String) -> void:
	if _loading or _profile == null:
		return
	_profile.profile_id = text
	profile_changed.emit()


func _on_display_name_changed(text: String) -> void:
	if _loading or _profile == null:
		return
	_profile.display_name = text
	profile_changed.emit()


func _on_max_health_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.max_health = int(round(value))
	profile_changed.emit()


func _on_mass_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.mass = value
	profile_changed.emit()


func _on_contact_damage_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.contact_damage = int(round(value))
	profile_changed.emit()


func _on_contact_knockback_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.contact_knockback = value
	profile_changed.emit()


func _on_contact_cooldown_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.contact_cooldown = value
	profile_changed.emit()


func _on_accent_color_changed(color: Color) -> void:
	if _loading or _profile == null:
		return
	_profile.accent_color = color
	profile_changed.emit()


func _on_health_bar_color_changed(color: Color) -> void:
	if _loading or _profile == null:
		return
	_profile.health_bar_color = color
	profile_changed.emit()


func _on_idle_texture_selected(index: int) -> void:
	if _loading or _profile == null:
		return
	if index >= 0 and index < _texture_paths.size():
		var tex: Texture2D = ResourceLoader.load(_texture_paths[index]) as Texture2D
		_profile.appearance_texture = tex
		idle_preview.texture = tex
		if _profile.inactive_texture == null:
			inactive_preview.texture = tex
		profile_changed.emit()


func _on_inactive_texture_selected(index: int) -> void:
	if _loading or _profile == null:
		return
	if index == 0:
		_profile.inactive_texture = null
		inactive_preview.texture = _profile.appearance_texture
		profile_changed.emit()
		return
	var tex_idx: int = index - 1
	if tex_idx >= 0 and tex_idx < _texture_paths.size():
		var tex: Texture2D = ResourceLoader.load(_texture_paths[tex_idx]) as Texture2D
		_profile.inactive_texture = tex
		inactive_preview.texture = tex
		profile_changed.emit()


func _on_browse_idle_pressed() -> void:
	_picking_inactive = false
	file_dialog.popup_centered_ratio(0.65)


func _on_browse_inactive_pressed() -> void:
	_picking_inactive = true
	file_dialog.popup_centered_ratio(0.65)


func _on_image_file_selected(file_path: String) -> void:
	if _profile == null:
		return
	var tex: Texture2D = FighterProfileStore.load_external_texture(file_path)
	if tex == null:
		return
	if _picking_inactive:
		_profile.inactive_texture = tex
		inactive_preview.texture = tex
		inactive_texture_option.selected = -1
	else:
		_profile.appearance_texture = tex
		idle_preview.texture = tex
		idle_texture_option.selected = -1
		if _profile.inactive_texture == null:
			inactive_preview.texture = tex
	profile_changed.emit()
#endregion
