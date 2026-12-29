class_name FighterRuntimeState
extends Resource
## Mutable state owned by exactly one Fighter instance.
## Spawn transform and scene-tree references intentionally do not live here.

#region Properties
var profile_id: String
var display_name: String
var max_health: int
var current_health: int
var mass: float
var contact_damage: int
var damage_variance: float = 0.15
var contact_knockback: float
var contact_cooldown: float
var appearance_texture: Texture2D
var inactive_texture: Texture2D
var accent_color: Color = Color(0.56, 0.77, 1.0, 1.0)
var fighter_color: Color = Color(0.23, 0.53, 0.91, 1.0)
var eca_events: Array[EcaEvent] = []
var is_alive: bool = true
#endregion

#region Creation
static func create_from_profile(profile: FighterProfile) -> FighterRuntimeState:
	if profile == null:
		push_error("FighterRuntimeState: cannot create runtime state from a null profile")
		return null
	var errors := profile.validate()
	if not errors.is_empty():
		push_error("FighterRuntimeState: invalid profile '%s': %s" % [profile.profile_id, "; ".join(errors)])
		return null

	var state := FighterRuntimeState.new()
	state.profile_id = profile.profile_id
	state.display_name = profile.display_name
	state.max_health = profile.max_health
	state.current_health = profile.max_health
	state.mass = profile.mass
	state.contact_damage = profile.contact_damage
	state.damage_variance = profile.damage_variance
	state.contact_knockback = profile.contact_knockback
	state.contact_cooldown = profile.contact_cooldown
	state.appearance_texture = profile.appearance_texture
	state.inactive_texture = profile.inactive_texture if profile.inactive_texture != null else profile.appearance_texture
	state.accent_color = profile.accent_color
	state.fighter_color = profile.fighter_color
	state.eca_events = profile.eca_events.duplicate()
	return state
#endregion

#region Modification
func apply_damage(amount: int) -> int:
	if not is_alive or amount <= 0:
		return 0
	var applied_damage: int = mini(amount, current_health)
	current_health -= applied_damage
	if current_health == 0:
		is_alive = false
	return applied_damage


func apply_healing(amount: int) -> int:
	if not is_alive or amount <= 0:
		return 0
	var applied_healing: int = mini(amount, max_health - current_health)
	current_health += applied_healing
	return applied_healing
#endregion
