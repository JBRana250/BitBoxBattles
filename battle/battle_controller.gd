class_name BattleController
extends Node
## Coordinates a single isolated battle scene: arena, spawning, effects and lifecycle.
## Creates its own BattleEventBus instance so separate battles never share mutable state.

#region Properties
@export var battle_id: String = "battle_1"
@export var auto_start: bool = true
@export var fighter_scene: PackedScene
@export var spawn_entries: Array[FighterSpawnEntry] = []

@export_group("Scene References")
@export var arena: BattleArena
@export var effect_host: BattleEffectHost
@export var lifecycle: BattleLifecycle

var event_bus: BattleEventBus
var _spawner: BattleFighterSpawner
var _initialized: bool = false
var _paused: bool = false
#endregion

#region Initialization
func _ready() -> void:
	if not initialize():
		return
	if auto_start:
		start_battle()


func initialize() -> bool:
	if _initialized:
		return true
	if not _validate_dependencies():
		return false
	if not arena.initialize():
		return false

	event_bus = BattleEventBus.create_for_battle(battle_id)
	_spawner = BattleFighterSpawner.new()
	if not _spawner.initialize(fighter_scene, arena.fighters_container, battle_id):
		return false
	if not lifecycle.initialize(battle_id, event_bus):
		return false
	if not effect_host.initialize(event_bus, arena.effects_container):
		return false

	_initialized = true
	return true


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(fighter_scene, "BattleController", "fighter_scene")
		and RequiredDependency.validate(arena, "BattleController", "arena")
		and RequiredDependency.validate(effect_host, "BattleController", "effect_host")
		and RequiredDependency.validate(lifecycle, "BattleController", "lifecycle")
	)
#endregion

#region Commands
func start_battle() -> bool:
	if not _initialized and not initialize():
		return false

	# Reset any previous run cleanly before spawning fresh fighter instances.
	reset_battle()
	set_paused(false)
	if not effect_host.initialize(event_bus, arena.effects_container):
		return false

	var spawned: Dictionary[String, Fighter] = _spawner.spawn_all(spawn_entries)
	if spawned.is_empty():
		ProjectLog.error("BattleController", "No fighters spawned for battle '%s'" % battle_id)
		return false
	return lifecycle.start(spawned)


func set_paused(paused: bool) -> void:
	_paused = paused
	if lifecycle != null:
		lifecycle.set_paused(paused)
	if arena != null and is_instance_valid(arena.fighters_container):
		arena.fighters_container.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func is_paused() -> bool:
	return _paused


func trigger_ko_test() -> bool:
	if lifecycle == null:
		return false
	return lifecycle.trigger_ko_test()


func reset_battle() -> void:
	set_paused(false)
	if lifecycle != null:
		lifecycle.cleanup()
	if effect_host != null:
		effect_host.cleanup()
	if arena != null:
		arena.clear_containers()


func cleanup_battle() -> void:
	reset_battle()
	if event_bus != null:
		event_bus.clear_all_connections()
	_initialized = false


func _exit_tree() -> void:
	cleanup_battle()
#endregion
