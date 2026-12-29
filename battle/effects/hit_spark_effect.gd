class_name HitSparkEffect
extends Node2D
## Animated sprite-sheet hit spark using white spark sheets tinted via a changeable modulate color.
## Advances frames deterministically, emits finished on completion, and frees itself cleanly.

#region Signals
signal finished(effect: HitSparkEffect)
#endregion

#region Properties
@export var spark_sprite: Sprite2D
@export var variant_textures: Array[Texture2D] = []
@export var variant_start_frames: PackedInt32Array = PackedInt32Array([2, 1])
@export var sheet_columns: int = 4
@export var sheet_rows: int = 4
@export_range(1.0, 120.0, 1.0) var fps: float = 38.0
@export_range(0.02, 2.0, 0.01) var base_scale: float = 0.22
@export var spark_color: Color = Color(1.0, 0.2, 0.2, 1.0):
	set(value):
		spark_color = value
		if is_instance_valid(spark_sprite):
			spark_sprite.modulate = spark_color
@export var randomize_rotation: bool = true
@export var align_to_normal: bool = false

var _frame_index: int = 0
var _total_frames: int = 16
var _frame_elapsed: float = 0.0
var _active: bool = false
#endregion

#region Initialization
func initialize(
	world_position: Vector2,
	normal: Vector2 = Vector2.RIGHT,
	override_color: Color = Color(1.0, 0.2, 0.2, 1.0),
	scale_multiplier: float = 1.0,
	variant_index: int = -1
) -> bool:
	if not RequiredDependency.validate(spark_sprite, "HitSparkEffect", "spark_sprite"):
		return false
	var chosen_index: int = _resolve_variant_index(variant_index)
	if chosen_index >= 0:
		spark_sprite.texture = variant_textures[chosen_index]
	if spark_sprite.texture == null:
		ProjectLog.error("HitSparkEffect", "No spark texture assigned")
		return false

	sheet_columns = maxi(sheet_columns, 1)
	sheet_rows = maxi(sheet_rows, 1)
	_total_frames = sheet_columns * sheet_rows
	spark_sprite.hframes = sheet_columns
	spark_sprite.vframes = sheet_rows

	var start_frame: int = 0
	if chosen_index >= 0 and chosen_index < variant_start_frames.size():
		start_frame = clampi(variant_start_frames[chosen_index], 0, _total_frames - 1)

	global_position = world_position
	if align_to_normal and not normal.is_zero_approx():
		rotation = normal.angle()
	elif randomize_rotation:
		rotation = randf_range(0.0, TAU)
	else:
		rotation = 0.0

	var safe_scale: float = maxf(base_scale * maxf(scale_multiplier, 0.05), 0.01)
	spark_sprite.scale = Vector2(safe_scale, safe_scale)
	spark_color = override_color
	spark_sprite.modulate = spark_color

	_frame_index = start_frame
	_frame_elapsed = 0.0
	spark_sprite.frame = _frame_index
	_active = true
	return true


func set_modulate_color(color: Color) -> void:
	spark_color = color


func _resolve_variant_index(requested: int) -> int:
	if variant_textures.is_empty():
		return -1
	if requested >= 0 and requested < variant_textures.size():
		return requested
	return randi() % variant_textures.size()
#endregion

#region Animation
func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not _active or delta < 0.0:
		return
	var frame_duration: float = 1.0 / maxf(fps, 1.0)
	_frame_elapsed += delta
	while _frame_elapsed >= frame_duration:
		_frame_elapsed -= frame_duration
		_frame_index += 1
		if _frame_index >= _total_frames:
			_active = false
			finished.emit(self)
			queue_free()
			return
		if is_instance_valid(spark_sprite):
			spark_sprite.frame = _frame_index


func get_current_frame() -> int:
	return _frame_index


func is_active() -> bool:
	return _active
#endregion
