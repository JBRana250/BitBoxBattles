class_name GladiatorMergeService
extends RefCounted
## Pure exact-copy merge helper shared between Milestone 1 Barracks and future Milestone 2 Expedition Mode.
## Requires matching archetype and star tier, keeps higher upgrade levels, and snaps result to Barracks.

#region Result Type
class MergeResult extends RefCounted:
	var ok: bool = false
	var error: String = ""
	var survivor: GladiatorRecord
	var consumed_id: String = ""
#endregion

#region Validation & Merge Execution
static func can_merge(first: GladiatorRecord, second: GladiatorRecord) -> bool:
	if first == null or second == null:
		return false
	if first == second or first.instance_id == second.instance_id:
		return false
	if first.archetype_id != second.archetype_id:
		return false
	if first.star_tier != second.star_tier:
		return false
	if first.in_combat or second.in_combat:
		return false
	return true


static func find_merge_partner(
	target: GladiatorRecord,
	candidates: Array[GladiatorRecord]
) -> GladiatorRecord:
	if target == null:
		return null
	for candidate: GladiatorRecord in candidates:
		if can_merge(target, candidate):
			return candidate
	return null


static func merge_records(
	survivor: GladiatorRecord,
	consumed: GladiatorRecord,
	snap_to_barracks: bool = true
) -> MergeResult:
	var result := MergeResult.new()
	if not can_merge(survivor, consumed):
		result.error = _explain_merge_failure(survivor, consumed)
		return result

	var survivor_ratio: float = float(survivor.hp) / float(maxi(survivor.max_hp, 1))
	var consumed_ratio: float = float(consumed.hp) / float(maxi(consumed.max_hp, 1))
	var best_ratio: float = maxf(survivor_ratio, consumed_ratio)

	survivor.star_tier += 1
	survivor.speed_upgrade_lvl = maxi(survivor.speed_upgrade_lvl, consumed.speed_upgrade_lvl)
	survivor.power_upgrade_lvl = maxi(survivor.power_upgrade_lvl, consumed.power_upgrade_lvl)
	survivor.cumulative_cost += consumed.cumulative_cost
	survivor.in_combat = false

	if snap_to_barracks:
		survivor.location_kind = GladiatorRecord.LocationKind.BARRACKS
		survivor.arena_id = ""

	survivor.recompute_effective_stats(0.0, 0.0, false)
	if best_ratio > 0.0:
		survivor.is_ko = false
		survivor.respawn_remaining = 0.0
		survivor.hp = clampi(int(round(float(survivor.max_hp) * best_ratio)), 1, survivor.max_hp)
	survivor.refresh_status(false)

	result.ok = true
	result.survivor = survivor
	result.consumed_id = consumed.instance_id
	return result


static func _explain_merge_failure(first: GladiatorRecord, second: GladiatorRecord) -> String:
	if first == null or second == null:
		return "Missing gladiator for merge"
	if first == second or first.instance_id == second.instance_id:
		return "Cannot merge a gladiator with itself"
	if first.archetype_id != second.archetype_id:
		return "Exact-copy merge requires matching archetype"
	if first.star_tier != second.star_tier:
		return "Exact-copy merge requires matching star tier"
	if first.in_combat or second.in_combat:
		return "Cannot merge while a copy is in active combat"
	return "Merge validation failed"
#endregion
