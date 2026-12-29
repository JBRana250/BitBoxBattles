class_name EcaCondition
extends Resource
## Base resource contract for ECA condition definitions.
## Subclasses evaluate typed EcaContext state without mutating profiles or fighters.

#region Interface
func evaluate(_context: EcaContext) -> bool:
	return true


func allows_post_death() -> bool:
	return false


func validate() -> PackedStringArray:
	return PackedStringArray()
#endregion
