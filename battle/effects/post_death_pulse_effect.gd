class_name PostDeathPulseEffect
extends Node2D
## Double-ring post-death pulse driven strictly by a surviving FighterDeathSnapshot.
## Never stores a reference to the deleted Fighter node.

#region Signals
signal finished(fighter_id: String, battle_id: String)
#endregion

#region Properties
@export var duration_seconds: float = 0.72
@export var start_radius: float = 36.0
@export var end_radius: float = 112.0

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
	_battle_id = snapshot.battle_id
	_fighter_id = snapshot.fighter_id
	_color = snapshot.accent_color
	global_position = snapshot.death_position
	_elapsed = 0.0
	_active = true
	queue_redraw()
	return true
#endregion

#region Update & Drawing
func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= maxf(duration_seconds, 0.001):
		_active = false
		finished.emit(_fighter_id, _battle_id)
		queue_free()


func _draw() -> void:
	var progress: float = clampf(_elapsed / maxf(duration_seconds, 0.001), 0.0, 1.0)
	var radius: float = lerpf(start_radius, end_radius, progress)
	var alpha: float = (1.0 - progress) * 0.9
	var outer_color := Color(_color.r, _color.g, _color.b, alpha)
	var inner_color := Color(_color.r, _color.g, _color.b, alpha * 0.7)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, outer_color, 4.0 * (1.0 - progress * 0.45))
	draw_arc(Vector2.ZERO, radius * 0.65, 0.0, TAU, 48, inner_color, 2.0)
#endregion
