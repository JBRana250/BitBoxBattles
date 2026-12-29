class_name EcaExecutor
extends RefCounted
## Executes validated EcaEvent collections in deterministic order with reentrancy protection.
## Structure: Event holds Array[EcaAction], and each Action holds Array[EcaCondition].

#region Constants
const MAX_EXECUTION_DEPTH: int = 8
#endregion

#region Ordering
static func sort_events(events: Array[EcaEvent]) -> Array[EcaEvent]:
	var indexed: Array[Dictionary] = []
	for i: int in range(events.size()):
		var event: EcaEvent = events[i]
		if event == null:
			continue
		indexed.append({"event": event, "index": i})

	indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var event_a: EcaEvent = a["event"] as EcaEvent
		var event_b: EcaEvent = b["event"] as EcaEvent
		if event_a.origin != event_b.origin:
			return int(event_a.origin) < int(event_b.origin)
		if event_a.priority != event_b.priority:
			return event_a.priority > event_b.priority
		return int(a["index"]) < int(b["index"])
	)

	var sorted: Array[EcaEvent] = []
	for entry: Dictionary in indexed:
		sorted.append(entry["event"] as EcaEvent)
	return sorted
#endregion

#region Execution
static func execute_event_type(
	events: Array[EcaEvent],
	context: EcaContext,
	on_event_executed: Callable = Callable()
) -> int:
	if context == null:
		ProjectLog.error("EcaExecutor", "Cannot execute events with a null EcaContext")
		return 0
	if context.execution_depth >= MAX_EXECUTION_DEPTH:
		ProjectLog.warning(
			"EcaExecutor",
			"Halted ECA execution for '%s' at max reentrancy depth %d" % [context.owner_fighter_id, MAX_EXECUTION_DEPTH]
		)
		return 0

	var ordered: Array[EcaEvent] = sort_events(events)
	var executed_event_count: int = 0
	for event: EcaEvent in ordered:
		if event == null or not event.enabled:
			continue
		if event.get_event_type() != context.event_type:
			continue
		if execute_single_event(event, context, on_event_executed):
			executed_event_count += 1
	return executed_event_count


static func execute_single_event(
	event: EcaEvent,
	context: EcaContext,
	on_event_executed: Callable = Callable()
) -> bool:
	if event == null or not event.enabled or context == null:
		return false
	if context.execution_depth >= MAX_EXECUTION_DEPTH:
		ProjectLog.warning(
			"EcaExecutor",
			"Skipped event '%s' at max reentrancy depth %d" % [event.event_id, MAX_EXECUTION_DEPTH]
		)
		return false

	var ran_any_action: bool = false
	for action: EcaAction in event.actions:
		if action == null or not action.enabled:
			continue
		if action.execute(context):
			ran_any_action = true

	if ran_any_action and on_event_executed.is_valid():
		on_event_executed.call(event)
	return ran_any_action
#endregion
