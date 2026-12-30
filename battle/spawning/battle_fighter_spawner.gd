class_name BattleFighterSpawner
extends RefCounted
## Instantiates fighters from FighterSpawnEntry configurations into a container.
## Validates entries before adding nodes and keeps spawn transform data isolated.

#region Properties
var _fighter_scene: PackedScene
var _container: Node2D
var _battle_id: String = ""
#endregion

#region Initialization
func initialize(fighter_scene: PackedScene, container: Node2D, battle_id: String = "") -> bool:
	if not RequiredDependency.validate(fighter_scene, "BattleFighterSpawner", "fighter_scene"):
		return false
	if not RequiredDependency.validate(container, "BattleFighterSpawner", "container"):
		return false
	_fighter_scene = fighter_scene
	_container = container
	_battle_id = battle_id
	return true
#endregion

#region Spawning
func spawn_all(entries: Array[FighterSpawnEntry]) -> Dictionary[String, Fighter]:
	var spawned: Dictionary[String, Fighter] = {}
	if _fighter_scene == null or not is_instance_valid(_container):
		ProjectLog.error("BattleFighterSpawner", "spawn_all called before initialize")
		return spawned

	for entry: FighterSpawnEntry in entries:
		var fighter: Fighter = spawn_one(entry)
		if fighter != null:
			spawned[entry.fighter_id] = fighter
	return spawned


func spawn_one(entry: FighterSpawnEntry) -> Fighter:
	if entry == null:
		ProjectLog.error("BattleFighterSpawner", "Cannot spawn from a null FighterSpawnEntry")
		return null
	var errors: PackedStringArray = entry.validate()
	if not errors.is_empty():
		ProjectLog.error("BattleFighterSpawner", "Invalid spawn entry '%s': %s" % [entry.fighter_id, "; ".join(errors)])
		return null

	var fighter := _fighter_scene.instantiate() as Fighter
	if fighter == null:
		ProjectLog.error("BattleFighterSpawner", "PackedScene did not instantiate a Fighter")
		return null

	fighter.name = entry.fighter_id
	fighter.battle_id = _battle_id
	fighter.profile = entry.profile
	fighter.min_speed_floor = 140.0
	fighter.initial_team_id = entry.team_id
	fighter.initial_health = entry.starting_health
	fighter.initial_speed_multiplier = entry.speed_multiplier
	fighter.position = entry.spawn_position
	fighter.rotation = entry.spawn_rotation
	fighter.linear_velocity = entry.initial_velocity
	_container.add_child(fighter)
	return fighter
#endregion
