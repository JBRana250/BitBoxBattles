class_name GladiatorRecord
extends RefCounted
## Canonical owned gladiator state enforcing the strict single-location invariant.
## Holds persistent HP, combat/drag-lock flags, upgrades, star tier, cost ledger, and respawn timer.

#region Enums
enum LocationKind {
	BARRACKS,
	ARENA,
}

enum Status {
	IDLE,
	FIGHTING,
	BETWEEN_ROUNDS,
	KO_RESPAWNING,
}
#endregion

#region Properties
var instance_id: String = ""
var archetype_id: String = ""
var display_name: String = ""
var role_label: String = "Flex"
var synergy_tag: String = "Hearthless"
var star_tier: int = 1
var strength_rating: float = 1.0

var base_max_hp: int = 100
var base_damage: int = 15
var base_speed_scale: float = 1.0

var hp: int = 100
var max_hp: int = 100
var effective_damage: int = 15
var speed_multiplier: float = 1.0

var speed_upgrade_lvl: int = 0
var power_upgrade_lvl: int = 0
var base_cost: int = 25
var cumulative_cost: int = 25

var location_kind: LocationKind = LocationKind.BARRACKS
var arena_id: String = ""
var in_combat: bool = false
var is_ko: bool = false
var respawn_remaining: float = 0.0
var hp_regen_buffer: float = 0.0
var status: Status = Status.IDLE
var accent_color: Color = Color(0.56, 0.77, 1.0, 1.0)
var fighter_color: Color = Color(0.23, 0.53, 0.91, 1.0)
#endregion

#region Factory
static func create_from_archetype(p_instance_id: String, archetype: GladiatorArchetype) -> GladiatorRecord:
	var record := GladiatorRecord.new()
	var base_stats: Dictionary = GladiatorCatalog.build_base_stats_for(archetype)
	record.instance_id = p_instance_id
	record.archetype_id = archetype.archetype_id
	record.display_name = archetype.display_name
	record.role_label = archetype.role_label
	record.synergy_tag = archetype.synergy_tag
	record.star_tier = 1
	record.strength_rating = archetype.strength_rating
	record.base_max_hp = int(base_stats["max_hp"])
	record.base_damage = int(base_stats["damage"])
	record.base_speed_scale = archetype.speed_scale
	record.base_cost = archetype.base_cost
	record.cumulative_cost = archetype.base_cost
	record.accent_color = archetype.accent_color
	record.fighter_color = archetype.fighter_color
	record.recompute_effective_stats(0.0, 0.0, true)
	record.hp = record.max_hp
	return record
#endregion

#region Stat Calculation & State Queries
func recompute_effective_stats(
	synergy_hp_bonus_pct: float = 0.0,
	synergy_atk_bonus_pct: float = 0.0,
	preserve_hp_delta: bool = true
) -> void:
	var star_mult: float = 1.0 + float(maxi(star_tier - 1, 0)) * BarracksConfig.STAR_STAT_MULTIPLIER_STEP
	var upgraded_hp: float = float(base_max_hp + power_upgrade_lvl * BarracksConfig.POWER_HP_BONUS_PER_LEVEL)
	var upgraded_dmg: float = float(base_damage + power_upgrade_lvl * BarracksConfig.POWER_DAMAGE_BONUS_PER_LEVEL)

	var new_max_hp: int = maxi(1, int(round(upgraded_hp * star_mult * (1.0 + maxf(synergy_hp_bonus_pct, 0.0)))))
	var hp_delta: int = new_max_hp - max_hp
	max_hp = new_max_hp
	effective_damage = maxi(1, int(round(upgraded_dmg * star_mult * (1.0 + maxf(synergy_atk_bonus_pct, 0.0)))))
	speed_multiplier = maxf(base_speed_scale * (1.0 + float(speed_upgrade_lvl) * BarracksConfig.SPEED_BONUS_PER_LEVEL), 0.1)

	if is_ko:
		hp = 0
	elif preserve_hp_delta and hp_delta > 0:
		hp = mini(hp + hp_delta, max_hp)
	else:
		hp = clampi(hp, 1, max_hp)


func can_drag() -> bool:
	return not in_combat


func is_in_barracks() -> bool:
	return location_kind == LocationKind.BARRACKS


func is_in_arena(target_arena_id: String) -> bool:
	return location_kind == LocationKind.ARENA and arena_id == target_arena_id


func get_location_key() -> String:
	if location_kind == LocationKind.BARRACKS:
		return "barracks"
	return "arena:%s" % arena_id


func get_location_label() -> String:
	if location_kind == LocationKind.BARRACKS:
		return "Barracks"
	if arena_id.begins_with("arena_"):
		return "Arena %s" % arena_id.trim_prefix("arena_")
	return arena_id


func get_status_label() -> String:
	if is_ko:
		return "KO / Respawning (%.1fs)" % maxf(respawn_remaining, 0.0)
	match status:
		Status.FIGHTING:
			return "Fighting"
		Status.BETWEEN_ROUNDS:
			return "Between Rounds"
		_:
			return "Idle"


func get_effective_strength() -> float:
	var upgrade_bonus: float = float(speed_upgrade_lvl + power_upgrade_lvl) * 0.25
	return strength_rating * (1.0 + float(maxi(star_tier - 1, 0)) * 0.5) + upgrade_bonus


func get_respawn_duration() -> float:
	return BarracksConfig.calculate_respawn_seconds(star_tier, get_effective_strength())


func get_display_title() -> String:
	return "%s ★%d" % [display_name, star_tier]


func refresh_status(arena_round_active: bool) -> void:
	if is_ko:
		status = Status.KO_RESPAWNING
		in_combat = false
	elif location_kind == LocationKind.BARRACKS:
		status = Status.IDLE
		in_combat = false
	elif in_combat or arena_round_active:
		status = Status.FIGHTING if in_combat else Status.BETWEEN_ROUNDS
	else:
		status = Status.BETWEEN_ROUNDS
#endregion
