class_name BattleController
extends Node
## Coordinates a single isolated battle scene: arena, spawning, effects and lifecycle.
## Creates its own BattleEventBus instance so separate battles never share mutable state.

#region Properties
@export var battle_id: String = "battle_1"
@export var auto_start: bool = true
@export var eternal_mode: bool = false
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
@export var side_hud_scene: PackedScene
@export var left_hud_container: Node2D
@export var right_hud_container: Node2D
@export var hud_vertical_spacing: float = 78.0

var event_bus: BattleEventBus
var _spawner: BattleFighterSpawner
var _initialized: bool = false
var _paused: bool = false
var _left_dynamic_huds: Array[FighterSideHud] = []
var _right_dynamic_huds: Array[FighterSideHud] = []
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


func start_eternal_battle() -> bool:
	if not _initialized and not initialize():
		return false
	reset_battle()
	set_paused(false)
	eternal_mode = true
	lifecycle.eternal_mode = true
	if not effect_host.initialize(event_bus, arena.effects_container):
		return false
	if is_instance_valid(sfx_host):
		sfx_host.initialize(event_bus)
	if is_instance_valid(hitstop_host):
		hitstop_host.initialize(event_bus)
	_free_dynamic_huds()
	return lifecycle.start_eternal()


func despawn_live_fighter(fighter_id: String) -> bool:
	if lifecycle == null:
		return false
	var removed: bool = lifecycle.remove_fighter(fighter_id)
	remove_dynamic_hud(fighter_id)
	return removed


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
	_append_dynamic_hud_for_entry(entry)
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
	_free_dynamic_huds()
	if event_bus != null:
		event_bus.clear_all_connections()
	_initialized = false


func _exit_tree() -> void:
	cleanup_battle()
#endregion

#region Fighter Side HUDs
func has_side_huds() -> bool:
	return (
		left_fighter_hud != null
		or right_fighter_hud != null
		or left_hud_container != null
		or right_hud_container != null
	)


func _uses_dynamic_huds() -> bool:
	return side_hud_scene != null and (left_hud_container != null or right_hud_container != null)


func _get_fighter_huds() -> Array[FighterSideHud]:
	var huds: Array[FighterSideHud] = []
	if left_fighter_hud != null:
		huds.append(left_fighter_hud)
	if right_fighter_hud != null:
		huds.append(right_fighter_hud)
	return huds


func preview_fighter_huds() -> void:
	if _uses_dynamic_huds():
		var partitioned: Dictionary = partition_hud_entries(spawn_entries)
		var left_entries: Array[FighterSpawnEntry] = partitioned["left"]
		var right_entries: Array[FighterSpawnEntry] = partitioned["right"]
		_sync_dynamic_hud_side(left_hud_container, _left_dynamic_huds, left_entries, false)
		_sync_dynamic_hud_side(right_hud_container, _right_dynamic_huds, right_entries, false)
		return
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
	if _uses_dynamic_huds():
		var partitioned: Dictionary = partition_hud_entries(spawn_entries)
		var left_entries: Array[FighterSpawnEntry] = partitioned["left"]
		var right_entries: Array[FighterSpawnEntry] = partitioned["right"]
		_sync_dynamic_hud_side(left_hud_container, _left_dynamic_huds, left_entries, true)
		_sync_dynamic_hud_side(right_hud_container, _right_dynamic_huds, right_entries, true)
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


func _sync_dynamic_hud_side(
	container: Node2D,
	hud_list: Array[FighterSideHud],
	entries: Array[FighterSpawnEntry],
	bind_live: bool
) -> void:
	if not is_instance_valid(container):
		return
	var valid_entries: Array[FighterSpawnEntry] = []
	for entry: FighterSpawnEntry in entries:
		if entry != null and entry.profile != null:
			valid_entries.append(entry)

	while hud_list.size() > valid_entries.size():
		var extra: FighterSideHud = hud_list.pop_back() as FighterSideHud
		if is_instance_valid(extra):
			extra.clear_binding()
			if extra.get_parent() == container:
				container.remove_child(extra)
			extra.queue_free()

	while hud_list.size() < valid_entries.size():
		var instance: Node = side_hud_scene.instantiate()
		var hud: FighterSideHud = instance as FighterSideHud
		if hud == null:
			if is_instance_valid(instance):
				instance.queue_free()
			break
		container.add_child(hud)
		hud_list.append(hud)

	var count: int = hud_list.size()
	var icon_on_right: bool = (container == right_hud_container)
	for i: int in range(count):
		var hud: FighterSideHud = hud_list[i]
		var entry: FighterSpawnEntry = valid_entries[i]
		hud.set_icon_on_right(icon_on_right)
		hud.position = Vector2(0.0, compute_hud_slot_y(i, count, hud_vertical_spacing))
		hud.visible = true
		if bind_live and event_bus != null:
			hud.bind_to_battle(event_bus, entry.fighter_id, entry.profile)
		else:
			hud.display_profile(entry.profile, entry.starting_health)


func _append_dynamic_hud_for_entry(entry: FighterSpawnEntry) -> void:
	if not _uses_dynamic_huds() or event_bus == null or entry == null or entry.profile == null:
		return
	var container: Node2D = left_hud_container
	var hud_list: Array[FighterSideHud] = _left_dynamic_huds
	if entry.team_id == "enemy" or (entry.team_id != "player" and _right_dynamic_huds.size() < _left_dynamic_huds.size()):
		container = right_hud_container
		hud_list = _right_dynamic_huds
	if not is_instance_valid(container):
		return
	var icon_on_right: bool = (container == right_hud_container)
	for existing: FighterSideHud in hud_list:
		if is_instance_valid(existing) and existing.get_bound_fighter_id() == entry.fighter_id:
			existing.set_icon_on_right(icon_on_right)
			existing.bind_to_battle(event_bus, entry.fighter_id, entry.profile)
			return
	var instance: Node = side_hud_scene.instantiate()
	var hud: FighterSideHud = instance as FighterSideHud
	if hud == null:
		if is_instance_valid(instance):
			instance.queue_free()
		return
	container.add_child(hud)
	hud_list.append(hud)
	hud.set_icon_on_right(icon_on_right)
	hud.visible = true
	hud.bind_to_battle(event_bus, entry.fighter_id, entry.profile)
	var count: int = hud_list.size()
	for i: int in range(count):
		if is_instance_valid(hud_list[i]):
			hud_list[i].position = Vector2(0.0, compute_hud_slot_y(i, count, hud_vertical_spacing))


func remove_dynamic_hud(fighter_id: String) -> void:
	if fighter_id.is_empty():
		return
	_remove_dynamic_hud_from_list(_left_dynamic_huds, fighter_id)
	_remove_dynamic_hud_from_list(_right_dynamic_huds, fighter_id)


func _remove_dynamic_hud_from_list(hud_list: Array[FighterSideHud], fighter_id: String) -> void:
	var removed_any: bool = false
	for i: int in range(hud_list.size() - 1, -1, -1):
		var hud: FighterSideHud = hud_list[i]
		if not is_instance_valid(hud) or hud.get_bound_fighter_id() == fighter_id:
			if is_instance_valid(hud):
				hud.clear_binding()
				if hud.get_parent() != null:
					hud.get_parent().remove_child(hud)
				hud.queue_free()
			hud_list.remove_at(i)
			removed_any = true
	if removed_any:
		var count: int = hud_list.size()
		for i: int in range(count):
			if is_instance_valid(hud_list[i]):
				hud_list[i].position = Vector2(0.0, compute_hud_slot_y(i, count, hud_vertical_spacing))


static func partition_hud_entries(entries: Array[FighterSpawnEntry]) -> Dictionary:
	var left: Array[FighterSpawnEntry] = []
	var right: Array[FighterSpawnEntry] = []
	var has_teams: bool = false
	for entry: FighterSpawnEntry in entries:
		if entry == null:
			continue
		if entry.team_id == "player":
			has_teams = true
			left.append(entry)
		elif entry.team_id == "enemy":
			has_teams = true
			right.append(entry)
	if not has_teams:
		var idx: int = 0
		for entry: FighterSpawnEntry in entries:
			if entry == null:
				continue
			if idx % 2 == 0:
				left.append(entry)
			else:
				right.append(entry)
			idx += 1
	return {"left": left, "right": right}


const HUD_STACK_TOP_Y: float = -238.0


static func compute_hud_slot_y(
	index: int,
	total_count: int,
	spacing: float = 78.0,
	max_span: float = 480.0,
	start_y: float = HUD_STACK_TOP_Y
) -> float:
	if total_count <= 1:
		return start_y
	var effective_spacing: float = minf(spacing, max_span / maxf(float(total_count - 1), 1.0))
	return start_y + float(index) * effective_spacing


func _resolve_hud_entries() -> Array[FighterSpawnEntry]:
	var partitioned: Dictionary = partition_hud_entries(spawn_entries)
	var left_entries: Array[FighterSpawnEntry] = partitioned["left"]
	var right_entries: Array[FighterSpawnEntry] = partitioned["right"]
	return [
		left_entries[0] if not left_entries.is_empty() else null,
		right_entries[0] if not right_entries.is_empty() else null,
	]


func _clear_fighter_huds() -> void:
	for hud: FighterSideHud in _get_fighter_huds():
		hud.clear_binding()
	for hud: FighterSideHud in _left_dynamic_huds:
		if is_instance_valid(hud):
			hud.clear_binding()
	for hud: FighterSideHud in _right_dynamic_huds:
		if is_instance_valid(hud):
			hud.clear_binding()


func _free_dynamic_huds() -> void:
	for hud: FighterSideHud in _left_dynamic_huds:
		if is_instance_valid(hud):
			hud.clear_binding()
			if hud.get_parent() != null:
				hud.get_parent().remove_child(hud)
			hud.queue_free()
	for hud: FighterSideHud in _right_dynamic_huds:
		if is_instance_valid(hud):
			hud.clear_binding()
			if hud.get_parent() != null:
				hud.get_parent().remove_child(hud)
			hud.queue_free()
	_left_dynamic_huds.clear()
	_right_dynamic_huds.clear()
#endregion
