class_name SpeedTrailEffect
extends Node2D
## Fading speed-trail ghost spawned behind a fast-moving fighter in the fighter's color.
## Scales its initial opacity, duration and slight scale swell with normalized speed intensity.

#region Signals
signal finished(effect: SpeedTrailEffect)
#endregion

#region Properties
@export var ghost_sprite: Sprite2D

var _color: Color = Color(0.56, 0.77, 1.0, 1.0)
var _start_alpha: float = 0.35
var _start_scale: Vector2 = Vector2.ONE
var _duration_seconds: float = 0.22
var _elapsed: float = 0.0
var _active: bool = false
#endregion

#region Initialization
func initialize(
	world_position: Vector2,
	world_rotation: float,
	texture: Texture2D,
	sprite_scale: Vector2,
	color: Color,
	opacity: float,
	duration_seconds: float
) -> bool:
	if not RequiredDependency.validate(ghost_sprite, "SpeedTrailEffect", "ghost_sprite"):
		return false
	if not RequiredDependency.validate(texture, "SpeedTrailEffect", "texture"):
		return false

	global_position = world_position
	global_rotation = world_rotation
	ghost_sprite.texture = texture
	ghost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_start_scale = sprite_scale
	ghost_sprite.scale = _start_scale
	_color = Color(color.r, color.g, color.b, 1.0)
	_start_alpha = clampf(opacity, 0.0, 1.0)
	_duration_seconds = maxf(duration_seconds, 0.02)
	_elapsed = 0.0
	_active = true
	_apply_frame(0.0)
	return true
#endregion

#region Update
func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not _active or delta < 0.0:
		return
	_elapsed += delta
	var progress: float = clampf(_elapsed / maxf(_duration_seconds, 0.001), 0.0, 1.0)
	_apply_frame(progress)
	if _elapsed >= _duration_seconds:
		_active = false
		finished.emit(self)
		queue_free()


func _apply_frame(progress: float) -> void:
	if not is_instance_valid(ghost_sprite):
		return
	var fade: float = (1.0 - progress) * (1.0 - progress)
	var shrink: float = lerpf(1.0, 0.84, progress)
	ghost_sprite.scale = _start_scale * shrink
	ghost_sprite.modulate = Color(_color.r, _color.g, _color.b, _start_alpha * fade)


func get_trail_color() -> Color:
	return _color


func get_start_alpha() -> float:
	return _start_alpha


func get_duration_seconds() -> float:
	return _duration_seconds


func is_active() -> bool:
	return _active
#endregion
