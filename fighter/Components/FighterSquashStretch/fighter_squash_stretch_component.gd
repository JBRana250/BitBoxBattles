class_name FighterSquashStretchComponent
extends Node
## Applies volume-preserving squash and stretch scale manipulation to a fighter's Sprite2D
## along the incoming collision normal, recovering smoothly back to its fitted base scale.

#region Properties
@export_range(0.05, 0.55, 0.01) var max_squash_amount: float = 0.28
@export_range(0.02, 0.4, 0.01) var min_squash_amount: float = 0.09
@export_range(50.0, 2000.0, 10.0) var reference_impact_speed: float = 420.0
@export_range(2.0, 30.0, 0.5) var recover_speed: float = 13.0

var _target_sprite: Sprite2D
var _collision_component: FighterCollisionComponent
var _appearance_component: FighterAppearanceComponent
var _base_scale: Vector2 = Vector2.ONE
var _current_factor: Vector2 = Vector2.ONE
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func initialize(
	target_sprite: Sprite2D,
	collision_component: FighterCollisionComponent,
	appearance_component: FighterAppearanceComponent = null
) -> bool:
	cleanup()
	if not RequiredDependency.validate(target_sprite, "FighterSquashStretchComponent", "target_sprite"):
		return false
	if not RequiredDependency.validate(collision_component, "FighterSquashStretchComponent", "collision_component"):
		return false

	_target_sprite = target_sprite
	_collision_component = collision_component
	_appearance_component = appearance_component
	_base_scale = _target_sprite.scale
	_current_factor = Vector2.ONE

	if not _collision_component.impact_squash_requested.is_connected(_on_impact_squash_requested):
		_collision_component.impact_squash_requested.connect(_on_impact_squash_requested)
	if is_instance_valid(_appearance_component) and not _appearance_component.base_scale_changed.is_connected(_on_base_scale_changed):
		_appearance_component.base_scale_changed.connect(_on_base_scale_changed)

	_initialized = true
	return true


func cleanup() -> void:
	if is_instance_valid(_collision_component) and _collision_component.impact_squash_requested.is_connected(_on_impact_squash_requested):
		_collision_component.impact_squash_requested.disconnect(_on_impact_squash_requested)
	if is_instance_valid(_appearance_component) and _appearance_component.base_scale_changed.is_connected(_on_base_scale_changed):
		_appearance_component.base_scale_changed.disconnect(_on_base_scale_changed)
	if is_instance_valid(_target_sprite):
		_target_sprite.scale = _base_scale
	_target_sprite = null
	_collision_component = null
	_appearance_component = null
	_current_factor = Vector2.ONE
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region Squash & Stretch Math
func _on_base_scale_changed(new_base_scale: Vector2) -> void:
	_base_scale = new_base_scale
	_apply_scale()


func _on_impact_squash_requested(collision_normal: Vector2, impact_speed: float) -> void:
	apply_impact(collision_normal, impact_speed)


func apply_impact(collision_normal: Vector2, impact_speed: float = 260.0) -> void:
	if not _initialized or not is_instance_valid(_target_sprite):
		return
	var safe_normal: Vector2 = collision_normal.normalized() if not collision_normal.is_zero_approx() else Vector2.RIGHT
	var speed_ratio: float = clampf(impact_speed / maxf(reference_impact_speed, 1.0), 0.0, 1.0)
	var amount: float = lerpf(min_squash_amount, max_squash_amount, speed_ratio)
	var squash: float = clampf(1.0 - amount, 0.45, 0.99)
	var stretch: float = 1.0 / squash

	var ax: float = absf(safe_normal.x)
	var ay: float = absf(safe_normal.y)
	var weight_sum: float = maxf(ax + ay, 0.001)
	var nx_weight: float = ax / weight_sum
	var ny_weight: float = ay / weight_sum

	_current_factor = Vector2(
		lerpf(stretch, squash, nx_weight),
		lerpf(stretch, squash, ny_weight)
	)
	_apply_scale()


func _process(delta: float) -> void:
	step_recovery(delta)


func step_recovery(delta: float) -> void:
	if not _initialized or delta <= 0.0:
		return
	if _current_factor.is_equal_approx(Vector2.ONE):
		return
	var t: float = clampf(1.0 - exp(-recover_speed * delta), 0.0, 1.0)
	_current_factor = _current_factor.lerp(Vector2.ONE, t)
	if _current_factor.distance_to(Vector2.ONE) < 0.002:
		_current_factor = Vector2.ONE
	_apply_scale()


func _apply_scale() -> void:
	if is_instance_valid(_target_sprite):
		_target_sprite.scale = Vector2(_base_scale.x * _current_factor.x, _base_scale.y * _current_factor.y)


func get_current_factor() -> Vector2:
	return _current_factor


func get_base_scale() -> Vector2:
	return _base_scale
#endregion
