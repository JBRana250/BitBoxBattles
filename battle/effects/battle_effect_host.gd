class_name BattleEffectHost
extends Node2D
## Owns post-death and transient impact effects inside the battle arena so they survive fighter deletion.
## Subscribes to a battle-scoped BattleEventBus and cleans up deterministically.

#region Properties
@export var pulse_effect_scene: PackedScene
@export var hit_spark_effect_scene: PackedScene
@export var wall_dust_effect_scene: PackedScene

var _event_bus: BattleEventBus
var _effects_container: Node2D
var _active_effects: Array[PostDeathPulseEffect] = []
var _active_sparks: Array[HitSparkEffect] = []
var _active_dust: Array[WallDustEffect] = []
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func initialize(event_bus: BattleEventBus, effects_container: Node2D) -> bool:
	if _initialized:
		cleanup()
	if not RequiredDependency.validate(pulse_effect_scene, "BattleEffectHost", "pulse_effect_scene"):
		return false
	if not RequiredDependency.validate(event_bus, "BattleEffectHost", "event_bus"):
		return false
	if not RequiredDependency.validate(effects_container, "BattleEffectHost", "effects_container"):
		return false

	_event_bus = event_bus
	_effects_container = effects_container
	_event_bus.fighter_died.connect(_on_fighter_died)
	_event_bus.hit_spark_requested.connect(_on_hit_spark_requested)
	_event_bus.wall_dust_requested.connect(_on_wall_dust_requested)
	_initialized = true
	return true


func cleanup() -> void:
	if _event_bus != null:
		if _event_bus.fighter_died.is_connected(_on_fighter_died):
			_event_bus.fighter_died.disconnect(_on_fighter_died)
		if _event_bus.hit_spark_requested.is_connected(_on_hit_spark_requested):
			_event_bus.hit_spark_requested.disconnect(_on_hit_spark_requested)
		if _event_bus.wall_dust_requested.is_connected(_on_wall_dust_requested):
			_event_bus.wall_dust_requested.disconnect(_on_wall_dust_requested)

	for effect: PostDeathPulseEffect in _active_effects:
		if is_instance_valid(effect):
			if effect.finished.is_connected(_on_effect_finished):
				effect.finished.disconnect(_on_effect_finished)
			effect.queue_free()
	_active_effects.clear()

	for spark: HitSparkEffect in _active_sparks:
		if is_instance_valid(spark):
			if spark.finished.is_connected(_on_hit_spark_finished):
				spark.finished.disconnect(_on_hit_spark_finished)
			spark.queue_free()
	_active_sparks.clear()

	for dust: WallDustEffect in _active_dust:
		if is_instance_valid(dust):
			if dust.finished.is_connected(_on_wall_dust_finished):
				dust.finished.disconnect(_on_wall_dust_finished)
			dust.queue_free()
	_active_dust.clear()

	_event_bus = null
	_effects_container = null
	_initialized = false
#endregion

#region Effect Handling
func _on_fighter_died(snapshot: FighterDeathSnapshot) -> void:
	if not _initialized or snapshot == null or not is_instance_valid(_effects_container):
		return

	if pulse_effect_scene == null:
		ProjectLog.error("BattleEffectHost", "pulse_effect_scene is not assigned")
		return
	var effect := pulse_effect_scene.instantiate() as PostDeathPulseEffect
	if effect == null:
		ProjectLog.error("BattleEffectHost", "pulse_effect_scene did not instantiate a PostDeathPulseEffect")
		return
	if not effect.initialize_from_snapshot(snapshot):
		effect.free()
		return

	effect.finished.connect(_on_effect_finished.bind(effect))
	_active_effects.append(effect)
	_effects_container.add_child(effect)
	_event_bus.post_death_effect_started.emit(snapshot)


func _on_hit_spark_requested(
	world_position: Vector2,
	normal: Vector2,
	color: Color,
	scale_multiplier: float
) -> void:
	if not _initialized or not is_instance_valid(_effects_container):
		return
	if hit_spark_effect_scene == null:
		return
	var spark := hit_spark_effect_scene.instantiate() as HitSparkEffect
	if spark == null:
		ProjectLog.error("BattleEffectHost", "hit_spark_effect_scene did not instantiate a HitSparkEffect")
		return
	if not spark.initialize(world_position, normal, color, scale_multiplier):
		spark.free()
		return
	spark.finished.connect(_on_hit_spark_finished)
	_active_sparks.append(spark)
	_effects_container.add_child(spark)


func _on_wall_dust_requested(
	world_position: Vector2,
	normal: Vector2,
	intensity: float
) -> void:
	if not _initialized or not is_instance_valid(_effects_container):
		return
	if wall_dust_effect_scene == null:
		return
	var dust := wall_dust_effect_scene.instantiate() as WallDustEffect
	if dust == null:
		ProjectLog.error("BattleEffectHost", "wall_dust_effect_scene did not instantiate a WallDustEffect")
		return
	if not dust.initialize(world_position, normal, intensity):
		dust.free()
		return
	dust.finished.connect(_on_wall_dust_finished)
	_active_dust.append(dust)
	_effects_container.add_child(dust)


func _on_effect_finished(fighter_id: String, battle_id: String, effect: PostDeathPulseEffect) -> void:
	_active_effects.erase(effect)
	if _event_bus != null:
		_event_bus.post_death_effect_finished.emit(fighter_id, battle_id)


func _on_hit_spark_finished(spark: HitSparkEffect) -> void:
	_active_sparks.erase(spark)


func _on_wall_dust_finished(dust: WallDustEffect) -> void:
	_active_dust.erase(dust)


func get_active_effect_count() -> int:
	return _active_effects.size()


func get_active_spark_count() -> int:
	return _active_sparks.size()


func get_active_dust_count() -> int:
	return _active_dust.size()
#endregion
