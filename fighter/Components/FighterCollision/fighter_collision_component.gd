class_name FighterCollisionComponent
extends Node
## Handles fighter contact detection, damage, knockback and attack cooldown state signals.
## Supports zero-cooldown fighters and ECA-routed contact execution without double hits.

#region Signals & Properties
signal contact_detected(target: Fighter)
signal cooldown_started()
signal cooldown_finished()

@export var contact_cooldown_timer: Timer

var _fighter: Fighter
var _initialized: bool = false
var _eca_handles_contact: bool = false
var _manual_cooldown_active: bool = false
#endregion

#region Initialization & Cleanup
func initialize(fighter: Fighter) -> bool:
	cleanup()
	if not _validate_dependencies(fighter):
		return false
	initialize_properties(fighter)
	return true


func _validate_dependencies(fighter: Fighter) -> bool:
	return (
		RequiredDependency.validate(fighter, "FighterCollisionComponent", "fighter")
		and RequiredDependency.validate(contact_cooldown_timer, "FighterCollisionComponent", "contact_cooldown_timer")
	)


func initialize_properties(fighter: Fighter) -> void:
	_fighter = fighter
	_manual_cooldown_active = false
	if not contact_cooldown_timer.timeout.is_connected(_on_cooldown_timeout):
		contact_cooldown_timer.timeout.connect(_on_cooldown_timeout)
	_initialized = true


func cleanup() -> void:
	if is_instance_valid(contact_cooldown_timer) and contact_cooldown_timer.timeout.is_connected(_on_cooldown_timeout):
		contact_cooldown_timer.timeout.disconnect(_on_cooldown_timeout)
	_fighter = null
	_initialized = false
	_manual_cooldown_active = false


func _exit_tree() -> void:
	cleanup()


func set_eca_handles_contact(enabled: bool) -> void:
	_eca_handles_contact = enabled
#endregion

#region Collision & Cooldown
func on_body_entered(body: Node2D) -> void:
	if not _initialized or not is_instance_valid(_fighter):
		return
	if not (body is Fighter):
		return
	var target: Fighter = body as Fighter
	if _eca_handles_contact:
		contact_detected.emit(target)
	else:
		apply_contact_to(target)


func apply_contact_to(target: Fighter) -> bool:
	if not _initialized or not is_instance_valid(_fighter) or _fighter.runtime_state == null or not _fighter.runtime_state.is_alive:
		return false
	if target == null or target == _fighter or not is_instance_valid(target):
		return false
	if target.runtime_state == null or not target.runtime_state.is_alive:
		return false
	if is_on_cooldown():
		return false

	target.health_component.take_damage(_fighter.runtime_state.contact_damage)
	if target.runtime_state.is_alive and _fighter.runtime_state.contact_knockback > 0.0:
		var direction: Vector2 = target.global_position - _fighter.global_position
		if direction.is_zero_approx():
			direction = Vector2.RIGHT.rotated(_fighter.global_rotation)
		else:
			direction = direction.normalized()
		target.apply_central_impulse(direction * _fighter.runtime_state.contact_knockback)
	start_cooldown()
	return true


func has_cooldown() -> bool:
	return is_instance_valid(_fighter) and _fighter.runtime_state != null and _fighter.runtime_state.contact_cooldown > 0.0


func is_on_cooldown() -> bool:
	if not has_cooldown():
		return false
	if _manual_cooldown_active:
		return true
	return is_instance_valid(contact_cooldown_timer) and not contact_cooldown_timer.is_stopped()


func start_cooldown() -> void:
	if not has_cooldown():
		return
	if is_instance_valid(contact_cooldown_timer):
		contact_cooldown_timer.wait_time = maxf(_fighter.runtime_state.contact_cooldown, 0.001)
		if contact_cooldown_timer.is_inside_tree():
			_manual_cooldown_active = false
			contact_cooldown_timer.start()
		else:
			_manual_cooldown_active = true
	else:
		_manual_cooldown_active = true
	cooldown_started.emit()


func finish_cooldown() -> void:
	var was_active: bool = _manual_cooldown_active or (is_instance_valid(contact_cooldown_timer) and not contact_cooldown_timer.is_stopped())
	_manual_cooldown_active = false
	if is_instance_valid(contact_cooldown_timer) and not contact_cooldown_timer.is_stopped():
		contact_cooldown_timer.stop()
	if was_active:
		cooldown_finished.emit()


func _on_cooldown_timeout() -> void:
	_manual_cooldown_active = false
	cooldown_finished.emit()
#endregion
