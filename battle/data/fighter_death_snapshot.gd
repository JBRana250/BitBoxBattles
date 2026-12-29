class_name FighterDeathSnapshot
extends RefCounted
## Immutable surviving context captured from a Fighter immediately before deletion.
## Post-death effects and battle results must read this snapshot instead of a freed node.

#region Properties
var battle_id: String
var fighter_id: String
var fighter_instance_id: int
var profile_id: String
var display_name: String
var death_position: Vector2
var death_rotation: float
var max_health: int
var final_health: int
var accent_color: Color
var fighter_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
var killer_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
var has_killer_color: bool = false
var killer_fighter_id: String = ""
var sprite_texture: Texture2D
var sprite_scale: Vector2 = Vector2.ONE
var sprite_rotation: float = 0.0
#endregion

#region Creation
static func create_from_fighter(
	fighter: Fighter,
	p_battle_id: String = "",
	p_fighter_id: String = "",
	p_accent_color: Color = Color(-1.0, -1.0, -1.0, 1.0),
	p_killer_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
) -> FighterDeathSnapshot:
	if not is_instance_valid(fighter):
		ProjectLog.error("FighterDeathSnapshot", "Cannot capture snapshot from an invalid fighter instance")
		return null

	var snapshot := FighterDeathSnapshot.new()
	snapshot.battle_id = p_battle_id
	snapshot.fighter_id = p_fighter_id if not p_fighter_id.is_empty() else String(fighter.name)
	snapshot.fighter_instance_id = fighter.get_instance_id()
	snapshot.death_position = fighter.global_position
	snapshot.death_rotation = fighter.global_rotation
	if is_instance_valid(fighter.fighter_sprite):
		snapshot.sprite_texture = fighter.fighter_sprite.texture
		snapshot.sprite_scale = fighter.fighter_sprite.global_scale
		snapshot.sprite_rotation = fighter.fighter_sprite.global_rotation

	if fighter.runtime_state != null:
		snapshot.profile_id = fighter.runtime_state.profile_id
		snapshot.display_name = fighter.runtime_state.display_name
		snapshot.max_health = fighter.runtime_state.max_health
		snapshot.final_health = fighter.runtime_state.current_health
		snapshot.accent_color = fighter.runtime_state.accent_color if p_accent_color.r < 0.0 else p_accent_color
		snapshot.fighter_color = fighter.runtime_state.fighter_color
	elif fighter.profile != null:
		snapshot.profile_id = fighter.profile.profile_id
		snapshot.display_name = fighter.profile.display_name
		snapshot.max_health = fighter.profile.max_health
		snapshot.final_health = 0
		snapshot.accent_color = fighter.profile.accent_color if p_accent_color.r < 0.0 else p_accent_color
		snapshot.fighter_color = fighter.profile.fighter_color
	else:
		snapshot.profile_id = "unknown"
		snapshot.display_name = fighter.name
		snapshot.max_health = 0
		snapshot.final_health = 0
		snapshot.accent_color = Color(0.85, 0.9, 1.0, 1.0) if p_accent_color.r < 0.0 else p_accent_color
		snapshot.fighter_color = snapshot.accent_color

	if p_killer_color.r >= 0.0:
		snapshot.killer_color = Color(p_killer_color.r, p_killer_color.g, p_killer_color.b, 1.0)
		snapshot.has_killer_color = true
	elif is_instance_valid(fighter.health_component) and fighter.health_component.has_last_attacker_color():
		snapshot.killer_color = fighter.health_component.get_last_attacker_color()
		snapshot.killer_fighter_id = fighter.health_component.get_last_attacker_id()
		snapshot.has_killer_color = true
	else:
		snapshot.killer_color = snapshot.fighter_color
		snapshot.has_killer_color = false
	return snapshot
#endregion
