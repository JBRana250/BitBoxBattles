@tool
class_name BattleArena
extends Node2D
## Owns arena floor visuals and separate fighter/effect containers.
## Draws bounds, center circle and dashed divider directly in editor and runtime.

#region Properties
@export var arena_size: Vector2 = Vector2(1040.0, 480.0):
	set(value):
		arena_size = value
		queue_redraw()
@export var floor_color: Color = Color(0.11, 0.129, 0.169, 1.0)
@export var border_color: Color = Color(0.247, 0.294, 0.38, 1.0)
@export var marking_color: Color = Color(0.157, 0.188, 0.251, 1.0)
@export var fighters_container: Node2D
@export var effects_container: Node2D
#endregion

#region Initialization
func initialize() -> bool:
	queue_redraw()
	return _validate_dependencies()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(fighters_container, "BattleArena", "fighters_container")
		and RequiredDependency.validate(effects_container, "BattleArena", "effects_container")
	)
#endregion

#region Drawing
func _draw() -> void:
	var half: Vector2 = arena_size * 0.5
	var rect := Rect2(-half, arena_size)
	draw_rect(rect, floor_color, true)

	# Dashed center divider line.
	var y: float = -half.y
	while y < half.y:
		var seg_end: float = minf(y + 6.0, half.y)
		draw_line(Vector2(0.0, y), Vector2(0.0, seg_end), marking_color, 2.0)
		y += 14.0

	draw_arc(Vector2.ZERO, 68.0, 0.0, TAU, 64, marking_color, 2.0)
	draw_rect(rect, border_color, false, 4.0)
#endregion

#region Cleanup
func clear_containers() -> void:
	if is_instance_valid(fighters_container):
		for child: Node in fighters_container.get_children():
			fighters_container.remove_child(child)
			child.queue_free()
	if is_instance_valid(effects_container):
		for child: Node in effects_container.get_children():
			effects_container.remove_child(child)
			child.queue_free()
#endregion
