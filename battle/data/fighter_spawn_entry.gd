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
@export var team_id: String = ""
@export var starting_health: int = -1
@export_range(0.1, 10.0, 0.05) var speed_multiplier: float = 1.0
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
	if speed_multiplier <= 0.0 or is_nan(speed_multiplier) or is_inf(speed_multiplier):
		errors.append("speed_multiplier must be finite and greater than zero")
	return errors
#endregion
