class_name FighterSpawnEntry
extends Resource
## Immutable spawn configuration pairing a fighter profile with arena placement.
## Keeps position, rotation and initial velocity out of saved FighterProfile data.

#region Properties
@export var fighter_id: String = ""
@export var profile: FighterProfile
@export var spawn_position: Vector2 = Vector2.ZERO
@export var spawn_rotation: float = 0.0
@export var initial_velocity: Vector2 = Vector2.ZERO
#endregion

#region Validation
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if fighter_id.strip_edges().is_empty():
		errors.append("fighter_id must not be empty")
	if profile == null:
		errors.append("profile is required")
	else:
		var profile_errors := profile.validate()
		for err: String in profile_errors:
			errors.append("profile: %s" % err)
	return errors
#endregion
