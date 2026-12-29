class_name BattleResult
extends RefCounted
## Immutable terminal outcome produced when a single battle concludes.

#region Outcome Types
enum Outcome {
	NONE,
	VICTORY,
	DRAW,
	CANCELLED,
}
#endregion

#region Properties
var battle_id: String
var outcome: Outcome = Outcome.NONE
var winner_fighter_id: String = ""
var winner_display_name: String = ""
var surviving_fighter_ids: PackedStringArray = PackedStringArray()
var eliminated_snapshots: Array[FighterDeathSnapshot] = []
var elapsed_seconds: float = 0.0
#endregion

#region Creation
static func create(
	p_battle_id: String,
	p_outcome: Outcome,
	p_surviving_ids: PackedStringArray,
	p_eliminated: Array[FighterDeathSnapshot],
	p_elapsed_seconds: float,
	p_winner_id: String = "",
	p_winner_name: String = ""
) -> BattleResult:
	var result := BattleResult.new()
	result.battle_id = p_battle_id
	result.outcome = p_outcome
	result.surviving_fighter_ids = p_surviving_ids.duplicate()
	result.eliminated_snapshots = p_eliminated.duplicate()
	result.elapsed_seconds = maxf(p_elapsed_seconds, 0.0)
	result.winner_fighter_id = p_winner_id
	result.winner_display_name = p_winner_name
	return result
#endregion
