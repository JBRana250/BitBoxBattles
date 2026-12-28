class_name EcaBuiltInEvents
extends RefCounted
## Constructs default built-in ECA events shared by all fighters.
## Built-in events run before custom events of the same type.

#region Built-In Event Factory
static func create_default_events() -> Array[EcaEvent]:
	return [
		create_contact_attack_event(),
		create_post_death_pulse_event(),
	]


static func create_contact_attack_event() -> EcaEvent:
	var active_condition := EcaStateCondition.new()
	active_condition.required_state = FighterStateMachineComponent.State.ACTIVE

	var attack_action := EcaContactAttackAction.new()
	attack_action.action_id = "built_in_contact_attack"
	attack_action.conditions = [active_condition]

	var event := EcaTriggerEvent.new()
	event.event_id = "built_in_collision"
	event.enabled = true
	event.origin = EcaEvent.Origin.BUILT_IN
	event.priority = 100
	event.trigger_kind = EcaTriggerEvent.TriggerKind.COLLISION
	event.actions = [attack_action]
	return event


static func create_post_death_pulse_event() -> EcaEvent:
	var pulse_action := EcaPostDeathPulseAction.new()
	pulse_action.action_id = "built_in_post_death_pulse"
	pulse_action.conditions = []

	var event := EcaTriggerEvent.new()
	event.event_id = "built_in_death_pulse"
	event.enabled = true
	event.origin = EcaEvent.Origin.BUILT_IN
	event.priority = 100
	event.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
	event.actions = [pulse_action]
	return event
#endregion
