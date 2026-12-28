class_name FighterCollisionComponent
extends Node
## Handles collision, applying damage and knockback

#region Properties
@export var contact_cooldown_timer: Timer

var _fighter: Fighter
var _initialized: bool = false
#endregion

#region Initialization
func initialize(fighter: Fighter) -> bool:
	if not _validate_dependencies(fighter):
		return false
	initialize_properties(fighter)
	return true

func _validate_dependencies(fighter: Fighter) -> bool:
	return (
		RequiredDependency.validate(fighter, "FighterCollisionComponent", "fighter")
		and RequiredDependency.validate(contact_cooldown_timer, "FighterCollisionComponent", "contact_cooldown_timer")
	)

func initialize_properties(fighter: Fighter):
	_fighter = fighter
	_initialized = true
#endregion

#region Collision
func on_body_entered(body: Node2D) -> void:
	if not _initialized or not is_instance_valid(_fighter):
		return
	if body is Fighter:
		apply_contact_to(body as Fighter)


func apply_contact_to(target: Fighter) -> void:
	if not _initialized or not is_instance_valid(_fighter) or not _fighter.runtime_state.is_alive:
		return
	if target == null or target == _fighter or not is_instance_valid(target):
		return
	if target.runtime_state == null or not target.runtime_state.is_alive:
		return
	if not contact_cooldown_timer.is_stopped():
		return

	target.health_component.take_damage(_fighter.runtime_state.contact_damage)
	if target.runtime_state.is_alive and _fighter.runtime_state.contact_knockback > 0.0:
		var direction: Vector2 = target.global_position - _fighter.global_position
		if direction.is_zero_approx():
			direction = Vector2.RIGHT.rotated(_fighter.global_rotation)
		else:
			direction = direction.normalized()
		target.apply_central_impulse(direction * _fighter.runtime_state.contact_knockback)
	contact_cooldown_timer.start()
#endregion
