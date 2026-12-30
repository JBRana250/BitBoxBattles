class_name BarracksConfig
extends RefCounted
## Central tunable constants for Milestone 1 Barracks, economy, regen, respawns, and waves.
## Keeps progression balance values in one place without mutating core combat resources.

#region Economy & Capacity
const STARTING_GOLD: int = 120
const BASE_ROLL_COST: int = 25
const BASE_BARRACKS_CAPACITY: int = 6
const MAX_BARRACKS_CAPACITY: int = 14
const SLOT_UPGRADE_STEP: int = 2
const SLOT_UPGRADE_BASE_COST: int = 40
const SLOT_UPGRADE_COST_STEP: int = 35
const SELL_REFUND_RATIO: float = 0.70
#endregion

#region Stat Upgrades & Synergy
const SPEED_UPGRADE_BASE_COST: int = 20
const SPEED_UPGRADE_COST_STEP: int = 18
const SPEED_BONUS_PER_LEVEL: float = 0.12

const POWER_UPGRADE_BASE_COST: int = 20
const POWER_UPGRADE_COST_STEP: int = 18
const POWER_DAMAGE_BONUS_PER_LEVEL: int = 4
const POWER_HP_BONUS_PER_LEVEL: int = 12

const STAR_STAT_MULTIPLIER_STEP: float = 0.35

const SYNERGY_PAIR_THRESHOLD: int = 2
const SYNERGY_HP_BONUS_PCT: float = 0.15
const SYNERGY_ATK_BONUS_PCT: float = 0.15
#endregion

#region Regen, Respawn & Waves
const BARRACKS_REGEN_HP_PER_SEC: float = 16.0
const ARENA_BETWEEN_ROUNDS_REGEN_HP_PER_SEC: float = 3.0
const COMBAT_BASE_REGEN_HP_PER_SEC: float = 0.0

const RESPAWN_BASE_SECONDS: float = 3.5
const RESPAWN_PER_STAR_SECONDS: float = 2.0
const RESPAWN_PER_STRENGTH_SECOND: float = 0.45

const WAVE_INTERVAL_SECONDS: float = 4.0
const WAVE_BASE_GOLD_REWARD: int = 22
const WAVE_GOLD_PER_NUMBER: int = 6
const WAVE_GOLD_DRAW_RATIO: float = 0.50
const WAVE_ENEMY_HP_SCALE_PER_WAVE: float = 0.08
const WAVE_ENEMY_DMG_SCALE_PER_WAVE: float = 0.06
#endregion

#region Seeded Onboarding Sequence
const SEEDED_ROLL_ORDER: Array[String] = [
	"penitent",
	"acolyte",
	"rogue",
]
#endregion

#region Helpers
static func get_slot_upgrade_cost(current_capacity: int) -> int:
	var upgrades_bought: int = maxi(0, (current_capacity - BASE_BARRACKS_CAPACITY) / maxi(SLOT_UPGRADE_STEP, 1))
	return SLOT_UPGRADE_BASE_COST + upgrades_bought * SLOT_UPGRADE_COST_STEP


static func get_speed_upgrade_cost(current_level: int) -> int:
	return SPEED_UPGRADE_BASE_COST + maxi(current_level, 0) * SPEED_UPGRADE_COST_STEP


static func get_power_upgrade_cost(current_level: int) -> int:
	return POWER_UPGRADE_BASE_COST + maxi(current_level, 0) * POWER_UPGRADE_COST_STEP


static func calculate_respawn_seconds(star_tier: int, strength_rating: float) -> float:
	var safe_star: int = maxi(star_tier, 1)
	var safe_strength: float = maxf(strength_rating, 0.0)
	return RESPAWN_BASE_SECONDS + float(safe_star - 1) * RESPAWN_PER_STAR_SECONDS + safe_strength * RESPAWN_PER_STRENGTH_SECOND
#endregion
