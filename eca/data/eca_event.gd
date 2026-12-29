class_name EcaEvent
extends Resource
## Base resource contract for ECA events.
## Each event owns an ordered Array[EcaAction] executed when the event fires.

#region Types
enum EventType {
	BATTLE_START,
	COLLISION,
	DAMAGE_TAKEN,
	DEATH,
	REPEATING_TIMER,
	WALL_COLLISION,
}

enum Origin {
	BUILT_IN = 0,
	CUSTOM = 1,
}
#endregion

#region Properties
@export var event_id: String = "event"
@export var enabled: bool = true
@export var origin: Origin = Origin.CUSTOM
@export var priority: int = 0
@export var actions: Array[EcaAction] = []
#endregion

#region Interface & Validation
func get_event_type() -> EventType:
	return EventType.BATTLE_START


func get_event_label() -> String:
	return event_type_to_string(get_event_type())


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if event_id.strip_edges().is_empty():
		errors.append("event_id must not be empty")

	var is_death_event: bool = get_event_type() == EventType.DEATH
	if actions.is_empty():
		errors.append("at least one action is required")

	for i: int in range(actions.size()):
		var action: EcaAction = actions[i]
		if action == null:
			errors.append("actions[%d] must not be null" % i)
			continue
		for err: String in action.validate(is_death_event):
			errors.append("actions[%d]: %s" % [i, err])

	return errors


static func event_type_to_string(event_type: EventType) -> String:
	match event_type:
		EventType.BATTLE_START:
			return "battle_start"
		EventType.COLLISION:
			return "collision"
		EventType.DAMAGE_TAKEN:
			return "damage_taken"
		EventType.DEATH:
			return "death"
		EventType.REPEATING_TIMER:
			return "repeating_timer"
		EventType.WALL_COLLISION:
			return "wall_collision"
	return "unknown"
#endregion
