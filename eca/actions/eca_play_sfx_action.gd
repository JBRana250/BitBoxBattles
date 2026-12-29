class_name EcaPlaySfxAction
extends EcaAction
## Requests a battle-scoped sound effect via BattleEventBus.
## Supports gating by collision damage so collision, hit and big_hit share one clean ECA action.

#region Types
enum DamageMode {
	ANY,
	NO_DAMAGE_ONLY,
	NORMAL_HIT_ONLY,
	BIG_HIT_ONLY,
}
#endregion

#region Properties
@export var sfx_id: String = "collision"
@export_range(-40.0, 12.0, 0.5) var volume_db: float = 0.0
@export_range(0.25, 4.0, 0.05) var pitch_scale: float = 1.0
@export var damage_mode: DamageMode = DamageMode.ANY
@export_range(1, 100000, 1) var big_hit_threshold: int = 20
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.event_bus == null or sfx_id.strip_edges().is_empty():
		return false
	var dmg: int = context.last_damage_dealt if context.last_damage_dealt > 0 else context.damage_amount
	if not _matches_damage_mode(dmg):
		return false
	context.event_bus.sfx_requested.emit(sfx_id.strip_edges().to_lower(), volume_db, pitch_scale)
	return true


func _matches_damage_mode(dmg: int) -> bool:
	match damage_mode:
		DamageMode.ANY:
			return true
		DamageMode.NO_DAMAGE_ONLY:
			return dmg <= 0
		DamageMode.NORMAL_HIT_ONLY:
			return dmg > 0 and dmg < maxi(big_hit_threshold, 1)
		DamageMode.BIG_HIT_ONLY:
			return dmg >= maxi(big_hit_threshold, 1)
	return true


func allows_post_death() -> bool:
	return true


func allows_post_battle() -> bool:
	return true


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if sfx_id.strip_edges().is_empty():
		errors.append("sfx_id must not be empty")
	if pitch_scale <= 0.0:
		errors.append("pitch_scale must be greater than zero")
	return errors
#endregion
