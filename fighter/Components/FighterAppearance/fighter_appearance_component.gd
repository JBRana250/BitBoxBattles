class_name FighterAppearanceComponent
extends Node
## Switches a fighter's sprite between idle (ACTIVE) and thinking (INACTIVE) variants.
## Uniformly scales and centers each texture so opaque pixels stay inside the hitbox circle.

#region Signals & Properties
signal base_scale_changed(base_scale: Vector2)

@export_range(0.5, 1.0, 0.01) var hitbox_fill_ratio: float = 0.96
@export_range(0.01, 0.5, 0.01) var alpha_threshold: float = 0.06

var _sprite: Sprite2D
var _collision_shape: CollisionShape2D
var _state_machine: FighterStateMachineComponent
var _idle_texture: Texture2D
var _inactive_texture: Texture2D
var _fit_cache: Dictionary[int, Dictionary] = {}
var _initialized: bool = false
#endregion

#region Initialization & Cleanup
func initialize(
	sprite: Sprite2D,
	collision_shape: CollisionShape2D,
	state_machine: FighterStateMachineComponent,
	idle_texture: Texture2D,
	inactive_texture: Texture2D = null
) -> bool:
	cleanup()
	if not RequiredDependency.validate(sprite, "FighterAppearanceComponent", "sprite"):
		return false
	if not RequiredDependency.validate(idle_texture, "FighterAppearanceComponent", "idle_texture"):
		return false

	_sprite = sprite
	_collision_shape = collision_shape
	_state_machine = state_machine
	_idle_texture = idle_texture
	_inactive_texture = inactive_texture if inactive_texture != null else idle_texture

	if is_instance_valid(_state_machine):
		_state_machine.state_changed.connect(_on_state_changed)
		_apply_state(_state_machine.get_state())
	else:
		_apply_state(FighterStateMachineComponent.State.ACTIVE)

	_initialized = true
	return true


func cleanup() -> void:
	if is_instance_valid(_state_machine) and _state_machine.state_changed.is_connected(_on_state_changed):
		_state_machine.state_changed.disconnect(_on_state_changed)
	_state_machine = null
	_sprite = null
	_collision_shape = null
	_idle_texture = null
	_inactive_texture = null
	_fit_cache.clear()
	_initialized = false


func _exit_tree() -> void:
	cleanup()
#endregion

#region State & Hitbox Fitting
func _on_state_changed(new_state: FighterStateMachineComponent.State, _previous_state: FighterStateMachineComponent.State) -> void:
	_apply_state(new_state)


func _apply_state(state: FighterStateMachineComponent.State) -> void:
	if not is_instance_valid(_sprite):
		return
	var target_texture: Texture2D = _idle_texture if state == FighterStateMachineComponent.State.ACTIVE else _inactive_texture
	if target_texture == null:
		target_texture = _idle_texture
	_sprite.texture = target_texture
	_sprite.centered = true
	fit_sprite_to_hitbox(_sprite, target_texture, get_hitbox_radius(), hitbox_fill_ratio, alpha_threshold, _fit_cache)
	base_scale_changed.emit(_sprite.scale)


func get_hitbox_radius() -> float:
	if is_instance_valid(_collision_shape) and _collision_shape.shape != null:
		if _collision_shape.shape is CircleShape2D:
			var circle: CircleShape2D = _collision_shape.shape as CircleShape2D
			var shape_scale: float = minf(absf(_collision_shape.scale.x), absf(_collision_shape.scale.y))
			return circle.radius * maxf(shape_scale, 0.001)
		if _collision_shape.shape is RectangleShape2D:
			var rect: RectangleShape2D = _collision_shape.shape as RectangleShape2D
			return minf(rect.size.x, rect.size.y) * 0.5
	return 72.0


static func fit_sprite_to_hitbox(
	sprite: Sprite2D,
	texture: Texture2D,
	hitbox_radius: float,
	p_fill_ratio: float = 0.96,
	p_alpha_threshold: float = 0.06,
	cache: Dictionary[int, Dictionary] = {}
) -> void:
	if not is_instance_valid(sprite) or texture == null or hitbox_radius <= 0.0:
		return
	var metrics: Dictionary = compute_texture_fit(texture, hitbox_radius, p_fill_ratio, p_alpha_threshold, cache)
	var uniform_scale: float = float(metrics.get("scale", 1.0))
	var offset: Vector2 = metrics.get("offset", Vector2.ZERO) as Vector2
	sprite.scale = Vector2(uniform_scale, uniform_scale)
	sprite.offset = offset


static func compute_texture_fit(
	texture: Texture2D,
	hitbox_radius: float,
	p_fill_ratio: float = 0.96,
	p_alpha_threshold: float = 0.06,
	cache: Dictionary[int, Dictionary] = {}
) -> Dictionary:
	var cache_key: int = texture.get_instance_id()
	var tex_size: Vector2 = texture.get_size()
	var safe_radius: float = maxf(hitbox_radius * clampf(p_fill_ratio, 0.1, 1.0), 0.001)

	if cache.has(cache_key):
		var cached: Dictionary = cache[cache_key]
		var cached_radius: float = maxf(float(cached.get("max_radius", 1.0)), 0.001)
		return {
			"scale": safe_radius / cached_radius,
			"offset": cached.get("offset", Vector2.ZERO) as Vector2,
			"max_radius": cached_radius,
		}

	var tex_center: Vector2 = tex_size * 0.5
	var content_center: Vector2 = tex_center
	var max_content_radius: float = maxf(tex_center.length(), 0.001)

	var image: Image = texture.get_image()
	if image != null and not image.is_empty() and not image.is_compressed():
		var used_rect: Rect2i = image.get_used_rect()
		if used_rect.size.x > 0 and used_rect.size.y > 0:
			content_center = Vector2(used_rect.position) + Vector2(used_rect.size) * 0.5
			var found_max_sq: float = 0.0
			var end_x: int = used_rect.position.x + used_rect.size.x
			var end_y: int = used_rect.position.y + used_rect.size.y
			for y: int in range(used_rect.position.y, end_y):
				for x: int in range(used_rect.position.x, end_x):
					if image.get_pixel(x, y).a > p_alpha_threshold:
						var px: float = float(x) + 0.5 - content_center.x
						var py: float = float(y) + 0.5 - content_center.y
						var dist_sq: float = px * px + py * py
						if dist_sq > found_max_sq:
							found_max_sq = dist_sq
			if found_max_sq > 0.0:
				max_content_radius = sqrt(found_max_sq)

	var offset: Vector2 = tex_center - content_center
	var entry: Dictionary = {
		"offset": offset,
		"max_radius": max_content_radius,
	}
	cache[cache_key] = entry
	return {
		"scale": safe_radius / max_content_radius,
		"offset": offset,
		"max_radius": max_content_radius,
	}


func get_current_texture() -> Texture2D:
	return _sprite.texture if is_instance_valid(_sprite) else null
#endregion
