class_name EcaTriggerEvent
extends EcaEvent
## Discrete fighter lifecycle event resource for battle start, collision, damage and death.

#region Types
enum TriggerKind {
	BATTLE_START,
	COLLISION,
	DAMAGE_TAKEN,
	DEATH,
	WALL_COLLISION,
}
#endregion

#region Properties
@export var trigger_kind: TriggerKind = TriggerKind.BATTLE_START
#endregion

#region Overrides
func get_event_type() -> EcaEvent.EventType:
	match trigger_kind:
		TriggerKind.BATTLE_START:
			return EcaEvent.EventType.BATTLE_START
		TriggerKind.COLLISION:
			return EcaEvent.EventType.COLLISION
		TriggerKind.DAMAGE_TAKEN:
			return EcaEvent.EventType.DAMAGE_TAKEN
		TriggerKind.DEATH:
			return EcaEvent.EventType.DEATH
		TriggerKind.WALL_COLLISION:
			return EcaEvent.EventType.WALL_COLLISION
	return EcaEvent.EventType.BATTLE_START


func validate() -> PackedStringArray:
	var errors: PackedStringArray = super.validate()
	if trigger_kind < TriggerKind.BATTLE_START or trigger_kind > TriggerKind.WALL_COLLISION:
		errors.append("invalid trigger_kind")
	return errors
#endregion
