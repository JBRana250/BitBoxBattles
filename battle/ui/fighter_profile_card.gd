@tool
class_name FighterProfileCard
extends PanelContainer
## Displays read-only FighterProfile sprite and configuration stats.

#region Properties
@export var profile: FighterProfile:
	set(value):
		profile = value
		_apply_profile()

@export_group("Scene References")
@export var sprite_rect: TextureRect
@export var name_label: Label
@export var stats_label: Label
#endregion

#region Initialization
func _ready() -> void:
	_apply_profile()


func _apply_profile() -> void:
	if profile == null:
		return
	if sprite_rect != null:
		sprite_rect.texture = profile.appearance_texture
	if name_label != null:
		name_label.text = profile.display_name
	if stats_label != null:
		stats_label.text = "HP %d · Mass %.1f · Dmg %d · KB %.0f · CD %.2fs" % [
			profile.max_health,
			profile.mass,
			profile.contact_damage,
			profile.contact_knockback,
			profile.contact_cooldown,
		]
#endregion
