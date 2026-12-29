class_name EcaSpeedCondition
extends EcaCondition
## Evaluates the owner fighter's linear speed against a configurable threshold.
## Intended for ECA rules such as speed-gated trails, dashes or aura effects.

#region Types
enum Comparison {
	GREATER_OR_EQUAL,
	GREATER_THAN,
	LESS_OR_EQUAL,
	LESS_THAN,
}
#endregion

#region Properties
@export var comparison: Comparison = Comparison.GREATER_OR_EQUAL
@export_range(0.0, 5000.0, 10.0) var threshold: float = 220.0
#endregion

#region Evaluation
func evaluate(context: EcaContext) -> bool:
	if context == null or not context.has_live_owner():
		return false
	var speed: float = context.owner_fighter.linear_velocity.length()
	match comparison:
		Comparison.GREATER_OR_EQUAL:
			return speed >= threshold
		Comparison.GREATER_THAN:
			return speed > threshold
		Comparison.LESS_OR_EQUAL:
			return speed <= threshold
		Comparison.LESS_THAN:
			return speed < threshold
	return false


func allows_post_death() -> bool:
	return false


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if is_nan(threshold) or is_inf(threshold) or threshold < 0.0:
		errors.append("threshold must be a finite non-negative number")
	return errors
#endregion
