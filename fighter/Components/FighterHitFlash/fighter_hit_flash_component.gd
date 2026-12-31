class_name FighterHitFlashComponent
extends Node2D
## Drives a per-fighter hit flash and optional subtle team outline shader on the fighter's Sprite2D.
## Duplicates the ShaderMaterial per instance so fighters never share flash or outline state.

#region Constants
const PLAYER_OUTLINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.72)
#endregion

#region Properties
@export var target_sprite: Sprite2D
@export var hit_flash_shader: Shader
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var flash_duration: float = 0.14
@export_range(0.0, 1.0, 0.01) var flash_intensity: float = 1.0
@export_range(0.0, 8.0, 0.25) var team_outline_world_px: float = 3.0

var _flash_material: ShaderMaterial
var _remaining: float = 0.0
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if not _validate_dependencies():
		return
	_setup_material()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(target_sprite, "FighterHitFlashComponent", "target_sprite")
		and RequiredDependency.validate(hit_flash_shader, "FighterHitFlashComponent", "hit_flash_shader")
	)


func _setup_material() -> void:
	if target_sprite.material is ShaderMaterial:
		_flash_material = (target_sprite.material as ShaderMaterial).duplicate() as ShaderMaterial
	else:
		_flash_material = ShaderMaterial.new()
	_flash_material.shader = hit_flash_shader
	_flash_material.set_shader_parameter(&"flash_color", flash_color)
	_flash_material.set_shader_parameter(&"flash_amount", 0.0)
	_flash_material.set_shader_parameter(&"outline_color", Color(1.0, 1.0, 1.0, 0.0))
	_flash_material.set_shader_parameter(&"outline_width", 0.0)
	target_sprite.material = _flash_material
	_initialized = true


func _exit_tree() -> void:
	_flash_material = null
	_initialized = false
#endregion

#region Commands & Update
func trigger_flash() -> void:
	if not _initialized and not (_validate_dependencies()):
		return
	if _flash_material == null:
		_setup_material()
	_remaining = maxf(flash_duration, 0.01)
	_apply_flash_amount()


func on_damaged(_amount: int, _current_health: int, _maximum_health: int) -> void:
	trigger_flash()


func _process(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining = maxf(_remaining - delta, 0.0)
	_apply_flash_amount()


func _apply_flash_amount() -> void:
	if _flash_material == null:
		return
	var amount: float = (_remaining / maxf(flash_duration, 0.01)) * clampf(flash_intensity, 0.0, 1.0)
	_flash_material.set_shader_parameter(&"flash_amount", amount)


func apply_team_outline(team_id: String) -> void:
	if not _initialized and not _validate_dependencies():
		return
	if _flash_material == null:
		_setup_material()
	var color: Color = get_outline_color_for_team(team_id)
	var outline_width_texels: float = 0.0
	if color.a > 0.001 and team_outline_world_px > 0.0:
		var sprite_scale: float = maxf(minf(absf(target_sprite.scale.x), absf(target_sprite.scale.y)), 0.05)
		outline_width_texels = clampf(team_outline_world_px / sprite_scale, 1.0, 12.0)
	_flash_material.set_shader_parameter(&"outline_color", color)
	_flash_material.set_shader_parameter(&"outline_width", outline_width_texels)


static func get_outline_color_for_team(team_id: String) -> Color:
	match team_id.strip_edges().to_lower():
		"player":
			return PLAYER_OUTLINE_COLOR
		_:
			return Color(1.0, 1.0, 1.0, 0.0)


func get_flash_amount() -> float:
	if _flash_material == null:
		return 0.0
	return float(_flash_material.get_shader_parameter(&"flash_amount"))
#endregion
