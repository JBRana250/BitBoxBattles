class_name WallGlowEffect
extends Node2D
## Subtle glowing wall segment spawned at an arena wall contact point in the fighter's color.
## Aligns its bright edge along the wall face, fades softly inward, and frees itself on finish.

#region Signals
signal finished(effect: WallGlowEffect)
#endregion

#region Properties
@export var glow_sprite: Sprite2D
@export_range(0.08, 2.0, 0.02) var duration_seconds: float = 0.36
@export_range(0.05, 1.0, 0.02) var peak_alpha: float = 0.45
@export_range(0.25, 3.0, 0.05) var base_length_scale: float = 0.9

var _color: Color = Color(0.56, 0.77, 1.0, 1.0)
var _elapsed: float = 0.0
var _active: bool = false
#endregion

#region Initialization
func initialize(
	world_position: Vector2,
	normal: Vector2 = Vector2.UP,
	color: Color = Color(0.56, 0.77, 1.0, 1.0),
	intensity: float = 1.0
) -> bool:
	if not RequiredDependency.validate(glow_sprite, "WallGlowEffect", "glow_sprite"):
		return false

	global_position = world_position
	var safe_normal: Vector2 = normal.normalized() if not normal.is_zero_approx() else Vector2.UP
	# SVG top edge (y=0) is the wall face and +Y fades inward into the arena.
	rotation = safe_normal.angle() - PI * 0.5

	var clamped_intensity: float = clampf(intensity, 0.4, 2.0)
	var tex_height: float = glow_sprite.texture.get_size().y if glow_sprite.texture != null else 36.0
	glow_sprite.centered = true
	glow_sprite.offset = Vector2(0.0, tex_height * 0.5)
	glow_sprite.scale = Vector2(
		base_length_scale * lerpf(0.75, 1.35, clampf((clamped_intensity - 0.4) / 1.6, 0.0, 1.0)),
		lerpf(0.7, 1.2, clampf((clamped_intensity - 0.4) / 1.6, 0.0, 1.0))
	)

	_color = Color(color.r, color.g, color.b, 1.0)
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
	var duration: float = maxf(duration_seconds, 0.001)
	var progress: float = clampf(_elapsed / duration, 0.0, 1.0)
	_apply_frame(progress)
	if _elapsed >= duration:
		_active = false
		finished.emit(self)
		queue_free()


func _apply_frame(progress: float) -> void:
	if not is_instance_valid(glow_sprite):
		return
	var fade: float = (1.0 - progress) * (1.0 - progress)
	glow_sprite.modulate = Color(_color.r, _color.g, _color.b, peak_alpha * fade)


func get_glow_color() -> Color:
	return _color


func is_active() -> bool:
	return _active
#endregion
