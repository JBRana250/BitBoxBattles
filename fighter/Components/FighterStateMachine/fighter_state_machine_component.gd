class_name FighterStateMachineComponent
extends Node
## Tracks whether a fighter is ACTIVE (contact damage ready) or INACTIVE (on cooldown).
## Subscribes to FighterCollisionComponent cooldown signals with explicit teardown.

#region Types
enum State {
	ACTIVE = 0,
	INACTIVE = 1,
}
#endregion

#region Signals & Properties
signal state_changed(new_state: State, previous_state: State)

var _collision_component: FighterCollisionComponent
var _state: State = State.ACTIVE
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func initialize(collision_component: FighterCollisionComponent) -> bool:
	cleanup()
	if not RequiredDependency.validate(collision_component, "FighterStateMachineComponent", "collision_component"):
		return false

	_collision_component = collision_component
	_collision_component.cooldown_started.connect(_on_cooldown_started)
	_collision_component.cooldown_finished.connect(_on_cooldown_finished)
	_state = State.INACTIVE if _collision_component.is_on_cooldown() else State.ACTIVE
	_initialized = true
	return true


func cleanup() -> void:
	if is_instance_valid(_collision_component):
		if _collision_component.cooldown_started.is_connected(_on_cooldown_started):
			_collision_component.cooldown_started.disconnect(_on_cooldown_started)
		if _collision_component.cooldown_finished.is_connected(_on_cooldown_finished):
			_collision_component.cooldown_finished.disconnect(_on_cooldown_finished)
	_collision_component = null
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region State Transitions & Queries
func _on_cooldown_started() -> void:
	_transition_to(State.INACTIVE)


func _on_cooldown_finished() -> void:
	_transition_to(State.ACTIVE)


func _transition_to(new_state: State) -> void:
	if _state == new_state:
		return
	var previous_state: State = _state
	_state = new_state
	state_changed.emit(_state, previous_state)


func get_state() -> State:
	return _state


func is_active() -> bool:
	return _state == State.ACTIVE


func is_inactive() -> bool:
	return _state == State.INACTIVE


func is_initialized() -> bool:
	return _initialized


static func state_to_string(state: State) -> String:
	return "ACTIVE" if state == State.ACTIVE else "INACTIVE"
#endregion
