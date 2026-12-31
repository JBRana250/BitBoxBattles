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
@export var sfx_host: BattleSfxHost
@export var hitstop_host: BattleHitstopHost
@export var lifecycle: BattleLifecycle
@export var left_fighter_hud: FighterSideHud
@export var right_fighter_hud: FighterSideHud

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
	if is_instance_valid(sfx_host):
		sfx_host.initialize(event_bus)
	if is_instance_valid(hitstop_host):
		hitstop_host.initialize(event_bus)

	_preview_fighter_huds()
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
	if is_instance_valid(sfx_host):
		sfx_host.initialize(event_bus)
	if is_instance_valid(hitstop_host):
		hitstop_host.initialize(event_bus)

	var spawned: Dictionary[String, Fighter] = _spawner.spawn_all(spawn_entries)
	if spawned.is_empty():
		ProjectLog.error("BattleController", "No fighters spawned for battle '%s'" % battle_id)
		return false
	_bind_fighter_huds()
	return lifecycle.start(spawned)


func hot_drop_fighter(entry: FighterSpawnEntry) -> Fighter:
	if not _initialized or lifecycle == null or _spawner == null:
		return null
	if lifecycle.get_state() != BattleLifecycle.State.RUNNING:
		return null
	if entry == null:
		return null
	var fighter: Fighter = _spawner.spawn_one(entry)
	if fighter == null:
		return null
	if not lifecycle.register_hot_drop_fighter(entry.fighter_id, fighter):
		if is_instance_valid(fighter):
			if fighter.get_parent() != null:
				fighter.get_parent().remove_child(fighter)
			fighter.queue_free()
		return null
	return fighter


func is_running() -> bool:
	return lifecycle != null and lifecycle.get_state() == BattleLifecycle.State.RUNNING


func get_active_fighter(fighter_id: String) -> Fighter:
	if lifecycle == null:
		return null
	return lifecycle.get_active_fighter(fighter_id)


func set_paused(paused: bool) -> void:
	_paused = paused
	if paused and is_instance_valid(hitstop_host):
		hitstop_host.cancel_hitstop()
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
	_clear_fighter_huds()
	if lifecycle != null:
		lifecycle.cleanup()
	if effect_host != null:
		effect_host.cleanup()
	if is_instance_valid(sfx_host):
		sfx_host.cleanup()
	if is_instance_valid(hitstop_host):
		hitstop_host.cleanup()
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

#region Fighter Side HUDs
func has_side_huds() -> bool:
	return left_fighter_hud != null or right_fighter_hud != null


func _get_fighter_huds() -> Array[FighterSideHud]:
	var huds: Array[FighterSideHud] = []
	if left_fighter_hud != null:
		huds.append(left_fighter_hud)
	if right_fighter_hud != null:
		huds.append(right_fighter_hud)
	return huds


func preview_fighter_huds() -> void:
	var huds: Array[FighterSideHud] = _get_fighter_huds()
	var entries: Array[FighterSpawnEntry] = _resolve_hud_entries()
	for i: int in range(huds.size()):
		var hud: FighterSideHud = huds[i]
		var entry: FighterSpawnEntry = entries[i] if i < entries.size() else null
		if entry != null and entry.profile != null:
			hud.visible = true
			hud.display_profile(entry.profile)
		else:
			hud.clear_binding()
			hud.visible = false


func _preview_fighter_huds() -> void:
	preview_fighter_huds()


func _bind_fighter_huds() -> void:
	if event_bus == null:
		return
	var huds: Array[FighterSideHud] = _get_fighter_huds()
	var entries: Array[FighterSpawnEntry] = _resolve_hud_entries()
	for i: int in range(huds.size()):
		var hud: FighterSideHud = huds[i]
		var entry: FighterSpawnEntry = entries[i] if i < entries.size() else null
		if entry != null and entry.profile != null:
			hud.visible = true
			hud.bind_to_battle(event_bus, entry.fighter_id, entry.profile)
		else:
			hud.clear_binding()
			hud.visible = false


func _resolve_hud_entries() -> Array[FighterSpawnEntry]:
	var left_entry: FighterSpawnEntry = null
	var right_entry: FighterSpawnEntry = null
	var has_teams: bool = false
	for entry: FighterSpawnEntry in spawn_entries:
		if entry == null:
			continue
		if entry.team_id == "player":
			has_teams = true
			if left_entry == null:
				left_entry = entry
		elif entry.team_id == "enemy":
			has_teams = true
			if right_entry == null:
				right_entry = entry
	if has_teams:
		return [left_entry, right_entry]
	return [
		spawn_entries[0] if spawn_entries.size() > 0 else null,
		spawn_entries[1] if spawn_entries.size() > 1 else null,
	]


func _clear_fighter_huds() -> void:
	for hud: FighterSideHud in _get_fighter_huds():
		hud.clear_binding()
#endregion
