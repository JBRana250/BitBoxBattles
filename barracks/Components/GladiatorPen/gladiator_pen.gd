class_name GladiatorPen
extends Control
## Hosts an isolated SubViewport pen showing one gladiator bouncing around inside its own walls.
## Hit-tests drag initiation against the live gladiator body so players drag the gladiator itself.

#region Signals
signal gladiator_selected(instance_id: String)
#endregion

#region Constants & Properties
const DEFAULT_HITBOX_RADIUS: float = 72.0

@export_group("Configuration")
@export var fighter_scene: PackedScene
@export var pen_size: Vector2 = Vector2(580.0, 280.0)
@export_range(40.0, 600.0, 5.0) var pen_bounce_speed: float = 155.0
@export_range(1.0, 1.8, 0.05) var drag_hit_padding: float = 1.25

@export_group("Scene References")
@export var viewport_container: SubViewportContainer
@export var sub_viewport: SubViewport
@export var camera: Camera2D
@export var floor_sprite: Sprite2D
@export var fighter_mount: Node2D
@export var in_arena_overlay: Control

var _fighter: Fighter
var _instance_id: String = ""
var _archetype_id: String = ""
var _display_summary: String = ""
var _preview_texture: Texture2D
var _can_drag: bool = false
var _is_ko: bool = false
var _in_arena: bool = false
var _cached_velocity: Vector2 = Vector2.ZERO
#endregion

#region Lifecycle
func _ready() -> void:
	_fit_floor_sprite()
	_fit_camera_to_viewport()


func _process(_delta: float) -> void:
	if not visible or _in_arena:
		return
	_fit_camera_to_viewport()
	_update_hover_cursor()


func _exit_tree() -> void:
	clear_fighter()
#endregion

#region Binding & Fighter Lifecycle
func bind_record(record: GladiatorRecord) -> void:
	if record == null:
		clear_fighter()
		return
	if not record.is_in_barracks():
		_show_in_arena(record)
		return
	_in_arena = false
	if is_instance_valid(in_arena_overlay):
		in_arena_overlay.visible = false
	if is_instance_valid(viewport_container):
		viewport_container.visible = true

	var needs_spawn: bool = (
		_fighter == null
		or not is_instance_valid(_fighter)
		or _instance_id != record.instance_id
		or _archetype_id != record.archetype_id
	)
	_instance_id = record.instance_id
	_archetype_id = record.archetype_id
	_display_summary = "%s (%s)" % [record.get_display_title(), record.synergy_tag]
	_can_drag = record.can_drag() and not record.is_ko

	if needs_spawn:
		_spawn_fighter(record)
	else:
		_sync_fighter_state(record)


func _show_in_arena(record: GladiatorRecord) -> void:
	clear_fighter()
	_instance_id = record.instance_id
	_archetype_id = record.archetype_id
	_display_summary = "%s (%s)" % [record.get_display_title(), record.synergy_tag]
	_in_arena = true
	_can_drag = false
	if is_instance_valid(viewport_container):
		viewport_container.visible = false
	if is_instance_valid(in_arena_overlay):
		in_arena_overlay.visible = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW


func clear_fighter() -> void:
	if is_instance_valid(_fighter):
		if _fighter.get_parent() != null:
			_fighter.get_parent().remove_child(_fighter)
		_fighter.queue_free()
	_fighter = null
	_instance_id = ""
	_archetype_id = ""
	_display_summary = ""
	_preview_texture = null
	_can_drag = false
	_is_ko = false
	_in_arena = false
	_cached_velocity = Vector2.ZERO
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if is_instance_valid(in_arena_overlay):
		in_arena_overlay.visible = false
	if is_instance_valid(viewport_container):
		viewport_container.visible = true
	if is_instance_valid(sub_viewport):
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _spawn_fighter(record: GladiatorRecord) -> void:
	if is_instance_valid(_fighter):
		if _fighter.get_parent() != null:
			_fighter.get_parent().remove_child(_fighter)
		_fighter.queue_free()
		_fighter = null

	if not _validate_scene_dependencies():
		return
	var archetype: GladiatorArchetype = GladiatorCatalog.get_by_id(record.archetype_id)
	if archetype == null:
		ProjectLog.error("GladiatorPen", "Unknown archetype '%s' for gladiator '%s'" % [record.archetype_id, record.instance_id])
		return
	var profile: FighterProfile = GladiatorCatalog.create_runtime_profile(
		archetype,
		record.get_display_title(),
		record.max_hp,
		record.effective_damage
	)
	if profile == null:
		return

	var fighter := fighter_scene.instantiate() as Fighter
	if fighter == null:
		ProjectLog.error("GladiatorPen", "fighter_scene did not instantiate a Fighter")
		return

	var initial_vel: Vector2 = _build_initial_velocity(record.instance_id, record.speed_multiplier)
	_cached_velocity = initial_vel
	_preview_texture = profile.appearance_texture

	fighter.name = "Pen_%s" % record.instance_id
	fighter.battle_id = ""
	fighter.profile = profile
	fighter.min_speed_floor = pen_bounce_speed
	fighter.initial_speed_multiplier = maxf(record.speed_multiplier, 0.1)
	fighter.position = Vector2.ZERO
	fighter.linear_velocity = initial_vel
	fighter_mount.add_child(fighter)

	# Disable ECA rules inside the Barracks pen so the fighter only bounces and squashes cleanly.
	if is_instance_valid(fighter.eca_runner_component):
		fighter.eca_runner_component.set_active(false)

	_fighter = fighter
	_is_ko = false
	if is_instance_valid(sub_viewport):
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sync_fighter_state(record)


func _sync_fighter_state(record: GladiatorRecord) -> void:
	if not is_instance_valid(_fighter):
		return
	_fighter.apply_live_stat_modifiers(record.max_hp, record.effective_damage, record.speed_multiplier)
	if record.is_ko and not _is_ko:
		_is_ko = true
		if _fighter.linear_velocity.length_squared() > 0.01:
			_cached_velocity = _fighter.linear_velocity
		_fighter.linear_velocity = Vector2.ZERO
		_fighter.freeze = true
		if is_instance_valid(_fighter.fighter_sprite):
			_fighter.fighter_sprite.modulate.a = 0.35
	elif not record.is_ko and _is_ko:
		_is_ko = false
		_fighter.freeze = false
		if _cached_velocity.length_squared() < 1.0:
			_cached_velocity = _build_initial_velocity(record.instance_id, record.speed_multiplier)
		_fighter.linear_velocity = _cached_velocity
		if is_instance_valid(_fighter.fighter_sprite):
			_fighter.fighter_sprite.modulate.a = 1.0
	elif not record.is_ko and is_instance_valid(_fighter.fighter_sprite):
		_fighter.fighter_sprite.modulate.a = 1.0


func _validate_scene_dependencies() -> bool:
	return (
		RequiredDependency.validate(fighter_scene, "GladiatorPen", "fighter_scene")
		and RequiredDependency.validate(sub_viewport, "GladiatorPen", "sub_viewport")
		and RequiredDependency.validate(camera, "GladiatorPen", "camera")
		and RequiredDependency.validate(fighter_mount, "GladiatorPen", "fighter_mount")
	)


func _build_initial_velocity(instance_id: String, speed_multiplier: float) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = instance_id.hash() ^ 0x51A7
	var quadrant: int = rng.randi_range(0, 3)
	var base_angle: float = rng.randf_range(0.55, 1.0)
	var angle: float = base_angle + float(quadrant) * (PI * 0.5)
	var speed: float = pen_bounce_speed * maxf(speed_multiplier, 0.1)
	return Vector2(cos(angle), sin(angle)) * speed


func _fit_floor_sprite() -> void:
	if not is_instance_valid(floor_sprite) or floor_sprite.texture == null:
		return
	var tex_size: Vector2 = floor_sprite.texture.get_size()
	if tex_size.x > 0.0 and tex_size.y > 0.0:
		floor_sprite.scale = Vector2(pen_size.x / tex_size.x, pen_size.y / tex_size.y)


func _fit_camera_to_viewport() -> void:
	if not is_instance_valid(sub_viewport) or not is_instance_valid(camera):
		return
	var vp_size: Vector2 = sub_viewport.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var target_size: Vector2 = pen_size + Vector2(20.0, 20.0)
	var fit_zoom: float = minf(vp_size.x / target_size.x, vp_size.y / target_size.y)
	if not is_equal_approx(camera.zoom.x, fit_zoom):
		camera.zoom = Vector2(fit_zoom, fit_zoom)
#endregion

#region Hit-Testing & Drag-and-Drop
static func is_world_point_on_fighter(world_point: Vector2, fighter_position: Vector2, pick_radius: float) -> bool:
	return pick_radius > 0.0 and world_point.distance_to(fighter_position) <= pick_radius


static func can_start_drag_at(
	can_drag: bool,
	world_point: Vector2,
	fighter_position: Vector2,
	pick_radius: float
) -> bool:
	return can_drag and is_world_point_on_fighter(world_point, fighter_position, pick_radius)


func get_fighter_pick_radius() -> float:
	var radius: float = DEFAULT_HITBOX_RADIUS
	if is_instance_valid(_fighter) and is_instance_valid(_fighter.appearance_component):
		radius = _fighter.appearance_component.get_hitbox_radius()
	return radius * drag_hit_padding


func is_local_point_on_fighter(local_pos: Vector2) -> bool:
	if not is_instance_valid(_fighter):
		return false
	var world_pos: Vector2 = _local_to_world(local_pos)
	return is_world_point_on_fighter(world_pos, _fighter.global_position, get_fighter_pick_radius())


func _local_to_world(local_pos: Vector2) -> Vector2:
	if not is_instance_valid(sub_viewport) or not is_instance_valid(camera):
		return Vector2.ZERO
	var vp_size: Vector2 = sub_viewport.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0 or size.x <= 1.0 or size.y <= 1.0:
		return Vector2.ZERO
	var vp_pos := Vector2(local_pos.x * (vp_size.x / size.x), local_pos.y * (vp_size.y / size.y))
	var centered: Vector2 = vp_pos - vp_size * 0.5
	var safe_zoom := Vector2(maxf(camera.zoom.x, 0.001), maxf(camera.zoom.y, 0.001))
	return camera.global_position + centered / safe_zoom


func _update_hover_cursor() -> void:
	var local_mouse: Vector2 = get_local_mouse_position()
	var inside_rect: bool = Rect2(Vector2.ZERO, size).has_point(local_mouse)
	if inside_rect and _can_drag and is_local_point_on_fighter(local_mouse):
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not _instance_id.is_empty():
			gladiator_selected.emit(_instance_id)


func _get_drag_data(at_position: Vector2) -> Variant:
	if _in_arena or _instance_id.is_empty() or not is_instance_valid(_fighter):
		return null
	var world_pos: Vector2 = _local_to_world(at_position)
	if not can_start_drag_at(_can_drag, world_pos, _fighter.global_position, get_fighter_pick_radius()):
		return null
	gladiator_selected.emit(_instance_id)
	set_drag_preview(_build_drag_preview())
	return {"type": "gladiator", "gladiator_id": _instance_id}


func _build_drag_preview() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if _preview_texture != null:
		var icon := TextureRect.new()
		icon.texture = _preview_texture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(38.0, 38.0)
		row.add_child(icon)
	var label := Label.new()
	label.text = _display_summary
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 1.0))
	row.add_child(label)
	return row


func get_fighter_node() -> Fighter:
	return _fighter
#endregion
