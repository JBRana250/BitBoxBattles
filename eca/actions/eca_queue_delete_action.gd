class_name EcaQueueDeleteAction
extends EcaAction
## Safely queues the owner fighter node for deletion if it is still valid.

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.is_post_death or not is_instance_valid(context.owner_fighter):
		return false
	context.owner_fighter.queue_free()
	return true


func allows_post_death() -> bool:
	return false
#endregion
