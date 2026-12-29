class_name EcaRunnerComponent
extends Node
## Per-fighter ECA runtime owner managing validated events, repeating timers and subscriptions.
## Dispatches fighter and post-death snapshot events to EcaExecutor with explicit cleanup.

#region Properties
signal event_executed(event_id: String, event_type: int)

var _fighter: Fighter
var _event_bus: BattleEventBus
var _roster_provider: Callable = Callable()
var _battle_id: String = ""
var _events: Array[EcaEvent] = []
var _timer_events: Array[EcaEvent] = []
var _timer_accumulators: Array[float] = []
var _active: bool = false
var _post_battle: bool = false
var _initialized: bool = false
var _death_dispatched: bool = false
var _connected_collision: FighterCollisionComponent
var _connected_health: FighterHealthComponent
var _connected_death: FighterDeathComponent
#endregion

#region Initialization & Cleanup
func initialize(
	fighter: Fighter,
	custom_events: Array[EcaEvent],
	battle_id: String = "",
	include_built_in_events: bool = true
) -> bool:
	cleanup()
	if not RequiredDependency.validate(fighter, "EcaRunnerComponent", "fighter"):
		return false

	_fighter = fighter
	_battle_id = battle_id
	_death_dispatched = false

	var combined: Array[EcaEvent] = []
	if include_built_in_events:
		for built_in_event: EcaEvent in EcaBuiltInEvents.create_default_events():
			combined.append(built_in_event)
	for custom_event: EcaEvent in custom_events:
		combined.append(custom_event)

	_events = EcaExecutor.sort_events(EcaEventValidator.filter_valid_events(combined, String(fighter.name)))
	_rebuild_timer_entries()
	_connect_fighter_signals()
	_active = true
	_post_battle = false
	_initialized = true
	return true


func set_battle_services(event_bus: BattleEventBus, roster_provider: Callable) -> void:
	_event_bus = event_bus
	_roster_provider = roster_provider


func set_active(active: bool) -> void:
	_active = active
	if not active:
		_post_battle = false


func set_post_battle(enabled: bool) -> void:
	_post_battle = enabled


func is_post_battle() -> bool:
	return _post_battle


func cleanup() -> void:
	_disconnect_fighter_signals()
	_events.clear()
	_timer_events.clear()
	_timer_accumulators.clear()
	_event_bus = null
	_roster_provider = Callable()
	_fighter = null
	_active = false
	_post_battle = false
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region Signal Connections
func _connect_fighter_signals() -> void:
	if not is_instance_valid(_fighter):
		return
	if is_instance_valid(_fighter.collision_component):
		_connected_collision = _fighter.collision_component
		_connected_collision.set_eca_handles_contact(true)
		if not _connected_collision.contact_occurred.is_connected(_on_contact_occurred):
			_connected_collision.contact_occurred.connect(_on_contact_occurred)
		if not _connected_collision.wall_contact_detected.is_connected(_on_wall_contact_detected):
			_connected_collision.wall_contact_detected.connect(_on_wall_contact_detected)
	if is_instance_valid(_fighter.health_component):
		_connected_health = _fighter.health_component
		if not _connected_health.damaged.is_connected(_on_damaged):
			_connected_health.damaged.connect(_on_damaged)
	if is_instance_valid(_fighter.death_component):
		_connected_death = _fighter.death_component
		if not _connected_death.death_snapshot_ready.is_connected(_on_death_snapshot_ready):
			_connected_death.death_snapshot_ready.connect(_on_death_snapshot_ready)


func _disconnect_fighter_signals() -> void:
	if is_instance_valid(_connected_collision):
		_connected_collision.set_eca_handles_contact(false)
		if _connected_collision.contact_occurred.is_connected(_on_contact_occurred):
			_connected_collision.contact_occurred.disconnect(_on_contact_occurred)
		if _connected_collision.wall_contact_detected.is_connected(_on_wall_contact_detected):
			_connected_collision.wall_contact_detected.disconnect(_on_wall_contact_detected)
	if is_instance_valid(_connected_health):
		if _connected_health.damaged.is_connected(_on_damaged):
			_connected_health.damaged.disconnect(_on_damaged)
	if is_instance_valid(_connected_death):
		if _connected_death.death_snapshot_ready.is_connected(_on_death_snapshot_ready):
			_connected_death.death_snapshot_ready.disconnect(_on_death_snapshot_ready)
	_connected_collision = null
	_connected_health = null
	_connected_death = null
#endregion

#region Event Dispatch & Timers
func _rebuild_timer_entries() -> void:
	_timer_events.clear()
	_timer_accumulators.clear()
	for event: EcaEvent in _events:
		if event is EcaRepeatingTimerEvent:
			_timer_events.append(event)
			_timer_accumulators.append(0.0)


func trigger_battle_start() -> void:
	if not _can_dispatch_live():
		return
	for i: int in range(_timer_events.size()):
		var timer_event: EcaRepeatingTimerEvent = _timer_events[i] as EcaRepeatingTimerEvent
		if timer_event != null and timer_event.trigger_immediately:
			_dispatch_single_timer_event(timer_event, 0.0)
	var context: EcaContext = EcaContext.for_fighter(
		_fighter,
		EcaEvent.EventType.BATTLE_START,
		_battle_id,
		_event_bus,
		_roster_provider
	)
	EcaExecutor.execute_event_type(_events, context, _on_event_executed)


func tick_timers(delta: float) -> void:
	if not _can_dispatch_live() or delta <= 0.0:
		return
	for i: int in range(_timer_events.size()):
		var event: EcaEvent = _timer_events[i]
		if event == null or not event.enabled:
			continue
		var timer_event: EcaRepeatingTimerEvent = event as EcaRepeatingTimerEvent
		if timer_event == null or timer_event.interval_seconds <= 0.0:
			continue
		_timer_accumulators[i] += delta
		while _timer_accumulators[i] >= timer_event.interval_seconds:
			_timer_accumulators[i] -= timer_event.interval_seconds
			_dispatch_single_timer_event(event, timer_event.interval_seconds)
			if not _can_dispatch_live():
				return


func _physics_process(delta: float) -> void:
	tick_timers(delta)


func _dispatch_single_timer_event(event: EcaEvent, delta_seconds: float) -> void:
	var context: EcaContext = EcaContext.for_fighter(
		_fighter,
		EcaEvent.EventType.REPEATING_TIMER,
		_battle_id,
		_event_bus,
		_roster_provider,
		null,
		delta_seconds
	)
	context.is_post_battle = _post_battle
	EcaExecutor.execute_single_event(event, context, _on_event_executed)


func _on_contact_occurred(
	target: Fighter,
	contact_point: Vector2,
	contact_normal: Vector2,
	impact_speed: float
) -> void:
	if not _can_dispatch_live():
		return
	var context: EcaContext = EcaContext.for_fighter(
		_fighter,
		EcaEvent.EventType.COLLISION,
		_battle_id,
		_event_bus,
		_roster_provider,
		target
	)
	context.contact_point = contact_point
	context.contact_normal = contact_normal
	context.has_contact_point = true
	context.impact_speed = impact_speed
	context.is_wall_contact = false
	context.is_post_battle = _post_battle
	EcaExecutor.execute_event_type(_events, context, _on_event_executed)


func _on_wall_contact_detected(
	contact_point: Vector2,
	contact_normal: Vector2,
	impact_speed: float
) -> void:
	if not _can_dispatch_live():
		return
	var context: EcaContext = EcaContext.for_fighter(
		_fighter,
		EcaEvent.EventType.WALL_COLLISION,
		_battle_id,
		_event_bus,
		_roster_provider
	)
	context.contact_point = contact_point
	context.contact_normal = contact_normal
	context.has_contact_point = true
	context.impact_speed = impact_speed
	context.is_wall_contact = true
	context.is_post_battle = _post_battle
	EcaExecutor.execute_event_type(_events, context, _on_event_executed)


func _on_damaged(amount: int, _current_health: int, _max_health: int) -> void:
	if not _can_dispatch_live():
		return
	var context: EcaContext = EcaContext.for_fighter(
		_fighter,
		EcaEvent.EventType.DAMAGE_TAKEN,
		_battle_id,
		_event_bus,
		_roster_provider,
		null,
		0.0,
		amount
	)
	context.is_post_battle = _post_battle
	EcaExecutor.execute_event_type(_events, context, _on_event_executed)


func _on_death_snapshot_ready(snapshot: FighterDeathSnapshot) -> void:
	if not _initialized or _death_dispatched or snapshot == null:
		return
	_death_dispatched = true
	_active = false
	var context: EcaContext = EcaContext.for_death_snapshot(snapshot, _event_bus, _roster_provider)
	EcaExecutor.execute_event_type(_events, context, _on_event_executed)
	_disconnect_fighter_signals()


func _on_event_executed(event: EcaEvent) -> void:
	if event == null:
		return
	event_executed.emit(event.event_id, event.get_event_type())
	if _event_bus != null and not _post_battle and event.get_event_type() != EcaEvent.EventType.REPEATING_TIMER:
		_event_bus.eca_rule_executed.emit(
			String(_fighter.name) if is_instance_valid(_fighter) else "",
			event.get_event_label(),
			event.event_id
		)


func _can_dispatch_live() -> bool:
	return (
		_initialized
		and _active
		and not _death_dispatched
		and is_instance_valid(_fighter)
		and _fighter.runtime_state != null
		and _fighter.runtime_state.is_alive
	)


func get_events() -> Array[EcaEvent]:
	return _events.duplicate()


func get_timer_event_count() -> int:
	return _timer_events.size()


func is_initialized() -> bool:
	return _initialized
#endregion
