@tool
class_name FighterSideHud
extends Node2D
## Displays one fighter's profile stats and live HP beside the battle arena inside the SubViewport.
## Manages explicit BattleEventBus subscriptions for its assigned fighter slot with clean teardown.

#region Properties
@export var profile: FighterProfile:
	set(value):
		profile = value
		_apply_profile_preview()

@export_group("Scene References")
@export var card_panel: PanelContainer
@export var sprite_rect: TextureRect
@export var name_label: Label
@export var health_bar: ProgressBar
@export var health_label: Label
@export var max_hp_value_label: Label
@export var mass_value_label: Label
@export var damage_value_label: Label
@export var knockback_value_label: Label
@export var cooldown_value_label: Label

var _event_bus: BattleEventBus
var _bound_fighter_id: String = ""
var _current_max_health: int = 0
var _is_ko: bool = false
#endregion

#region Lifecycle & Cleanup
func _ready() -> void:
	if Engine.is_editor_hint():
		_apply_profile_preview()
		return
	if _validate_dependencies():
		_apply_profile_preview()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(card_panel, "FighterSideHud", "card_panel")
		and RequiredDependency.validate(sprite_rect, "FighterSideHud", "sprite_rect")
		and RequiredDependency.validate(health_bar, "FighterSideHud", "health_bar")
	)


func bind_to_battle(event_bus: BattleEventBus, fighter_id: String, fighter_profile: FighterProfile) -> bool:
	clear_binding()
	if not _validate_dependencies():
		return false
	if not RequiredDependency.validate(event_bus, "FighterSideHud", "event_bus"):
		return false
	if not RequiredDependency.validate(fighter_profile, "FighterSideHud", "fighter_profile"):
		return false
	if fighter_id.strip_edges().is_empty():
		ProjectLog.error("FighterSideHud", "fighter_id must not be empty")
		return false

	_event_bus = event_bus
	_bound_fighter_id = fighter_id
	profile = fighter_profile
	_is_ko = false
	_apply_profile_display(fighter_profile)

	_event_bus.fighter_health_changed.connect(_on_fighter_health_changed)
	_event_bus.fighter_state_changed.connect(_on_fighter_state_changed)
	_event_bus.fighter_died.connect(_on_fighter_died)
	return true


func display_profile(fighter_profile: FighterProfile, current_health: int = -1) -> void:
	clear_binding()
	profile = fighter_profile
	_apply_profile_display(fighter_profile, current_health)


func set_icon_on_right(on_right: bool) -> void:
	if sprite_rect == null or health_bar == null:
		return
	var parent: Node = sprite_rect.get_parent()
	if parent == null or parent != health_bar.get_parent():
		return
	var icon_idx: int = sprite_rect.get_index()
	var bar_idx: int = health_bar.get_index()
	if on_right and icon_idx < bar_idx:
		parent.move_child(sprite_rect, bar_idx)
	elif not on_right and icon_idx > bar_idx:
		parent.move_child(sprite_rect, bar_idx)


func clear_binding() -> void:
	if _event_bus != null:
		if _event_bus.fighter_health_changed.is_connected(_on_fighter_health_changed):
			_event_bus.fighter_health_changed.disconnect(_on_fighter_health_changed)
		if _event_bus.fighter_state_changed.is_connected(_on_fighter_state_changed):
			_event_bus.fighter_state_changed.disconnect(_on_fighter_state_changed)
		if _event_bus.fighter_died.is_connected(_on_fighter_died):
			_event_bus.fighter_died.disconnect(_on_fighter_died)
	_event_bus = null
	_bound_fighter_id = ""
	_is_ko = false
	_apply_ko_visual(false)


func _exit_tree() -> void:
	clear_binding()
#endregion

#region Signal Handlers
func _on_fighter_health_changed(fighter_id: String, current_health: int, max_health: int) -> void:
	if fighter_id != _bound_fighter_id:
		return
	_update_health_display(current_health, max_health, current_health <= 0)


func _on_fighter_state_changed(fighter_id: String, state_label: String) -> void:
	if fighter_id != _bound_fighter_id or sprite_rect == null or profile == null:
		return
	if state_label == "INACTIVE" and profile.inactive_texture != null:
		sprite_rect.texture = profile.inactive_texture
	else:
		sprite_rect.texture = profile.appearance_texture


func _on_fighter_died(snapshot: FighterDeathSnapshot) -> void:
	if snapshot == null or snapshot.fighter_id != _bound_fighter_id:
		return
	_is_ko = true
	_update_health_display(0, _current_max_health, true)
#endregion

#region Display
func _apply_profile_preview() -> void:
	if profile != null:
		_apply_profile_display(profile)


func _apply_profile_display(fighter_profile: FighterProfile, current_health: int = -1) -> void:
	if fighter_profile == null:
		return
	_current_max_health = fighter_profile.max_health
	_is_ko = false

	if sprite_rect != null:
		sprite_rect.texture = fighter_profile.appearance_texture
	if name_label != null:
		name_label.text = fighter_profile.display_name
		name_label.add_theme_color_override("font_color", fighter_profile.accent_color)
	if max_hp_value_label != null:
		max_hp_value_label.text = "%d" % fighter_profile.max_health
	if mass_value_label != null:
		mass_value_label.text = "%.1f" % fighter_profile.mass
	if damage_value_label != null:
		damage_value_label.text = "%d" % fighter_profile.contact_damage
	if knockback_value_label != null:
		knockback_value_label.text = "%.0f" % fighter_profile.contact_knockback
	if cooldown_value_label != null:
		cooldown_value_label.text = "%.2fs" % fighter_profile.contact_cooldown

	_apply_bar_style(fighter_profile.fighter_color)
	var display_hp: int = fighter_profile.max_health if current_health < 0 else clampi(current_health, 0, maxi(fighter_profile.max_health, 1))
	_update_health_display(display_hp, fighter_profile.max_health, current_health == 0)


func _apply_bar_style(fill_color: Color) -> void:
	if health_bar == null:
		return
	var bg_box := StyleBoxFlat.new()
	bg_box.bg_color = Color(0.059, 0.071, 0.094, 1.0)
	bg_box.border_color = Color(0.231, 0.267, 0.337, 1.0)
	bg_box.set_border_width_all(1)

	var fill_box := StyleBoxFlat.new()
	fill_box.bg_color = fill_color
	fill_box.set_content_margin_all(1)

	health_bar.add_theme_stylebox_override("background", bg_box)
	health_bar.add_theme_stylebox_override("fill", fill_box)


func _update_health_display(current_health: int, max_health: int, ko: bool) -> void:
	var safe_max: int = maxi(max_health, 1)
	var safe_current: int = clampi(current_health, 0, safe_max)
	_current_max_health = safe_max
	if health_bar != null:
		health_bar.min_value = 0.0
		health_bar.max_value = float(safe_max)
		health_bar.value = float(safe_current)
	if health_label != null:
		if ko:
			health_label.text = "KO · 0/%d HP" % safe_max
			health_label.add_theme_color_override("font_color", Color(1.0, 0.69, 0.627, 1.0))
		else:
			health_label.text = "%d/%d HP" % [safe_current, safe_max]
			health_label.add_theme_color_override("font_color", Color(0.812, 0.839, 0.902, 1.0))
	_apply_ko_visual(ko)


func _apply_ko_visual(ko: bool) -> void:
	if card_panel != null:
		card_panel.modulate = Color(1.0, 1.0, 1.0, 0.58) if ko else Color(1.0, 1.0, 1.0, 1.0)


func is_ko() -> bool:
	return _is_ko


func get_bound_fighter_id() -> String:
	return _bound_fighter_id
#endregion
