@tool
class_name BattleArena
extends Node2D
## Owns arena floor sprite visuals and separate fighter/effect containers.
## Uses an exported Sprite2D asset instead of procedural drawing.

#region Properties
@export var arena_size: Vector2 = Vector2(600.0, 600.0):
	set(value):
		arena_size = value
		_fit_floor_sprite()
@export var floor_sprite: Sprite2D
@export var fighters_container: Node2D
@export var effects_container: Node2D
#endregion

#region Initialization
func _ready() -> void:
	_fit_floor_sprite()


func initialize() -> bool:
	_fit_floor_sprite()
	return _validate_dependencies()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(floor_sprite, "BattleArena", "floor_sprite")
		and RequiredDependency.validate(fighters_container, "BattleArena", "fighters_container")
		and RequiredDependency.validate(effects_container, "BattleArena", "effects_container")
	)


func _fit_floor_sprite() -> void:
	if floor_sprite == null or floor_sprite.texture == null:
		return
	var tex_size: Vector2 = floor_sprite.texture.get_size()
	if tex_size.x > 0.0 and tex_size.y > 0.0:
		floor_sprite.scale = Vector2(arena_size.x / tex_size.x, arena_size.y / tex_size.y)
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
