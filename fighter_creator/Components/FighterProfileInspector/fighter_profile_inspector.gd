class_name FighterProfileInspector
extends PanelContainer
## Edits every non-ECA property of a FighterProfile (identity, stats, colors and textures).
## Emits profile_changed whenever the player modifies any field without touching saved files.

#region Signals
signal profile_changed()
signal assets_imported()
#endregion

#region Properties
@export_group("Scene References")
@export var profile_id_edit: LineEdit
@export var display_name_edit: LineEdit
@export var max_health_spin: SpinBox
@export var mass_spin: SpinBox
@export var contact_damage_spin: SpinBox
@export var damage_variance_spin: SpinBox
@export var contact_knockback_spin: SpinBox
@export var contact_cooldown_spin: SpinBox
@export var accent_color_picker: ColorPickerButton
@export var fighter_color_picker: ColorPickerButton
@export var idle_texture_option: OptionButton
@export var idle_browse_button: Button
@export var idle_preview: TextureRect
@export var inactive_texture_option: OptionButton
@export var inactive_browse_button: Button
@export var inactive_preview: TextureRect
@export var file_dialog: FileDialog

class _TextureChoice extends RefCounted:
	var label: String = ""
	var is_user_asset: bool = false
	var key: String = ""

var _profile: FighterProfile
var _asset_repository: UserAssetRepository
var _texture_choices: Array[_TextureChoice] = []
var _picking_inactive: bool = false
var _loading: bool = false
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	initialize()


func initialize(asset_repository: UserAssetRepository = null) -> bool:
	if _initialized:
		if asset_repository != null:
			_asset_repository = asset_repository
		return true
	if not _validate_dependencies():
		return false

	_asset_repository = asset_repository if asset_repository != null else UserAssetRepository.new()
	_populate_texture_options()
	profile_id_edit.text_changed.connect(_on_profile_id_changed)
	display_name_edit.text_changed.connect(_on_display_name_changed)
	max_health_spin.value_changed.connect(_on_max_health_changed)
	mass_spin.value_changed.connect(_on_mass_changed)
	contact_damage_spin.value_changed.connect(_on_contact_damage_changed)
	if is_instance_valid(damage_variance_spin):
		damage_variance_spin.value_changed.connect(_on_damage_variance_changed)
	contact_knockback_spin.value_changed.connect(_on_contact_knockback_changed)
	contact_cooldown_spin.value_changed.connect(_on_contact_cooldown_changed)
	accent_color_picker.color_changed.connect(_on_accent_color_changed)
	fighter_color_picker.color_changed.connect(_on_fighter_color_changed)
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
		and RequiredDependency.validate(fighter_color_picker, "FighterProfileInspector", "fighter_color_picker")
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
	if is_instance_valid(damage_variance_spin) and damage_variance_spin.value_changed.is_connected(_on_damage_variance_changed):
		damage_variance_spin.value_changed.disconnect(_on_damage_variance_changed)
	if is_instance_valid(contact_knockback_spin) and contact_knockback_spin.value_changed.is_connected(_on_contact_knockback_changed):
		contact_knockback_spin.value_changed.disconnect(_on_contact_knockback_changed)
	if is_instance_valid(contact_cooldown_spin) and contact_cooldown_spin.value_changed.is_connected(_on_contact_cooldown_changed):
		contact_cooldown_spin.value_changed.disconnect(_on_contact_cooldown_changed)
	if is_instance_valid(accent_color_picker) and accent_color_picker.color_changed.is_connected(_on_accent_color_changed):
		accent_color_picker.color_changed.disconnect(_on_accent_color_changed)
	if is_instance_valid(fighter_color_picker) and fighter_color_picker.color_changed.is_connected(_on_fighter_color_changed):
		fighter_color_picker.color_changed.disconnect(_on_fighter_color_changed)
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
func refresh_asset_options() -> void:
	if _asset_repository != null:
		_asset_repository.reload()
	_loading = true
	_populate_texture_options()
	if _profile != null:
		_sync_texture_selection(idle_texture_option, _profile.appearance_texture, _profile.appearance_asset_id, false)
		_sync_texture_selection(inactive_texture_option, _profile.inactive_texture, _profile.inactive_asset_id, true)
	_loading = false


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
		if is_instance_valid(damage_variance_spin):
			damage_variance_spin.value = _profile.damage_variance * 100.0
		contact_knockback_spin.value = _profile.contact_knockback
		contact_cooldown_spin.value = _profile.contact_cooldown
		accent_color_picker.color = _profile.accent_color
		fighter_color_picker.color = _profile.fighter_color
		_sync_texture_selection(idle_texture_option, _profile.appearance_texture, _profile.appearance_asset_id, false)
		_sync_texture_selection(inactive_texture_option, _profile.inactive_texture, _profile.inactive_asset_id, true)
		idle_preview.texture = _profile.appearance_texture
		inactive_preview.texture = _profile.inactive_texture if _profile.inactive_texture != null else _profile.appearance_texture
	_loading = false


func _populate_texture_options() -> void:
	_texture_choices.clear()
	idle_texture_option.clear()
	inactive_texture_option.clear()
	inactive_texture_option.add_item("None (reuse idle)", 0)

	var built_ins: Array[Dictionary] = FighterProfileStore.list_built_in_textures()
	for entry: Dictionary in built_ins:
		var choice := _TextureChoice.new()
		choice.label = str(entry["label"])
		choice.is_user_asset = false
		choice.key = str(entry["path"])
		_texture_choices.append(choice)

	if _asset_repository != null:
		var user_images: Array[UserAssetRecord] = _asset_repository.list_assets(UserAssetRecord.AssetKind.IMAGE)
		for record: UserAssetRecord in user_images:
			var choice := _TextureChoice.new()
			choice.label = "%s [User]" % record.display_name
			choice.is_user_asset = true
			choice.key = record.asset_id
			_texture_choices.append(choice)

	for i: int in range(_texture_choices.size()):
		var c: _TextureChoice = _texture_choices[i]
		idle_texture_option.add_item(c.label, i)
		inactive_texture_option.add_item(c.label, i + 1)


func _sync_texture_selection(
	option: OptionButton,
	texture: Texture2D,
	asset_id: String,
	has_none_option: bool
) -> void:
	if not asset_id.strip_edges().is_empty():
		for i: int in range(_texture_choices.size()):
			var c: _TextureChoice = _texture_choices[i]
			if c.is_user_asset and c.key == asset_id:
				option.selected = i + (1 if has_none_option else 0)
				return
		option.selected = -1
		return
	if texture == null:
		option.selected = 0 if has_none_option else -1
		return
	var tex_path: String = texture.resource_path
	for i: int in range(_texture_choices.size()):
		var c: _TextureChoice = _texture_choices[i]
		if not c.is_user_asset and c.key == tex_path:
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


func _on_damage_variance_changed(value: float) -> void:
	if _loading or _profile == null:
		return
	_profile.damage_variance = clampf(value / 100.0, 0.0, 0.9)
	profile_changed.emit()


func _on_fighter_color_changed(color: Color) -> void:
	if _loading or _profile == null:
		return
	_profile.fighter_color = color
	profile_changed.emit()


func _on_idle_texture_selected(index: int) -> void:
	if _loading or _profile == null:
		return
	if index >= 0 and index < _texture_choices.size():
		var choice: _TextureChoice = _texture_choices[index]
		var tex: Texture2D = _load_choice_texture(choice)
		if tex == null:
			return
		_profile.appearance_texture = tex
		_profile.appearance_asset_id = choice.key if choice.is_user_asset else ""
		idle_preview.texture = tex
		if _profile.inactive_texture == null:
			inactive_preview.texture = tex
		profile_changed.emit()


func _on_inactive_texture_selected(index: int) -> void:
	if _loading or _profile == null:
		return
	if index == 0:
		_profile.inactive_texture = null
		_profile.inactive_asset_id = ""
		inactive_preview.texture = _profile.appearance_texture
		profile_changed.emit()
		return
	var tex_idx: int = index - 1
	if tex_idx >= 0 and tex_idx < _texture_choices.size():
		var choice: _TextureChoice = _texture_choices[tex_idx]
		var tex: Texture2D = _load_choice_texture(choice)
		if tex == null:
			return
		_profile.inactive_texture = tex
		_profile.inactive_asset_id = choice.key if choice.is_user_asset else ""
		inactive_preview.texture = tex
		profile_changed.emit()


func _load_choice_texture(choice: _TextureChoice) -> Texture2D:
	if choice.is_user_asset:
		return _asset_repository.load_texture(choice.key) if _asset_repository != null else null
	return ResourceLoader.load(choice.key) as Texture2D


func _on_browse_idle_pressed() -> void:
	_picking_inactive = false
	file_dialog.popup_centered_ratio(0.65)


func _on_browse_inactive_pressed() -> void:
	_picking_inactive = true
	file_dialog.popup_centered_ratio(0.65)


func _on_image_file_selected(file_path: String) -> void:
	if _profile == null or _asset_repository == null:
		return
	var import_res: UserAssetRepository.ImportResult = _asset_repository.import_asset(
		file_path,
		UserAssetRecord.AssetKind.IMAGE
	)
	if not import_res.ok or import_res.record == null:
		ProjectLog.error("FighterProfileInspector", "Image import failed: %s" % import_res.error)
		return
	var tex: Texture2D = _asset_repository.load_texture(import_res.record.asset_id)
	if tex == null:
		return
	if _picking_inactive:
		_profile.inactive_texture = tex
		_profile.inactive_asset_id = import_res.record.asset_id
		inactive_preview.texture = tex
	else:
		_profile.appearance_texture = tex
		_profile.appearance_asset_id = import_res.record.asset_id
		idle_preview.texture = tex
		if _profile.inactive_texture == null:
			inactive_preview.texture = tex
	refresh_asset_options()
	assets_imported.emit()
	profile_changed.emit()
#endregion
