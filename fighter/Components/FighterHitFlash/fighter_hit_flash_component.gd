class_name FighterHitFlashComponent
extends Node2D
## Draws a brief white flash overlay around a fighter when taking damage.

#region Properties
@export var flash_radius: float = 42.0
@export var flash_duration: float = 0.14
@export var flash_opacity: float = 0.30

var _remaining: float = 0.0
#endregion

#region Commands
func trigger_flash() -> void:
	_remaining = maxf(flash_duration, 0.01)
	queue_redraw()


func on_damaged(_amount: int, _current_health: int, _maximum_health: int) -> void:
	trigger_flash()
#endregion

#region Update & Drawing
func _process(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining = maxf(_remaining - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if _remaining <= 0.0:
		return
	var alpha: float = (_remaining / maxf(flash_duration, 0.01)) * flash_opacity
	draw_circle(Vector2.ZERO, flash_radius, Color(1.0, 1.0, 1.0, alpha))
#endregion
