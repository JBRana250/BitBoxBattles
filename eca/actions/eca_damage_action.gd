class_name EcaDamageAction
extends EcaAction
## Applies configured damage to either the owner fighter or colliding target fighter.

#region Types
enum TargetMode {
	SELF,
	TARGET,
}
#endregion

#region Properties
@export var target_mode: TargetMode = TargetMode.TARGET
@export_range(0, 100000, 1) var amount: int = 10
@export_range(0.0, 0.9, 0.01) var damage_variance: float = 0.0
#endregion

#region Execution
func _perform(context: EcaContext) -> bool:
	if context.is_post_death or amount <= 0:
		return false
	var recipient: Fighter = _resolve_recipient(context)
	if not is_instance_valid(recipient) or recipient.health_component == null:
		return false
	var rolled_damage: int = FighterCollisionComponent.roll_damage(amount, damage_variance)
	var attacker_color := Color(-1.0, -1.0, -1.0, 1.0)
	var attacker_id: String = ""
	if target_mode == TargetMode.TARGET and context.has_live_owner():
		attacker_color = context.owner_fighter.runtime_state.fighter_color
		attacker_id = String(context.owner_fighter.name)
	var applied: int = recipient.health_component.take_damage(rolled_damage, attacker_color, attacker_id)
	if applied > 0:
		context.last_damage_dealt += applied
	return applied > 0


func _resolve_recipient(context: EcaContext) -> Fighter:
	if target_mode == TargetMode.SELF:
		return context.owner_fighter if context.has_live_owner() else null
	return context.target_fighter if context.has_live_target() else null


func allows_post_death() -> bool:
	return false


func _validate_action() -> PackedStringArray:
	var errors := PackedStringArray()
	if amount < 0:
		errors.append("amount must not be negative")
	if damage_variance < 0.0 or damage_variance > 0.9:
		errors.append("damage_variance must be between 0.0 and 0.9")
	return errors
#endregion
