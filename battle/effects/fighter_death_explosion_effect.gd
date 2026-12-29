class_name FighterDeathExplosionEffect
extends Node2D
## Shatters a defeated fighter's actual sprite into rotating shards and spawns explosion particles.
## Reads only surviving FighterDeathSnapshot data and tints shards and particles to the killer's color.

#region Signals
signal finished(effect: FighterDeathExplosionEffect)
#endregion

#region Properties
@export var shatter_shader: Shader
@export var shatter_mesh: MeshInstance2D
@export var burst_particles: CPUParticles2D
@export var ember_particles: CPUParticles2D
@export_range(2, 16, 1) var shatter_grid_size: int = 8
@export_range(0.15, 3.0, 0.05) var shatter_duration: float = 0.95
@export_range(0.2, 4.0, 0.05) var total_duration: float = 1.25
@export_range(40.0, 600.0, 10.0) var explosion_distance: float = 230.0
@export_range(0.0, 16.0, 0.5) var spin_strength: float = 8.0
@export_range(0.0, 400.0, 10.0) var gravity_drop: float = 85.0
@export_range(0.0, 1.0, 0.05) var color_tint_strength: float = 0.78

var _color: Color = Color(1.0, 0.35, 0.35, 1.0)
var _shader_material: ShaderMaterial
var _elapsed: float = 0.0
var _active: bool = false
var _shard_count: int = 0
var _particles_started: bool = false
#endregion

#region Initialization
func initialize_from_snapshot(snapshot: FighterDeathSnapshot) -> bool:
	if not RequiredDependency.validate(snapshot, "FighterDeathExplosionEffect", "snapshot"):
		return false

	_color = _resolve_killer_color(snapshot)
	global_position = snapshot.death_position
	_elapsed = 0.0
	_active = true
	_particles_started = false

	_setup_shatter_mesh(snapshot)
	_setup_particles()
	if is_inside_tree():
		_start_particles()
	return true


func _ready() -> void:
	if _active and not _particles_started:
		_start_particles()


func _resolve_killer_color(snapshot: FighterDeathSnapshot) -> Color:
	var resolved: Color = snapshot.accent_color
	if snapshot.has_killer_color or snapshot.killer_color.r >= 0.0:
		resolved = snapshot.killer_color
	elif snapshot.fighter_color.r >= 0.0:
		resolved = snapshot.fighter_color
	return Color(resolved.r, resolved.g, resolved.b, 1.0)


func _setup_shatter_mesh(snapshot: FighterDeathSnapshot) -> void:
	_shard_count = 0
	if not is_instance_valid(shatter_mesh):
		return
	if snapshot.sprite_texture == null or shatter_shader == null:
		shatter_mesh.visible = false
		return

	var tex_size: Vector2 = snapshot.sprite_texture.get_size()
	var safe_scale := Vector2(
		maxf(absf(snapshot.sprite_scale.x), 0.05),
		maxf(absf(snapshot.sprite_scale.y), 0.05)
	)
	var world_size: Vector2 = tex_size * safe_scale
	if world_size.x <= 1.0 or world_size.y <= 1.0:
		shatter_mesh.visible = false
		return

	var grid_n: int = maxi(shatter_grid_size, 2)
	shatter_mesh.mesh = build_shatter_grid_mesh(world_size, grid_n)
	shatter_mesh.rotation = snapshot.sprite_rotation
	_shard_count = grid_n * grid_n

	_shader_material = ShaderMaterial.new()
	_shader_material.shader = shatter_shader
	_shader_material.set_shader_parameter("sprite_tex", snapshot.sprite_texture)
	_shader_material.set_shader_parameter("progress", 0.0)
	_shader_material.set_shader_parameter("grid_size", float(grid_n))
	_shader_material.set_shader_parameter("sprite_size", world_size)
	_shader_material.set_shader_parameter("explosion_distance", explosion_distance)
	_shader_material.set_shader_parameter("spin_strength", spin_strength)
	_shader_material.set_shader_parameter("gravity_drop", gravity_drop)
	_shader_material.set_shader_parameter("killer_color", _color)
	_shader_material.set_shader_parameter("color_tint_strength", color_tint_strength)
	shatter_mesh.material = _shader_material
	shatter_mesh.visible = true


static func build_shatter_grid_mesh(world_size: Vector2, grid_n: int) -> ArrayMesh:
	var n: int = maxi(grid_n, 2)
	var half_size: Vector2 = world_size * 0.5
	var cell_size: Vector2 = world_size / float(n)
	var uv_step: float = 1.0 / float(n)
	var uv_inset: float = uv_step * 0.001

	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var base_index: int = 0

	for gy: int in range(n):
		for gx: int in range(n):
			var x0: float = -half_size.x + float(gx) * cell_size.x
			var y0: float = -half_size.y + float(gy) * cell_size.y
			var x1: float = x0 + cell_size.x
			var y1: float = y0 + cell_size.y

			var u0: float = float(gx) * uv_step + uv_inset
			var v0: float = float(gy) * uv_step + uv_inset
			var u1: float = float(gx + 1) * uv_step - uv_inset
			var v1: float = float(gy + 1) * uv_step - uv_inset

			vertices.append(Vector2(x0, y0))
			vertices.append(Vector2(x1, y0))
			vertices.append(Vector2(x1, y1))
			vertices.append(Vector2(x0, y1))

			uvs.append(Vector2(u0, v0))
			uvs.append(Vector2(u1, v0))
			uvs.append(Vector2(u1, v1))
			uvs.append(Vector2(u0, v1))

			indices.append(base_index)
			indices.append(base_index + 1)
			indices.append(base_index + 2)
			indices.append(base_index)
			indices.append(base_index + 2)
			indices.append(base_index + 3)
			base_index += 4

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _setup_particles() -> void:
	var bright_core: Color = _color.lerp(Color.WHITE, 0.45)
	var deep_killer: Color = _color.darkened(0.32)

	if is_instance_valid(burst_particles):
		var burst_ramp := Gradient.new()
		burst_ramp.set_color(0, Color(bright_core.r, bright_core.g, bright_core.b, 1.0))
		burst_ramp.set_color(1, Color(deep_killer.r, deep_killer.g, deep_killer.b, 0.0))
		burst_ramp.add_point(0.35, Color(_color.r, _color.g, _color.b, 0.95))
		burst_particles.color_ramp = burst_ramp
		burst_particles.color = Color.WHITE

	if is_instance_valid(ember_particles):
		var ember_ramp := Gradient.new()
		ember_ramp.set_color(0, Color(_color.r, _color.g, _color.b, 0.85))
		ember_ramp.set_color(1, Color(deep_killer.r, deep_killer.g, deep_killer.b, 0.0))
		ember_ramp.add_point(0.5, Color(deep_killer.r, deep_killer.g, deep_killer.b, 0.5))
		ember_particles.color_ramp = ember_ramp
		ember_particles.color = Color.WHITE


func _start_particles() -> void:
	_particles_started = true
	if is_instance_valid(burst_particles):
		burst_particles.restart()
		burst_particles.emitting = true
	if is_instance_valid(ember_particles):
		ember_particles.restart()
		ember_particles.emitting = true
#endregion

#region Update & Queries
func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not _active or delta < 0.0:
		return
	_elapsed += delta
	var safe_shatter: float = maxf(shatter_duration, 0.05)
	var shatter_progress: float = clampf(_elapsed / safe_shatter, 0.0, 1.0)
	if _shader_material != null:
		_shader_material.set_shader_parameter("progress", shatter_progress)
	if is_instance_valid(shatter_mesh) and shatter_progress >= 1.0:
		shatter_mesh.visible = false

	var safe_total: float = maxf(maxf(total_duration, shatter_duration), 0.1)
	if _elapsed >= safe_total:
		_active = false
		finished.emit(self)
		queue_free()


func get_explosion_color() -> Color:
	return _color


func get_shatter_progress() -> float:
	if _shader_material == null:
		return 0.0
	return float(_shader_material.get_shader_parameter("progress"))


func get_shard_count() -> int:
	return _shard_count


func get_shader_material() -> ShaderMaterial:
	return _shader_material


func is_active() -> bool:
	return _active
#endregion
