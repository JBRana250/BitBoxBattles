class_name WallDustEffect
extends Node2D
## Small, subtle one-shot CPUParticles2D puff spawned at arena wall contact points.
## Oriented along the inward wall collision normal and freed automatically once finished.

#region Signals
signal finished(effect: WallDustEffect)
#endregion

#region Properties
@export var particles: CPUParticles2D
@export_range(0.1, 2.0, 0.05) var lifetime_padding: float = 0.25

var _elapsed: float = 0.0
var _total_duration: float = 0.6
var _active: bool = false
#endregion

#region Initialization
func initialize(world_position: Vector2, normal: Vector2 = Vector2.UP, intensity: float = 1.0) -> bool:
	if not RequiredDependency.validate(particles, "WallDustEffect", "particles"):
		return false

	global_position = world_position
	var safe_normal: Vector2 = normal.normalized() if not normal.is_zero_approx() else Vector2.UP
	var clamped_intensity: float = clampf(intensity, 0.35, 2.0)

	particles.direction = safe_normal
	particles.amount = clampi(int(round(6.0 * clamped_intensity)), 4, 12)
	particles.initial_velocity_min = 34.0 * clamped_intensity
	particles.initial_velocity_max = 86.0 * clamped_intensity
	particles.scale_amount_min = 2.0 * lerpf(0.8, 1.25, clampf((clamped_intensity - 0.35) / 1.65, 0.0, 1.0))
	particles.scale_amount_max = 4.2 * lerpf(0.8, 1.25, clampf((clamped_intensity - 0.35) / 1.65, 0.0, 1.0))
	particles.one_shot = true
	particles.restart()
	particles.emitting = true

	_elapsed = 0.0
	_total_duration = maxf(particles.lifetime + lifetime_padding, 0.25)
	_active = true
	return true
#endregion

#region Lifecycle
func _process(delta: float) -> void:
	if not _active or delta < 0.0:
		return
	_elapsed += delta
	if _elapsed >= _total_duration:
		_active = false
		finished.emit(self)
		queue_free()


func is_active() -> bool:
	return _active
#endregion
