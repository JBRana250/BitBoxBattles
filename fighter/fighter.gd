class_name Fighter
extends RigidBody2D
## High level coordinator and initialization of Fighter.
## Keeps optional minimum-speed floor so arena battles remain energetic.

#region Properties
@export_group("Configuration")
@export var profile: FighterProfile
@export var min_speed_floor: float = 0.0
@export var initial_team_id: String = ""
@export var initial_health: int = -1
@export var initial_speed_multiplier: float = 1.0

@export_group("Components")
@export var collision_shape: CollisionShape2D
@export var fighter_sprite: Sprite2D
@export var health_component: FighterHealthComponent
@export var collision_component: FighterCollisionComponent
@export var death_component: FighterDeathComponent
@export var state_machine_component: FighterStateMachineComponent
@export var appearance_component: FighterAppearanceComponent
@export var squash_stretch_component: FighterSquashStretchComponent
@export var hit_flash_component: FighterHitFlashComponent
@export var eca_runner_component: EcaRunnerComponent

var runtime_state: FighterRuntimeState
var battle_id: String = ""
var _initialized: bool = false
var _event_bus: BattleEventBus
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if profile == null:
		ProjectLog.error("Fighter", "Fighter '%s' has no profile assigned" % name)
		_disable_fighter()
		return
	if not initialize(profile):
		_disable_fighter()


func initialize(fighter_profile: FighterProfile) -> bool:
	if _initialized:
		ProjectLog.warning("Fighter", "Fighter '%s' was already initialized" % name)
		return false
	if not _validate_dependencies(fighter_profile):
		return false
	if not _initialize_sub_components(fighter_profile):
		return false

	_initialize_properties(fighter_profile)
	_initialized = true
	return true


func _validate_dependencies(fighter_profile: FighterProfile) -> bool:
	return (
		RequiredDependency.validate(fighter_profile, "Fighter", "profile")
		and RequiredDependency.validate(fighter_sprite, "Fighter", "fighter_sprite")
		and RequiredDependency.validate(health_component, "Fighter", "health_component")
		and RequiredDependency.validate(collision_component, "Fighter", "collision_component")
		and RequiredDependency.validate(death_component, "Fighter", "death_component")
	)


func _initialize_sub_components(fighter_profile: FighterProfile) -> bool:
	runtime_state = FighterRuntimeState.create_from_profile(fighter_profile)
	if runtime_state == null:
		return false
	runtime_state.apply_spawn_overrides(initial_team_id, initial_health, initial_speed_multiplier)
	if not health_component.initialize(runtime_state):
		return false
	if not collision_component.initialize(self):
		return false
	if not death_component.initialize(self, battle_id):
		return false
	if is_instance_valid(state_machine_component):
		if not state_machine_component.initialize(collision_component):
			return false
	if is_instance_valid(appearance_component):
		if not appearance_component.initialize(
			fighter_sprite,
			collision_shape,
			state_machine_component,
			runtime_state.appearance_texture,
			runtime_state.inactive_texture
		):
			return false
	if is_instance_valid(squash_stretch_component):
		if not squash_stretch_component.initialize(fighter_sprite, collision_component, appearance_component):
			return false
	if is_instance_valid(eca_runner_component):
		if not eca_runner_component.initialize(self, runtime_state.eca_events, battle_id, true):
			return false
	return true


func _initialize_properties(fighter_profile: FighterProfile) -> void:
	profile = fighter_profile
	mass = runtime_state.mass
	if runtime_state.contact_cooldown > 0.0:
		collision_component.contact_cooldown_timer.wait_time = runtime_state.contact_cooldown
	if not is_instance_valid(appearance_component):
		fighter_sprite.texture = runtime_state.appearance_texture
	if is_instance_valid(hit_flash_component):
		hit_flash_component.apply_team_outline(runtime_state.team_id)


func apply_live_stat_modifiers(
	new_max_health: int,
	new_contact_damage: int,
	new_speed_multiplier: float
) -> void:
	if runtime_state == null:
		return
	var prev_speed_mult: float = maxf(runtime_state.speed_multiplier, 0.1)
	runtime_state.apply_live_stat_modifiers(new_max_health, new_contact_damage, new_speed_multiplier)
	var ratio: float = runtime_state.speed_multiplier / prev_speed_mult
	if not is_equal_approx(ratio, 1.0) and linear_velocity.length_squared() > 0.01:
		linear_velocity *= ratio
	if is_instance_valid(health_component):
		health_component.emit_health_snapshot()


func set_battle_services(event_bus: BattleEventBus, roster_provider: Callable) -> void:
	cleanup_battle_services()
	_event_bus = event_bus
	if is_instance_valid(eca_runner_component):
		eca_runner_component.set_battle_services(event_bus, roster_provider)
	if _event_bus != null and is_instance_valid(state_machine_component):
		state_machine_component.state_changed.connect(_on_state_machine_changed)
		_emit_state_to_bus(state_machine_component.get_state())


func cleanup_battle_services() -> void:
	if is_instance_valid(state_machine_component) and state_machine_component.state_changed.is_connected(_on_state_machine_changed):
		state_machine_component.state_changed.disconnect(_on_state_machine_changed)
	_event_bus = null


func _exit_tree() -> void:
	cleanup_battle_services()
#endregion

#region Physics & State Bridge
func _on_state_machine_changed(new_state: FighterStateMachineComponent.State, _previous_state: FighterStateMachineComponent.State) -> void:
	_emit_state_to_bus(new_state)


func _emit_state_to_bus(state: FighterStateMachineComponent.State) -> void:
	if _event_bus != null:
		_event_bus.fighter_state_changed.emit(String(name), FighterStateMachineComponent.state_to_string(state))


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _initialized and is_instance_valid(collision_component):
		var contact_count: int = state.get_contact_count()
		for i: int in range(contact_count):
			var collider: Object = state.get_contact_collider_object(i)
			if collider == null:
				continue
			var contact_point: Vector2 = state.get_contact_local_position(i)
			var contact_normal: Vector2 = state.get_contact_local_normal(i)
			var collider_vel: Vector2 = state.get_contact_collider_velocity_at_position(i)
			var rel_speed: float = (state.linear_velocity - collider_vel).length()
			var is_wall: bool = (collider is Node) and ((collider as Node).is_in_group(&"arena_walls") or collider is StaticBody2D)
			collision_component.record_physics_contact(
				collider.get_instance_id(),
				contact_point,
				contact_normal,
				rel_speed,
				is_wall
			)
	if min_speed_floor <= 0.0 or not _initialized or runtime_state == null or not runtime_state.is_alive:
		return
	var effective_floor: float = min_speed_floor * maxf(runtime_state.speed_multiplier, 0.1)
	var speed: float = state.linear_velocity.length()
	if speed > 0.01 and speed < effective_floor:
		state.linear_velocity = state.linear_velocity.normalized() * effective_floor


func _disable_fighter() -> void:
	collision_layer = 0
	collision_mask = 0
	freeze = true
	set_physics_process(false)
#endregion
