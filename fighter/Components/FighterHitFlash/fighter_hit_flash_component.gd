class_name FighterHitFlashComponent
extends Node2D
## Controls a brief white Sprite2D flash overlay around a fighter when taking damage.

#region Properties
@export var flash_sprite: Sprite2D
@export var flash_radius: float = 42.0
@export var base_texture_radius: float = 42.0
@export var flash_duration: float = 0.14
@export var flash_opacity: float = 0.30

var _remaining: float = 0.0
#endregion

#region Initialization
func _ready() -> void:
	if RequiredDependency.validate(flash_sprite, "FighterHitFlashComponent", "flash_sprite"):
		var safe_base: float = maxf(base_texture_radius, 0.001)
		var sprite_scale: float = flash_radius / safe_base
		flash_sprite.scale = Vector2(sprite_scale, sprite_scale)
		flash_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
#endregion

#region Commands
func trigger_flash() -> void:
	_remaining = maxf(flash_duration, 0.01)
	_apply_opacity()


func on_damaged(_amount: int, _current_health: int, _maximum_health: int) -> void:
	trigger_flash()
#endregion

#region Update
func _process(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining = maxf(_remaining - delta, 0.0)
	_apply_opacity()


func _apply_opacity() -> void:
	if flash_sprite == null:
		return
	var alpha: float = (_remaining / maxf(flash_duration, 0.01)) * flash_opacity
	flash_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
#endregion
