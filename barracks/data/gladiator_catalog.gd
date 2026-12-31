class_name GladiatorCatalog
extends RefCounted
## Defines playable gladiator archetypes and builds isolated runtime FighterProfile clones for combat.
## Reuses existing res://fighter/profiles/*.tres assets without ever mutating saved resources.

#region Constants
const PAST_BOT_PATH: String = "res://fighter/profiles/past_bot.tres"
const FUTURE_BOT_PATH: String = "res://fighter/profiles/future_bot.tres"
const BLUE_FIGHTER_PATH: String = "res://fighter/profiles/test/blue_fighter.tres"
const RED_FIGHTER_PATH: String = "res://fighter/profiles/test/red_fighter.tres"
#endregion

#region Archetype Registry
static func get_all_archetypes() -> Array[GladiatorArchetype]:
	return [
		# Seeded Roll 1: Anchor (Flayhollow)
		GladiatorArchetype.create(
			"penitent",
			"Penitent",
			"Anchor",
			"Flayhollow",
			RED_FIGHTER_PATH,
			25,
			2.2,
			1.6,
			1.15,
			0.95,
			0.95,
			Color(0.95, 0.65, 0.58, 1.0),
			Color(0.84, 0.29, 0.27, 1.0)
		),
		# Seeded Roll 2: Synergy Partner (Flayhollow pair -> +15% HP & +15% ATK)
		GladiatorArchetype.create(
			"acolyte",
			"Acolyte",
			"Partner",
			"Flayhollow",
			FUTURE_BOT_PATH,
			25,
			2.2,
			1.4,
			0.95,
			1.05,
			1.0,
			Color(0.82, 0.72, 0.98, 1.0),
			Color(0.57, 0.36, 0.86, 1.0)
		),
		# Seeded Roll 3: Flex (Hearthless)
		GladiatorArchetype.create(
			"rogue",
			"Rogue",
			"Flex",
			"Hearthless",
			PAST_BOT_PATH,
			25,
			2.4,
			1.2,
			0.90,
			1.0,
			1.18,
			Color(0.98, 0.82, 0.52, 1.0),
			Color(0.88, 0.56, 0.20, 1.0)
		),
		# Roll 4+ pool additions
		GladiatorArchetype.create(
			"adventurer",
			"Adventurer",
			"Bruiser",
			"Hearthless",
			BLUE_FIGHTER_PATH,
			25,
			2.0,
			1.3,
			1.0,
			1.0,
			1.0,
			Color(0.56, 0.77, 1.0, 1.0),
			Color(0.23, 0.53, 0.91, 1.0)
		),
		GladiatorArchetype.create(
			"rook",
			"Rook",
			"Tank",
			"Crownspire",
			RED_FIGHTER_PATH,
			35,
			1.2,
			2.4,
			1.35,
			0.90,
			0.88,
			Color(0.68, 0.92, 0.82, 1.0),
			Color(0.22, 0.68, 0.52, 1.0)
		),
		GladiatorArchetype.create(
			"knight",
			"Knight",
			"Skirmisher",
			"Crownspire",
			FUTURE_BOT_PATH,
			35,
			1.2,
			2.1,
			1.05,
			1.15,
			1.10,
			Color(0.76, 0.86, 1.0, 1.0),
			Color(0.32, 0.52, 0.88, 1.0)
		),
	]


static func get_by_id(archetype_id: String) -> GladiatorArchetype:
	for archetype: GladiatorArchetype in get_all_archetypes():
		if archetype.archetype_id == archetype_id:
			return archetype
	return null
#endregion

#region Profile Cloning & Scaling
static func build_base_stats_for(archetype: GladiatorArchetype) -> Dictionary:
	var source_profile: FighterProfile = ResourceLoader.load(archetype.profile_path) as FighterProfile
	if source_profile == null:
		return {"max_hp": 100, "damage": 15}
	return {
		"max_hp": maxi(1, int(round(float(source_profile.max_health) * archetype.hp_scale))),
		"damage": maxi(1, int(round(float(source_profile.contact_damage) * archetype.damage_scale))),
	}


static func create_runtime_profile(
	archetype: GladiatorArchetype,
	display_name: String,
	max_health: int,
	contact_damage: int
) -> FighterProfile:
	var base_profile: FighterProfile = ResourceLoader.load(archetype.profile_path) as FighterProfile
	if base_profile == null:
		ProjectLog.error("GladiatorCatalog", "Failed to load profile resource '%s'" % archetype.profile_path)
		return null
	var cloned := FighterProfile.new()
	cloned.profile_id = "%s_runtime" % archetype.archetype_id
	cloned.display_name = display_name
	cloned.max_health = maxi(max_health, 1)
	cloned.mass = base_profile.mass
	cloned.contact_damage = maxi(contact_damage, 0)
	cloned.damage_variance = base_profile.damage_variance
	cloned.contact_knockback = base_profile.contact_knockback
	cloned.contact_cooldown = base_profile.contact_cooldown
	cloned.appearance_texture = base_profile.appearance_texture
	cloned.inactive_texture = base_profile.inactive_texture
	cloned.appearance_asset_id = base_profile.appearance_asset_id
	cloned.inactive_asset_id = base_profile.inactive_asset_id
	cloned.accent_color = archetype.accent_color
	cloned.fighter_color = archetype.fighter_color
	cloned.eca_events = base_profile.eca_events.duplicate()
	return cloned


static func create_fixed_enemy_profile(
	archetype_id: String = BarracksConfig.STARTING_ARENA_ENEMY_ARCHETYPE_ID
) -> FighterProfile:
	var archetype: GladiatorArchetype = get_by_id(archetype_id)
	if archetype == null:
		ProjectLog.error("GladiatorCatalog", "Unknown fixed enemy archetype '%s'" % archetype_id)
		return null
	var base_stats: Dictionary = build_base_stats_for(archetype)
	return create_runtime_profile(
		archetype,
		archetype.display_name,
		int(base_stats["max_hp"]),
		int(base_stats["damage"])
	)
#endregion
