class_name BattleLifecycle
extends Node
## Manages a single battle's state machine, death ordering and victory evaluation.
## Tracks per-fighter subscriptions explicitly so reset and cleanup never leak state.

#region State Types
enum State {
	IDLE,
	RUNNING,
	ENDED,
	CLEANED_UP,
}
#endregion

#region Properties
var _battle_id: String = ""
var _event_bus: BattleEventBus
var _state: State = State.IDLE
var _elapsed_seconds: float = 0.0
var _run_count: int = 0
var _paused: bool = false
var _active_fighters: Dictionary[String, Fighter] = {}
var _eliminated_snapshots: Array[FighterDeathSnapshot] = []
var _health_listeners: Dictionary[String, Callable] = {}
var _damage_listeners: Dictionary[String, Callable] = {}
var _death_listeners: Dictionary[String, Callable] = {}
var _last_result: BattleResult
var eternal_mode: bool = false
#endregion

#region Initialization
func initialize(battle_id: String, event_bus: BattleEventBus) -> bool:
	if not RequiredDependency.validate(event_bus, "BattleLifecycle", "event_bus"):
		return false
	if battle_id.strip_edges().is_empty():
		ProjectLog.error("BattleLifecycle", "battle_id must not be empty")
		return false

	_battle_id = battle_id
	_event_bus = event_bus
	_state = State.IDLE
	_elapsed_seconds = 0.0
	_paused = false
	_last_result = null
	return true
#endregion

#region Battle Progression
func start(spawned_fighters: Dictionary[String, Fighter]) -> bool:
	if _event_bus == null:
		ProjectLog.error("BattleLifecycle", "start called before initialize")
		return false
	if _state == State.RUNNING:
		ProjectLog.warning("BattleLifecycle", "Battle '%s' is already running" % _battle_id)
		return false
	if spawned_fighters.is_empty():
		ProjectLog.error("BattleLifecycle", "Cannot start battle '%s' with no fighters" % _battle_id)
		return false

	_disconnect_all_fighters()
	_active_fighters.clear()
	_eliminated_snapshots.clear()
	_elapsed_seconds = 0.0
	_paused = false
	_run_count += 1
	_last_result = null
	_state = State.RUNNING

	var roster_provider: Callable = Callable(self, "get_alive_enemies_for")
	for fighter_id: String in spawned_fighters.keys():
		var fighter: Fighter = spawned_fighters[fighter_id]
		if not is_instance_valid(fighter):
			continue
		_active_fighters[fighter_id] = fighter
		fighter.set_battle_services(_event_bus, roster_provider)
		_connect_fighter(fighter_id, fighter)
		var display_name: String = fighter_id
		if fighter.runtime_state != null:
			display_name = fighter.runtime_state.display_name
		_event_bus.fighter_spawned.emit(fighter_id, display_name, fighter)

	_event_bus.battle_started.emit(_battle_id, _active_fighters.size())
	for fighter_id: String in _active_fighters.keys():
		var fighter: Fighter = _active_fighters[fighter_id]
		if is_instance_valid(fighter) and is_instance_valid(fighter.eca_runner_component):
			fighter.eca_runner_component.trigger_battle_start()
	return true


func start_eternal() -> bool:
	if _event_bus == null:
		ProjectLog.error("BattleLifecycle", "start_eternal called before initialize")
		return false
	if _state == State.RUNNING:
		return true

	_disconnect_all_fighters()
	_active_fighters.clear()
	_eliminated_snapshots.clear()
	_elapsed_seconds = 0.0
	_paused = false
	_run_count += 1
	_last_result = null
	eternal_mode = true
	_state = State.RUNNING
	_event_bus.battle_started.emit(_battle_id, 0)
	return true


func remove_fighter(fighter_id: String) -> bool:
	if not _active_fighters.has(fighter_id):
		return false
	var fighter: Fighter = _active_fighters[fighter_id]
	_disconnect_fighter(fighter_id)
	_active_fighters.erase(fighter_id)
	if is_instance_valid(fighter):
		if fighter.get_parent() != null:
			fighter.get_parent().remove_child(fighter)
		fighter.queue_free()
	return true


func register_hot_drop_fighter(fighter_id: String, fighter: Fighter) -> bool:
	if _state != State.RUNNING or _event_bus == null:
		ProjectLog.warning("BattleLifecycle", "Cannot hot-drop '%s': battle '%s' is not running" % [fighter_id, _battle_id])
		return false
	if fighter_id.strip_edges().is_empty() or not is_instance_valid(fighter):
		return false
	if _active_fighters.has(fighter_id):
		ProjectLog.warning("BattleLifecycle", "Duplicate hot-drop fighter_id '%s' blocked in battle '%s'" % [fighter_id, _battle_id])
		return false

	var roster_provider: Callable = Callable(self, "get_alive_enemies_for")
	_active_fighters[fighter_id] = fighter
	fighter.set_battle_services(_event_bus, roster_provider)
	_connect_fighter(fighter_id, fighter)
	var display_name: String = fighter_id
	if fighter.runtime_state != null:
		display_name = fighter.runtime_state.display_name
	_event_bus.fighter_spawned.emit(fighter_id, display_name, fighter)
	if is_instance_valid(fighter.eca_runner_component):
		fighter.eca_runner_component.trigger_battle_start()
	return true


func set_paused(paused: bool) -> void:
	_paused = paused


func _process(delta: float) -> void:
	if _state == State.RUNNING and not _paused:
		_elapsed_seconds += delta


func _connect_fighter(fighter_id: String, fighter: Fighter) -> void:
	if fighter.health_component != null:
		var health_cb: Callable = _on_fighter_health_changed.bind(fighter_id)
		fighter.health_component.health_changed.connect(health_cb)
		_health_listeners[fighter_id] = health_cb

		var damage_cb: Callable = _on_fighter_damaged.bind(fighter_id)
		fighter.health_component.damaged.connect(damage_cb)
		_damage_listeners[fighter_id] = damage_cb

	if fighter.death_component != null:
		var death_cb: Callable = _on_fighter_death_snapshot_ready.bind(fighter_id)
		fighter.death_component.death_snapshot_ready.connect(death_cb)
		_death_listeners[fighter_id] = death_cb
#endregion

#region Death Ordering & Outcome
func _on_fighter_health_changed(current_health: int, max_health: int, fighter_id: String) -> void:
	if _event_bus != null and _state == State.RUNNING:
		_event_bus.fighter_health_changed.emit(fighter_id, current_health, max_health)


func _on_fighter_damaged(damage: int, current_health: int, max_health: int, fighter_id: String) -> void:
	if _event_bus != null and _state == State.RUNNING:
		_event_bus.fighter_damaged.emit(fighter_id, current_health, max_health, damage)


func _on_fighter_death_snapshot_ready(snapshot: FighterDeathSnapshot, fighter_id: String) -> void:
	if _state != State.RUNNING or snapshot == null:
		return
	register_death_snapshot(snapshot, fighter_id)


func trigger_ko_test() -> bool:
	if _state != State.RUNNING or _active_fighters.is_empty():
		return false
	var keys: Array[String] = _active_fighters.keys()
	var target_id: String = keys[keys.size() - 1]
	var victim: Fighter = _active_fighters[target_id]
	if not is_instance_valid(victim) or victim.health_component == null or victim.runtime_state == null:
		return false
	victim.health_component.take_damage(victim.runtime_state.max_health)
	return true


func register_death_snapshot(snapshot: FighterDeathSnapshot, fighter_id: String) -> void:
	if _state != State.RUNNING or snapshot == null:
		return
	if not _active_fighters.has(fighter_id):
		return

	_disconnect_fighter(fighter_id)
	_active_fighters.erase(fighter_id)
	_eliminated_snapshots.append(snapshot)

	# 1. Emit battle-scoped death snapshot BEFORE outcome evaluation so post-death handlers run first.
	_event_bus.fighter_died.emit(snapshot)
	# 2. Evaluate terminal condition from surviving roster only.
	_evaluate_outcome()


func _evaluate_outcome() -> void:
	if eternal_mode or _state != State.RUNNING:
		return

	var surviving_ids := PackedStringArray()
	var uses_teams: bool = true
	var surviving_teams: Dictionary[String, bool] = {}
	for fighter_id: String in _active_fighters.keys():
		surviving_ids.append(fighter_id)
		var fighter: Fighter = _active_fighters[fighter_id]
		var team: String = fighter.runtime_state.team_id if is_instance_valid(fighter) and fighter.runtime_state != null else ""
		if team.is_empty():
			uses_teams = false
		else:
			surviving_teams[team] = true

	if uses_teams and not surviving_ids.is_empty():
		if surviving_teams.size() > 1:
			return
	elif surviving_ids.size() > 1:
		return

	_state = State.ENDED
	if uses_teams and surviving_teams.size() == 1:
		var winning_team: String = String(surviving_teams.keys()[0])
		var rep_id: String = surviving_ids[0]
		var rep_fighter: Fighter = _active_fighters[rep_id]
		var rep_name: String = rep_id
		if is_instance_valid(rep_fighter) and rep_fighter.runtime_state != null:
			rep_name = rep_fighter.runtime_state.display_name
		if surviving_ids.size() > 1:
			rep_name = winning_team.capitalize()
		_last_result = BattleResult.create(
			_battle_id,
			BattleResult.Outcome.VICTORY,
			surviving_ids,
			_eliminated_snapshots,
			_elapsed_seconds,
			rep_id,
			rep_name
		)
	elif surviving_ids.size() == 1:
		var winner_id: String = surviving_ids[0]
		var winner: Fighter = _active_fighters[winner_id]
		var winner_name: String = winner_id
		if is_instance_valid(winner) and winner.runtime_state != null:
			winner_name = winner.runtime_state.display_name
		_last_result = BattleResult.create(
			_battle_id,
			BattleResult.Outcome.VICTORY,
			surviving_ids,
			_eliminated_snapshots,
			_elapsed_seconds,
			winner_id,
			winner_name
		)
	else:
		_last_result = BattleResult.create(
			_battle_id,
			BattleResult.Outcome.DRAW,
			surviving_ids,
			_eliminated_snapshots,
			_elapsed_seconds
		)
	_set_active_runners_post_battle(true)
	_event_bus.battle_ended.emit(_last_result)
#endregion

#region Cleanup & Queries
func cleanup() -> void:
	_disconnect_all_fighters()
	_active_fighters.clear()
	_eliminated_snapshots.clear()
	_paused = false
	_state = State.CLEANED_UP
	if _event_bus != null:
		_event_bus.battle_cleaned_up.emit(_battle_id)


func _disconnect_fighter(fighter_id: String) -> void:
	var fighter: Fighter = _active_fighters.get(fighter_id, null)
	if is_instance_valid(fighter):
		fighter.cleanup_battle_services()
		if is_instance_valid(fighter.eca_runner_component):
			fighter.eca_runner_component.set_active(false)
		if _health_listeners.has(fighter_id) and fighter.health_component != null:
			var health_cb: Callable = _health_listeners[fighter_id]
			if fighter.health_component.health_changed.is_connected(health_cb):
				fighter.health_component.health_changed.disconnect(health_cb)
		if _damage_listeners.has(fighter_id) and fighter.health_component != null:
			var damage_cb: Callable = _damage_listeners[fighter_id]
			if fighter.health_component.damaged.is_connected(damage_cb):
				fighter.health_component.damaged.disconnect(damage_cb)
		if _death_listeners.has(fighter_id) and fighter.death_component != null:
			var death_cb: Callable = _death_listeners[fighter_id]
			if fighter.death_component.death_snapshot_ready.is_connected(death_cb):
				fighter.death_component.death_snapshot_ready.disconnect(death_cb)
	_health_listeners.erase(fighter_id)
	_damage_listeners.erase(fighter_id)
	_death_listeners.erase(fighter_id)


func _disconnect_all_fighters() -> void:
	for fighter_id: String in _active_fighters.keys():
		_disconnect_fighter(fighter_id)
	_health_listeners.clear()
	_damage_listeners.clear()
	_death_listeners.clear()


func _set_active_runners_post_battle(enabled: bool) -> void:
	for fighter_id: String in _active_fighters.keys():
		var fighter: Fighter = _active_fighters[fighter_id]
		if is_instance_valid(fighter) and is_instance_valid(fighter.eca_runner_component):
			fighter.eca_runner_component.set_post_battle(enabled)
			fighter.eca_runner_component.set_active(true)


func get_alive_enemies_for(requesting_fighter: Fighter) -> Array[Fighter]:
	var enemies: Array[Fighter] = []
	var requester_state: FighterRuntimeState = requesting_fighter.runtime_state if is_instance_valid(requesting_fighter) else null
	for fighter_id: String in _active_fighters.keys():
		var candidate: Fighter = _active_fighters[fighter_id]
		if candidate == requesting_fighter or not is_instance_valid(candidate):
			continue
		if candidate.runtime_state == null or not candidate.runtime_state.is_alive:
			continue
		if requester_state != null and not requester_state.is_enemy_of(candidate.runtime_state):
			continue
		enemies.append(candidate)
	return enemies


func get_active_fighter(fighter_id: String) -> Fighter:
	var fighter: Fighter = _active_fighters.get(fighter_id, null)
	return fighter if is_instance_valid(fighter) else null


func get_active_fighter_ids() -> Array[String]:
	var ids: Array[String] = []
	for fighter_id: String in _active_fighters.keys():
		ids.append(fighter_id)
	return ids


func get_state() -> State:
	return _state


func get_state_label() -> String:
	match _state:
		State.IDLE:
			return "IDLE"
		State.RUNNING:
			return "RUNNING"
		State.ENDED:
			return "ENDED"
		State.CLEANED_UP:
			return "CLEANED_UP"
	return "UNKNOWN"


func get_run_count() -> int:
	return _run_count


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


func get_active_fighter_count() -> int:
	return _active_fighters.size()


func get_last_result() -> BattleResult:
	return _last_result
#endregion
