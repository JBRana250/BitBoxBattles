class_name BarracksEconomyService
extends RefCounted
## Handles gold ledger, seeded Rolls 1-3 + weighted RNG Roll 4+, synergy bonuses, and cumulative sell refunds.
## Designed as a pure non-tree service so all economy rules remain deterministically testable.

#region Types
class SynergyResult extends RefCounted:
	var active_tag: String = ""
	var hp_bonus_pct: float = 0.0
	var atk_bonus_pct: float = 0.0
	var pair_count: int = 0
#endregion

#region Properties
var gold: int = BarracksConfig.STARTING_GOLD
var roll_count: int = 0
var sell_refund_ratio: float = BarracksConfig.SELL_REFUND_RATIO
var _rng: RandomNumberGenerator
#endregion

#region Initialization
func _init(p_seed: int = 0) -> void:
	_rng = RandomNumberGenerator.new()
	if p_seed != 0:
		_rng.seed = p_seed
	else:
		_rng.randomize()
#endregion

#region Gold & Rolling
func can_afford(cost: int) -> bool:
	return gold >= maxi(cost, 0)


func spend_gold(cost: int) -> bool:
	var safe_cost: int = maxi(cost, 0)
	if gold < safe_cost:
		return false
	gold -= safe_cost
	return true


func add_gold(amount: int) -> void:
	if amount > 0:
		gold += amount


func peek_next_archetype() -> GladiatorArchetype:
	if roll_count < BarracksConfig.SEEDED_ROLL_ORDER.size():
		var seeded_id: String = BarracksConfig.SEEDED_ROLL_ORDER[roll_count]
		var seeded: GladiatorArchetype = GladiatorCatalog.get_by_id(seeded_id)
		if seeded != null:
			return seeded
	return _pick_weighted_archetype()


func roll_next_archetype() -> GladiatorArchetype:
	var chosen: GladiatorArchetype = peek_next_archetype()
	roll_count += 1
	return chosen


func _pick_weighted_archetype() -> GladiatorArchetype:
	var pool: Array[GladiatorArchetype] = GladiatorCatalog.get_all_archetypes()
	var total_weight: float = 0.0
	for item: GladiatorArchetype in pool:
		total_weight += maxf(item.roll_weight, 0.0)
	if total_weight <= 0.0:
		return pool[0]
	var target: float = _rng.randf() * total_weight
	var accum: float = 0.0
	for item: GladiatorArchetype in pool:
		accum += maxf(item.roll_weight, 0.0)
		if target <= accum:
			return item
	return pool[pool.size() - 1]
#endregion

#region Refunds, Wave Payouts & Synergies
func calculate_sell_refund(record: GladiatorRecord) -> int:
	if record == null:
		return 0
	var clamped_ratio: float = clampf(sell_refund_ratio, 0.0, 1.0)
	return maxi(0, int(floor(float(record.cumulative_cost) * clamped_ratio)))


static func calculate_wave_reward(wave_number: int, player_won: bool, is_draw: bool) -> int:
	var raw_reward: int = BarracksConfig.WAVE_BASE_GOLD_REWARD + maxi(wave_number - 1, 0) * BarracksConfig.WAVE_GOLD_PER_NUMBER
	if player_won:
		return raw_reward
	if is_draw:
		return maxi(5, int(round(float(raw_reward) * BarracksConfig.WAVE_GOLD_DRAW_RATIO)))
	return maxi(4, int(round(float(raw_reward) * 0.25)))


static func evaluate_arena_synergy(assigned: Array[GladiatorRecord]) -> SynergyResult:
	var result := SynergyResult.new()
	var counts: Dictionary[String, int] = {}
	for record: GladiatorRecord in assigned:
		if record == null or record.synergy_tag.is_empty():
			continue
		counts[record.synergy_tag] = int(counts.get(record.synergy_tag, 0)) + 1

	var best_tag: String = ""
	var best_count: int = 0
	for tag: String in counts.keys():
		var count: int = counts[tag]
		if count >= BarracksConfig.SYNERGY_PAIR_THRESHOLD and count > best_count:
			best_tag = tag
			best_count = count

	if not best_tag.is_empty():
		var pairs: int = best_count / BarracksConfig.SYNERGY_PAIR_THRESHOLD
		result.active_tag = best_tag
		result.pair_count = pairs
		result.hp_bonus_pct = float(pairs) * BarracksConfig.SYNERGY_HP_BONUS_PCT
		result.atk_bonus_pct = float(pairs) * BarracksConfig.SYNERGY_ATK_BONUS_PCT
	return result
#endregion
