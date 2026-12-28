class_name EcaStateCondition
extends EcaCondition
## Evaluates whether the owner fighter's state machine matches the required state.

#region Properties
@export var required_state: FighterStateMachineComponent.State = FighterStateMachineComponent.State.ACTIVE
#endregion

#region Evaluation
func evaluate(context: EcaContext) -> bool:
	if context == null or not context.has_live_owner():
		return false
	var sm: FighterStateMachineComponent = context.owner_fighter.state_machine_component
	if not is_instance_valid(sm):
		return false
	return sm.get_state() == required_state


func allows_post_death() -> bool:
	return false


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if (
		required_state != FighterStateMachineComponent.State.ACTIVE
		and required_state != FighterStateMachineComponent.State.INACTIVE
	):
		errors.append("invalid required_state")
	return errors
#endregion
