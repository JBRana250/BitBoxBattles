class_name PostDeathPulseEffect
extends Node2D
## Double-ring post-death pulse driven strictly by a surviving FighterDeathSnapshot.
## Renders via an exported Sprite2D texture and never stores a reference to the deleted Fighter node.

#region Signals
signal finished(fighter_id: String, battle_id: String)
#endregion

#region Properties
@export var duration_seconds: float = 0.72
@export var start_radius: float = 72.0
@export var end_radius: float = 224.0
@export var base_texture_radius: float = 110.0
@export var pulse_sprite: Sprite2D

var _battle_id: String = ""
var _fighter_id: String = ""
var _color: Color = Color(0.561, 0.773, 1.0, 1.0)
var _elapsed: float = 0.0
var _active: bool = false
#endregion

#region Initialization
func initialize_from_snapshot(snapshot: FighterDeathSnapshot) -> bool:
	if not RequiredDependency.validate(snapshot, "PostDeathPulseEffect", "snapshot"):
		return false
	if not RequiredDependency.validate(pulse_sprite, "PostDeathPulseEffect", "pulse_sprite"):
		return false
	_battle_id = snapshot.battle_id
	_fighter_id = snapshot.fighter_id
	if snapshot.has_killer_color or snapshot.killer_color.r >= 0.0:
		_color = snapshot.killer_color
	elif snapshot.fighter_color.r >= 0.0:
		_color = snapshot.fighter_color
	else:
		_color = snapshot.accent_color
	global_position = snapshot.death_position
	_elapsed = 0.0
	_active = true
	_apply_frame(0.0)
	return true
#endregion

#region Update
func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var duration: float = maxf(duration_seconds, 0.001)
	var progress: float = clampf(_elapsed / duration, 0.0, 1.0)
	_apply_frame(progress)
	if _elapsed >= duration:
		_active = false
		finished.emit(_fighter_id, _battle_id)
		queue_free()


func _apply_frame(progress: float) -> void:
	if pulse_sprite == null:
		return
	var target_radius: float = lerpf(start_radius, end_radius, progress)
	var safe_base: float = maxf(base_texture_radius, 0.001)
	var sprite_scale: float = target_radius / safe_base
	pulse_sprite.scale = Vector2(sprite_scale, sprite_scale)
	pulse_sprite.modulate = Color(_color.r, _color.g, _color.b, (1.0 - progress) * 0.9)


func get_pulse_color() -> Color:
	return _color
#endregion
