class_name EcaAction
extends Resource
## Base resource contract for ECA actions.
## Each action owns an Array[EcaCondition] that must all pass before execution.

#region Properties
@export var action_id: String = "action"
@export var enabled: bool = true
@export var conditions: Array[EcaCondition] = []
#endregion

#region Execution
func execute(context: EcaContext) -> bool:
	if not enabled or context == null:
		return false
	if context.is_post_death and not allows_post_death():
		ProjectLog.warning(
			"EcaAction",
			"Skipped live-only action '%s' in post-death context" % action_id
		)
		return false
	if context.is_post_battle and not allows_post_battle():
		return false
	if not evaluate_conditions(context):
		return false
	return _perform(context)


func evaluate_conditions(context: EcaContext) -> bool:
	for condition: EcaCondition in conditions:
		if condition == null:
			return false
		if context.is_post_death and not condition.allows_post_death():
			return false
		if not condition.evaluate(context):
			return false
	return true


func _perform(_context: EcaContext) -> bool:
	return false


func allows_post_death() -> bool:
	return false


func allows_post_battle() -> bool:
	return false
#endregion

#region Validation
func validate(is_death_event: bool = false) -> PackedStringArray:
	var errors := PackedStringArray()
	if is_death_event and not allows_post_death():
		errors.append("action '%s' does not support post-death context" % action_id)

	for i: int in range(conditions.size()):
		var condition: EcaCondition = conditions[i]
		if condition == null:
			errors.append("conditions[%d] must not be null" % i)
			continue
		for err: String in condition.validate():
			errors.append("conditions[%d]: %s" % [i, err])
		if is_death_event and not condition.allows_post_death():
			errors.append("conditions[%d] does not support post-death context" % i)

	for err: String in _validate_action():
		errors.append(err)
	return errors


func _validate_action() -> PackedStringArray:
	return PackedStringArray()
#endregion
