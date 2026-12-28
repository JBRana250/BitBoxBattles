class_name EcaPostDeathPulseAction
extends EcaAction
## Post-death safe action that notifies the battle-scoped event bus using a surviving
## FighterDeathSnapshot instead of touching any freed fighter node.

#region Execution
func _perform(context: EcaContext) -> bool:
	if not context.is_post_death or context.death_snapshot == null:
		return false
	if context.event_bus == null:
		return false
	context.event_bus.eca_rule_executed.emit(
		context.owner_fighter_id,
		EcaEvent.event_type_to_string(context.event_type),
		action_id
	)
	return true


func allows_post_death() -> bool:
	return true
#endregion
