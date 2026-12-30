class_name FighterCollisionComponent
extends Node
## Handles fighter contact detection, wall contacts, damage, knockback and cooldown signals.
## Supports zero-cooldown fighters, physics contact geometry caching and ECA-routed execution.

#region Types
class ContactInfo extends RefCounted:
	var point: Vector2 = Vector2.ZERO
	var normal: Vector2 = Vector2.RIGHT
	var impact_speed: float = 0.0
	var is_wall: bool = false
#endregion

#region Signals & Properties
signal contact_detected(target: Fighter)
signal contact_occurred(target: Fighter, contact_point: Vector2, contact_normal: Vector2, impact_speed: float)
signal wall_contact_detected(contact_point: Vector2, contact_normal: Vector2, impact_speed: float)
signal impact_squash_requested(collision_normal: Vector2, impact_speed: float)
signal cooldown_started()
signal cooldown_finished()

@export var contact_cooldown_timer: Timer
@export_range(0.0, 1.0, 0.01) var wall_contact_cooldown: float = 0.09

var _fighter: Fighter
var _initialized: bool = false
var _eca_handles_contact: bool = false
var _manual_cooldown_active: bool = false
var _contact_cache: Dictionary[int, ContactInfo] = {}
var _last_wall_contact_msec: int = -1000
var _last_damage_dealt: int = 0
var _last_knockback_applied: float = 0.0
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
	_contact_cache.clear()
	_last_wall_contact_msec = -1000
	_last_damage_dealt = 0
	_last_knockback_applied = 0.0
	if not contact_cooldown_timer.timeout.is_connected(_on_cooldown_timeout):
		contact_cooldown_timer.timeout.connect(_on_cooldown_timeout)
	_initialized = true


func cleanup() -> void:
	if is_instance_valid(contact_cooldown_timer) and contact_cooldown_timer.timeout.is_connected(_on_cooldown_timeout):
		contact_cooldown_timer.timeout.disconnect(_on_cooldown_timeout)
	_fighter = null
	_initialized = false
	_manual_cooldown_active = false
	_contact_cache.clear()
	_last_damage_dealt = 0
	_last_knockback_applied = 0.0


func _exit_tree() -> void:
	cleanup()


func set_eca_handles_contact(enabled: bool) -> void:
	_eca_handles_contact = enabled
#endregion

#region Physics Contact Cache
func record_physics_contact(
	collider_id: int,
	world_point: Vector2,
	world_normal: Vector2,
	impact_speed: float,
	is_wall: bool
) -> void:
	if not _initialized:
		return
	var info := ContactInfo.new()
	info.point = world_point
	info.normal = world_normal.normalized() if not world_normal.is_zero_approx() else Vector2.RIGHT
	info.impact_speed = maxf(impact_speed, 0.0)
	info.is_wall = is_wall
	_contact_cache[collider_id] = info


func get_cached_contact(collider: Object) -> ContactInfo:
	if collider == null:
		return null
	return _contact_cache.get(collider.get_instance_id(), null)
#endregion

#region Collision & Cooldown
func on_body_entered(body: Node2D) -> void:
	if not _initialized or not is_instance_valid(_fighter) or body == null:
		return
	if _is_wall_body(body):
		_handle_wall_body_entered(body)
		return
	if not (body is Fighter):
		return
	var target: Fighter = body as Fighter
	var contact_point: Vector2 = _resolve_fighter_contact_point(target)
	var contact_normal: Vector2 = _resolve_fighter_contact_normal(target)
	var impact_speed: float = _resolve_fighter_impact_speed(target)
	impact_squash_requested.emit(contact_normal, impact_speed)
	if _eca_handles_contact:
		contact_occurred.emit(target, contact_point, contact_normal, impact_speed)
		contact_detected.emit(target)
	else:
		apply_contact_to(target)


func _is_wall_body(body: Node2D) -> bool:
	return body.is_in_group(&"arena_walls") or body is StaticBody2D


func _handle_wall_body_entered(wall_body: Node2D) -> void:
	var now_msec: int = Time.get_ticks_msec()
	var cooldown_msec: int = int(round(maxf(wall_contact_cooldown, 0.0) * 1000.0))
	if cooldown_msec > 0 and (now_msec - _last_wall_contact_msec) < cooldown_msec:
		return
	_last_wall_contact_msec = now_msec

	var info: ContactInfo = get_cached_contact(wall_body)
	var contact_point: Vector2 = _fighter.global_position
	var contact_normal: Vector2 = Vector2.UP
	var impact_speed: float = _fighter.linear_velocity.length()
	if info != null:
		contact_point = info.point
		contact_normal = info.normal
		if info.impact_speed > 0.0:
			impact_speed = info.impact_speed
	elif not _fighter.linear_velocity.is_zero_approx():
		contact_normal = -_fighter.linear_velocity.normalized()
	impact_squash_requested.emit(contact_normal, impact_speed)
	wall_contact_detected.emit(contact_point, contact_normal, impact_speed)


func trigger_wall_contact(contact_point: Vector2, contact_normal: Vector2, impact_speed: float) -> void:
	if not _initialized or not is_instance_valid(_fighter):
		return
	var safe_normal: Vector2 = contact_normal.normalized() if not contact_normal.is_zero_approx() else Vector2.UP
	impact_squash_requested.emit(safe_normal, maxf(impact_speed, 0.0))
	wall_contact_detected.emit(contact_point, safe_normal, maxf(impact_speed, 0.0))


func _resolve_fighter_contact_point(target: Fighter) -> Vector2:
	var info: ContactInfo = get_cached_contact(target)
	if info != null:
		return info.point
	return (_fighter.global_position + target.global_position) * 0.5


func _resolve_fighter_contact_normal(target: Fighter) -> Vector2:
	var info: ContactInfo = get_cached_contact(target)
	if info != null and not info.normal.is_zero_approx():
		return info.normal
	var delta: Vector2 = _fighter.global_position - target.global_position
	if not delta.is_zero_approx():
		return delta.normalized()
	return Vector2.RIGHT.rotated(_fighter.global_rotation)


func _resolve_fighter_impact_speed(target: Fighter) -> float:
	var info: ContactInfo = get_cached_contact(target)
	if info != null and info.impact_speed > 0.0:
		return info.impact_speed
	return (_fighter.linear_velocity - target.linear_velocity).length()


func apply_contact_to(target: Fighter) -> bool:
	return apply_contact_to_with_damage(target) > 0


static func roll_damage(base_damage: int, variance: float, rng: RandomNumberGenerator = null) -> int:
	if base_damage <= 0:
		return 0
	var clamped_variance: float = clampf(variance, 0.0, 0.9)
	if clamped_variance <= 0.0:
		return base_damage
	var factor: float = (
		rng.randf_range(1.0 - clamped_variance, 1.0 + clamped_variance)
		if rng != null
		else randf_range(1.0 - clamped_variance, 1.0 + clamped_variance)
	)
	return maxi(1, int(round(float(base_damage) * factor)))


func apply_contact_to_with_damage(target: Fighter) -> int:
	_last_damage_dealt = 0
	_last_knockback_applied = 0.0
	if not _initialized or not is_instance_valid(_fighter) or _fighter.runtime_state == null or not _fighter.runtime_state.is_alive:
		return 0
	if target == null or target == _fighter or not is_instance_valid(target):
		return 0
	if target.runtime_state == null or not target.runtime_state.is_alive:
		return 0
	if not _fighter.runtime_state.is_enemy_of(target.runtime_state):
		return 0
	if is_on_cooldown():
		return 0

	var rolled_damage: int = roll_damage(
		_fighter.runtime_state.contact_damage,
		_fighter.runtime_state.damage_variance
	)
	var applied_damage: int = target.health_component.take_damage(
		rolled_damage,
		_fighter.runtime_state.fighter_color,
		String(_fighter.name)
	)
	_last_damage_dealt = applied_damage
	if _fighter.runtime_state.contact_knockback > 0.0:
		_last_knockback_applied = _fighter.runtime_state.contact_knockback
		if target.runtime_state.is_alive:
			var direction: Vector2 = target.global_position - _fighter.global_position
			if direction.is_zero_approx():
				direction = Vector2.RIGHT.rotated(_fighter.global_rotation)
			else:
				direction = direction.normalized()
			target.apply_central_impulse(direction * _fighter.runtime_state.contact_knockback)
	start_cooldown()
	return applied_damage


func get_last_damage_dealt() -> int:
	return _last_damage_dealt


func get_last_knockback_applied() -> float:
	return _last_knockback_applied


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
