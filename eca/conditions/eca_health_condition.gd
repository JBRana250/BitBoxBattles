class_name EcaHealthCondition
extends EcaCondition
## Evaluates owner fighter health (flat or ratio) against a threshold.
## Supports post-death evaluation by reading surviving FighterDeathSnapshot health values.

#region Types
enum Comparison {
	LESS_THAN,
	LESS_OR_EQUAL,
	GREATER_THAN,
	GREATER_OR_EQUAL,
	EQUAL,
}
#endregion

#region Properties
@export var comparison: Comparison = Comparison.LESS_OR_EQUAL
@export var threshold: float = 0.5
@export var use_ratio: bool = true
#endregion

#region Evaluation
func evaluate(context: EcaContext) -> bool:
	if context == null:
		return false
	var max_hp: int = context.get_owner_max_health()
	if max_hp <= 0:
		return false
	var current_hp: int = context.get_owner_health()
	var lhs: float = float(current_hp) / float(max_hp) if use_ratio else float(current_hp)
	match comparison:
		Comparison.LESS_THAN:
			return lhs < threshold
		Comparison.LESS_OR_EQUAL:
			return lhs <= threshold
		Comparison.GREATER_THAN:
			return lhs > threshold
		Comparison.GREATER_OR_EQUAL:
			return lhs >= threshold
		Comparison.EQUAL:
			return is_equal_approx(lhs, threshold)
	return false


func allows_post_death() -> bool:
	return true


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if is_nan(threshold) or is_inf(threshold):
		errors.append("threshold must be a finite number")
	if use_ratio and (threshold < 0.0 or threshold > 1.0):
		errors.append("ratio threshold must be between 0.0 and 1.0")
	return errors
#endregion
