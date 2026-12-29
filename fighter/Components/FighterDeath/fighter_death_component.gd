class_name FighterDeathComponent
extends Node
## Handles fighter death shutdown, surviving snapshot emission and queued deletion.

#region Properties
signal death_snapshot_ready(snapshot: FighterDeathSnapshot)
signal fighter_died(fighter: Fighter)

var _fighter: Fighter
var _initialized: bool = false
var _death_processed: bool = false
var _battle_id: String = ""
#endregion

#region Initialization
func initialize(fighter: Fighter, battle_id: String = "") -> bool:
	if not _validate_dependencies(fighter):
		return false
	_initialize_properties(fighter, battle_id)
	return true

func _validate_dependencies(fighter: Fighter) -> bool:
	return RequiredDependency.validate(fighter, "FighterDeathComponent", "fighter")

func _initialize_properties(fighter: Fighter, battle_id: String) -> void:
	_fighter = fighter
	_battle_id = battle_id
	_death_processed = false
	_initialized = true
#endregion

#region Death
func on_health_component_died() -> void:
	if not _initialized or _death_processed or not is_instance_valid(_fighter):
		return
	_death_processed = true
	_fighter.collision_layer = 0
	_fighter.collision_mask = 0
	_fighter.set_deferred("freeze", true)

	var snapshot: FighterDeathSnapshot = FighterDeathSnapshot.create_from_fighter(_fighter, _battle_id, _fighter.name)
	if snapshot != null:
		death_snapshot_ready.emit(snapshot)
	fighter_died.emit(_fighter)
	_fighter.queue_free()
#endregion
