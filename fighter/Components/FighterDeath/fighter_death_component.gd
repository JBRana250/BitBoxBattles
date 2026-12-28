class_name FighterDeathComponent
extends Node
## Handles death and basic on death effects

#region Properties
signal fighter_died(fighter: Fighter)

var _fighter: Fighter
var _initialized: bool = false
#endregion

#region Initialization
func initialize(fighter: Fighter) -> bool:
	if not _validate_dependencies(fighter):
		return false
	_initialize_properties(fighter)
	return true

func _validate_dependencies(fighter: Fighter) -> bool:
	return RequiredDependency.validate(fighter, "FighterDeathComponent", "fighter")

func _initialize_properties(fighter: Fighter):
	_fighter = fighter
	_initialized = true
#endregion

#region Death
func on_health_component_died() -> void:
	if not _initialized or not is_instance_valid(_fighter):
		return
	_fighter.collision_layer = 0
	_fighter.collision_mask = 0
	_fighter.set_deferred("freeze", true)
	fighter_died.emit(_fighter)
	_fighter.queue_free()
#endregion
