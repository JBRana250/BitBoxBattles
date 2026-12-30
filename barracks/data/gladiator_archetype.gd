class_name GladiatorArchetype
extends RefCounted
## Immutable archetype template mapping a Barracks unit identity to an existing FighterProfile asset.
## Holds synergy tags, onboarding role labels, roll weights, and base scaling metadata.

#region Properties
var archetype_id: String = ""
var display_name: String = ""
var role_label: String = "Flex"
var synergy_tag: String = "Hearthless"
var profile_path: String = ""
var base_cost: int = 25
var roll_weight: float = 1.0
var strength_rating: float = 1.0
var hp_scale: float = 1.0
var damage_scale: float = 1.0
var speed_scale: float = 1.0
var accent_color: Color = Color(0.56, 0.77, 1.0, 1.0)
var fighter_color: Color = Color(0.23, 0.53, 0.91, 1.0)
#endregion

#region Factory
static func create(
	p_id: String,
	p_name: String,
	p_role: String,
	p_synergy: String,
	p_profile_path: String,
	p_cost: int,
	p_weight: float,
	p_strength: float,
	p_hp_scale: float,
	p_damage_scale: float,
	p_speed_scale: float,
	p_accent: Color,
	p_color: Color
) -> GladiatorArchetype:
	var item := GladiatorArchetype.new()
	item.archetype_id = p_id
	item.display_name = p_name
	item.role_label = p_role
	item.synergy_tag = p_synergy
	item.profile_path = p_profile_path
	item.base_cost = maxi(p_cost, 1)
	item.roll_weight = maxf(p_weight, 0.0)
	item.strength_rating = maxf(p_strength, 0.1)
	item.hp_scale = maxf(p_hp_scale, 0.1)
	item.damage_scale = maxf(p_damage_scale, 0.1)
	item.speed_scale = maxf(p_speed_scale, 0.1)
	item.accent_color = p_accent
	item.fighter_color = p_color
	return item
#endregion
