class_name EcaContactAttackAction
extends EcaAction
## Executes the owner fighter's built-in contact attack against the colliding target.
## Delegates damage, knockback and cooldown handling to FighterCollisionComponent.

#region Execution
func _perform(context: EcaContext) -> bool:
	if not context.has_live_owner() or not context.has_live_target():
		return false
	var collision: FighterCollisionComponent = context.owner_fighter.collision_component
	if not is_instance_valid(collision):
		return false
	var applied: int = collision.apply_contact_to_with_damage(context.target_fighter)
	if applied > 0:
		context.last_damage_dealt += applied
		context.last_knockback_applied += collision.get_last_knockback_applied()
	return applied > 0


func allows_post_death() -> bool:
	return false
#endregion
