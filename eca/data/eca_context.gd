class_name EcaContext
extends RefCounted
## Typed execution context passed to ECA conditions and actions.
## Separates live fighter references from surviving post-death snapshot data.

#region Properties
var battle_id: String = ""
var owner_fighter: Fighter
var owner_fighter_id: String = ""
var target_fighter: Fighter
var death_snapshot: FighterDeathSnapshot
var event_bus: BattleEventBus
var event_type: int = 0
var delta_seconds: float = 0.0
var damage_amount: int = 0
var last_damage_dealt: int = 0
var last_knockback_applied: float = 0.0
var contact_point: Vector2 = Vector2.ZERO
var contact_normal: Vector2 = Vector2.UP
var has_contact_point: bool = false
var impact_speed: float = 0.0
var is_wall_contact: bool = false
var is_post_death: bool = false
var is_post_battle: bool = false
var execution_depth: int = 0
var roster_provider: Callable = Callable()
#endregion

#region Factory Methods
static func for_fighter(
	fighter: Fighter,
	p_event_type: int,
	p_battle_id: String = "",
	p_event_bus: BattleEventBus = null,
	p_roster_provider: Callable = Callable(),
	p_target: Fighter = null,
	p_delta_seconds: float = 0.0,
	p_damage_amount: int = 0,
	p_depth: int = 0
) -> EcaContext:
	var context := EcaContext.new()
	context.owner_fighter = fighter
	context.owner_fighter_id = String(fighter.name) if is_instance_valid(fighter) else ""
	context.target_fighter = p_target
	context.event_type = p_event_type
	context.battle_id = p_battle_id
	context.event_bus = p_event_bus
	context.roster_provider = p_roster_provider
	context.delta_seconds = p_delta_seconds
	context.damage_amount = p_damage_amount
	context.is_post_death = false
	context.execution_depth = p_depth
	return context


static func for_death_snapshot(
	snapshot: FighterDeathSnapshot,
	p_event_bus: BattleEventBus = null,
	p_roster_provider: Callable = Callable(),
	p_depth: int = 0
) -> EcaContext:
	var context := EcaContext.new()
	context.death_snapshot = snapshot
	if snapshot != null:
		context.battle_id = snapshot.battle_id
		context.owner_fighter_id = snapshot.fighter_id
	context.event_type = EcaEvent.EventType.DEATH
	context.event_bus = p_event_bus
	context.roster_provider = p_roster_provider
	context.is_post_death = true
	context.execution_depth = p_depth
	return context
#endregion

#region Queries
func has_live_owner() -> bool:
	return not is_post_death and is_instance_valid(owner_fighter) and owner_fighter.runtime_state != null and owner_fighter.runtime_state.is_alive


func has_live_target() -> bool:
	return is_instance_valid(target_fighter) and target_fighter.runtime_state != null and target_fighter.runtime_state.is_alive


func get_owner_position() -> Vector2:
	if is_instance_valid(owner_fighter):
		return owner_fighter.global_position
	if death_snapshot != null:
		return death_snapshot.death_position
	return Vector2.ZERO


func get_owner_health() -> int:
	if is_instance_valid(owner_fighter) and owner_fighter.runtime_state != null:
		return owner_fighter.runtime_state.current_health
	if death_snapshot != null:
		return death_snapshot.final_health
	return 0


func get_owner_max_health() -> int:
	if is_instance_valid(owner_fighter) and owner_fighter.runtime_state != null:
		return owner_fighter.runtime_state.max_health
	if death_snapshot != null:
		return death_snapshot.max_health
	return 0


func get_closest_enemy() -> Fighter:
	if not has_live_owner() or not roster_provider.is_valid():
		return null
	var candidates_variant: Variant = roster_provider.call(owner_fighter)
	if not (candidates_variant is Array):
		return null
	var candidates: Array = candidates_variant as Array
	var origin: Vector2 = owner_fighter.global_position
	var closest: Fighter = null
	var closest_dist_sq: float = INF
	for entry_variant: Variant in candidates:
		if not (entry_variant is Fighter):
			continue
		var candidate: Fighter = entry_variant as Fighter
		if candidate == owner_fighter or not is_instance_valid(candidate):
			continue
		if candidate.runtime_state == null or not candidate.runtime_state.is_alive:
			continue
		var dist_sq: float = origin.distance_squared_to(candidate.global_position)
		if dist_sq < closest_dist_sq:
			closest_dist_sq = dist_sq
			closest = candidate
	return closest
#endregion
