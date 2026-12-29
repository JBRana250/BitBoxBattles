class_name FighterProfile
extends Resource
## Saved, reusable fighter configuration. Never store battle-mutated values here.

#region Properties
@export var profile_id: String = "fighter"
@export var display_name: String = "Fighter"
@export_range(1, 100000, 1) var max_health: int = 100
@export_range(0.001, 1000.0, 0.001) var mass: float = 1.0
@export_range(0, 100000, 1) var contact_damage: int = 10
@export_range(0.0, 0.9, 0.01) var damage_variance: float = 0.15
@export_range(0.0, 100000.0, 0.1) var contact_knockback: float = 100.0
@export_range(0.0, 60.0, 0.01) var contact_cooldown: float = 0.5
@export var appearance_texture: Texture2D
@export var inactive_texture: Texture2D
@export var appearance_asset_id: String = ""
@export var inactive_asset_id: String = ""
@export var accent_color: Color = Color(0.56, 0.77, 1.0, 1.0)
@export var fighter_color: Color = Color(0.23, 0.53, 0.91, 1.0)
@export var eca_events: Array[EcaEvent] = []
#endregion

#region Validation (Ensure properties are "correct")
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if profile_id.strip_edges().is_empty():
		errors.append("profile_id must not be empty")
	if display_name.strip_edges().is_empty():
		errors.append("display_name must not be empty")
	if max_health <= 0:
		errors.append("max_health must be greater than zero")
	if mass <= 0.0:
		errors.append("mass must be greater than zero")
	if contact_damage < 0:
		errors.append("contact_damage must not be negative")
	if damage_variance < 0.0 or damage_variance > 0.9:
		errors.append("damage_variance must be between 0.0 and 0.9")
	if contact_knockback < 0.0:
		errors.append("contact_knockback must not be negative")
	if contact_cooldown < 0.0:
		errors.append("contact_cooldown must not be negative")
	if appearance_texture == null:
		errors.append("appearance_texture is required")
	for err: String in EcaEventValidator.validate_all(eca_events):
		errors.append("eca_events: %s" % err)
	return errors
#endregion
