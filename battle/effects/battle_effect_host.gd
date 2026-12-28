class_name BattleEffectHost
extends Node2D
## Owns post-death effects inside the battle arena so they survive fighter deletion.
## Subscribes to a battle-scoped BattleEventBus and cleans up deterministically.

#region Properties
@export var pulse_effect_scene: PackedScene

var _event_bus: BattleEventBus
var _effects_container: Node2D
var _active_effects: Array[PostDeathPulseEffect] = []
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
	_initialized = true
	return true


func cleanup() -> void:
	if _event_bus != null and _event_bus.fighter_died.is_connected(_on_fighter_died):
		_event_bus.fighter_died.disconnect(_on_fighter_died)

	for effect: PostDeathPulseEffect in _active_effects:
		if is_instance_valid(effect):
			if effect.finished.is_connected(_on_effect_finished):
				effect.finished.disconnect(_on_effect_finished)
			effect.queue_free()
	_active_effects.clear()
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


func _on_effect_finished(fighter_id: String, battle_id: String, effect: PostDeathPulseEffect) -> void:
	_active_effects.erase(effect)
	if _event_bus != null:
		_event_bus.post_death_effect_finished.emit(fighter_id, battle_id)


func get_active_effect_count() -> int:
	return _active_effects.size()
#endregion
