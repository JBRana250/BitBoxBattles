class_name Fighter
extends RigidBody2D
## High level coordinator and initialization of Fighter.
## Keeps optional minimum-speed floor so arena battles remain energetic.

#region Properties
@export_group("Configuration")
@export var profile: FighterProfile
@export var min_speed_floor: float = 0.0

@export_group("Components")
@export var fighter_sprite: Sprite2D
@export var health_component: FighterHealthComponent
@export var collision_component: FighterCollisionComponent
@export var death_component: FighterDeathComponent

var runtime_state: FighterRuntimeState
var battle_id: String = ""
var _initialized: bool = false
#endregion

#region Initialization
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
	if not health_component.initialize(runtime_state):
		return false
	if not collision_component.initialize(self):
		return false
	if not death_component.initialize(self, battle_id):
		return false
	return true


func _initialize_properties(fighter_profile: FighterProfile) -> void:
	profile = fighter_profile
	mass = runtime_state.mass
	collision_component.contact_cooldown_timer.wait_time = maxf(runtime_state.contact_cooldown, 0.001)
	fighter_sprite.texture = runtime_state.appearance_texture
#endregion

#region Physics & Commands
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if min_speed_floor <= 0.0 or not _initialized or runtime_state == null or not runtime_state.is_alive:
		return
	var speed: float = state.linear_velocity.length()
	if speed > 0.01 and speed < min_speed_floor:
		state.linear_velocity = state.linear_velocity.normalized() * min_speed_floor


func _disable_fighter() -> void:
	collision_layer = 0
	collision_mask = 0
	freeze = true
	set_physics_process(false)
#endregion
