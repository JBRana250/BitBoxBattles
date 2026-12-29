class_name EcaJsonSerializer
extends RefCounted
## Serializes and reconstructs EcaEvent, EcaAction and EcaCondition trees as JSON-compatible data.
## Validates type tags, enum values and numeric bounds so invalid files fail explicitly.

#region Constants
const TYPE_EVENT_BATTLE_START: String = "battle_start"
const TYPE_EVENT_COLLISION: String = "collision"
const TYPE_EVENT_DAMAGE_TAKEN: String = "damage_taken"
const TYPE_EVENT_DEATH: String = "death"
const TYPE_EVENT_REPEATING_TIMER: String = "repeating_timer"
const TYPE_EVENT_WALL_COLLISION: String = "wall_collision"

const TYPE_ACTION_ACCEL_DASH: String = "accel_dash"
const TYPE_ACTION_ENEMY_DASH: String = "enemy_dash"
const TYPE_ACTION_CONTACT_ATTACK: String = "contact_attack"
const TYPE_ACTION_DAMAGE: String = "damage"
const TYPE_ACTION_HEAL: String = "heal"
const TYPE_ACTION_IMPULSE: String = "impulse"
const TYPE_ACTION_HIT_SPARK: String = "hit_spark"
const TYPE_ACTION_WALL_GLOW: String = "wall_glow"
const TYPE_ACTION_SPEED_TRAIL: String = "speed_trail"
const TYPE_ACTION_HITSTOP: String = "hitstop"
const TYPE_ACTION_DEATH_SLOWDOWN: String = "death_slowdown"
const TYPE_ACTION_PLAY_SFX: String = "play_sfx"
const TYPE_ACTION_POST_DEATH_PULSE: String = "post_death_pulse"
const TYPE_ACTION_QUEUE_DELETE: String = "queue_delete"

const TYPE_COND_STATE: String = "state"
const TYPE_COND_HEALTH: String = "health"
const TYPE_COND_SPEED: String = "speed"
#endregion

#region Types
class DecodeResult extends RefCounted:
	var events: Array[EcaEvent] = []
	var resource: Resource
	var errors: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return errors.is_empty()
#endregion

#region Event Serialization
static func events_to_array(events: Array[EcaEvent]) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for ev: EcaEvent in events:
		if ev != null:
			output.append(event_to_dict(ev))
	return output


static func event_to_dict(ev: EcaEvent) -> Dictionary:
	var actions_data: Array[Dictionary] = []
	for action: EcaAction in ev.actions:
		if action != null:
			actions_data.append(action_to_dict(action))

	var data: Dictionary = {
		"type": EcaEvent.event_type_to_string(ev.get_event_type()),
		"event_id": ev.event_id,
		"enabled": ev.enabled,
		"origin": "built_in" if ev.origin == EcaEvent.Origin.BUILT_IN else "custom",
		"priority": ev.priority,
		"actions": actions_data,
	}
	if ev is EcaRepeatingTimerEvent:
		var timer_ev: EcaRepeatingTimerEvent = ev as EcaRepeatingTimerEvent
		data["interval_seconds"] = timer_ev.interval_seconds
		data["trigger_immediately"] = timer_ev.trigger_immediately
	return data


static func events_from_array(raw_events: Variant) -> DecodeResult:
	var result := DecodeResult.new()
	if not (raw_events is Array):
		result.errors.append("eca_events must be an array")
		return result
	var arr: Array = raw_events as Array
	for i: int in range(arr.size()):
		if not (arr[i] is Dictionary):
			result.errors.append("eca_events[%d] must be an object" % i)
			continue
		var ev_res: DecodeResult = event_from_dict(arr[i] as Dictionary, true)
		if not ev_res.is_valid():
			for err: String in ev_res.errors:
				result.errors.append("eca_events[%d]: %s" % [i, err])
			continue
		result.events.append(ev_res.resource as EcaEvent)
	return result


static func event_from_dict(data: Dictionary, require_actions: bool = false) -> DecodeResult:
	var result := DecodeResult.new()
	var ev_type: String = _read_string(data, "type", "", result.errors, true)
	if ev_type.is_empty():
		return result

	var ev: EcaEvent = null
	match ev_type:
		TYPE_EVENT_BATTLE_START:
			var trig := EcaTriggerEvent.new()
			trig.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
			ev = trig
		TYPE_EVENT_COLLISION:
			var trig := EcaTriggerEvent.new()
			trig.trigger_kind = EcaTriggerEvent.TriggerKind.COLLISION
			ev = trig
		TYPE_EVENT_DAMAGE_TAKEN:
			var trig := EcaTriggerEvent.new()
			trig.trigger_kind = EcaTriggerEvent.TriggerKind.DAMAGE_TAKEN
			ev = trig
		TYPE_EVENT_DEATH:
			var trig := EcaTriggerEvent.new()
			trig.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
			ev = trig
		TYPE_EVENT_WALL_COLLISION:
			var trig := EcaTriggerEvent.new()
			trig.trigger_kind = EcaTriggerEvent.TriggerKind.WALL_COLLISION
			ev = trig
		TYPE_EVENT_REPEATING_TIMER:
			var timer_ev := EcaRepeatingTimerEvent.new()
			timer_ev.interval_seconds = _read_finite_float(data, "interval_seconds", 0.5, result.errors)
			timer_ev.trigger_immediately = _read_bool(data, "trigger_immediately", false, result.errors)
			if timer_ev.interval_seconds <= 0.0:
				result.errors.append("interval_seconds must be greater than zero")
			ev = timer_ev
		_:
			result.errors.append("unknown event type '%s'" % ev_type)
			return result

	ev.event_id = _read_string(data, "event_id", "event", result.errors, true)
	ev.enabled = _read_bool(data, "enabled", true, result.errors)
	var origin_str: String = _read_string(data, "origin", "custom", result.errors, false)
	if origin_str == "built_in":
		ev.origin = EcaEvent.Origin.BUILT_IN
	elif origin_str == "custom":
		ev.origin = EcaEvent.Origin.CUSTOM
	else:
		result.errors.append("unknown origin '%s'" % origin_str)
	ev.priority = _read_int(data, "priority", 0, result.errors)

	if data.has("actions"):
		if not (data["actions"] is Array):
			result.errors.append("actions must be an array")
		else:
			var raw_actions: Array = data["actions"] as Array
			for i: int in range(raw_actions.size()):
				if not (raw_actions[i] is Dictionary):
					result.errors.append("actions[%d] must be an object" % i)
					continue
				var act_res: DecodeResult = action_from_dict(raw_actions[i] as Dictionary)
				if not act_res.is_valid():
					for err: String in act_res.errors:
						result.errors.append("actions[%d]: %s" % [i, err])
					continue
				ev.actions.append(act_res.resource as EcaAction)
	elif require_actions:
		result.errors.append("missing actions array")

	if result.errors.is_empty():
		result.resource = ev
	return result
#endregion

#region Action & Condition Serialization
static func action_to_dict(action: EcaAction) -> Dictionary:
	var conds_data: Array[Dictionary] = []
	for cond: EcaCondition in action.conditions:
		if cond != null:
			conds_data.append(condition_to_dict(cond))

	var data: Dictionary = {
		"action_id": action.action_id,
		"enabled": action.enabled,
		"conditions": conds_data,
	}
	if action is EcaAccelDashAction:
		var a: EcaAccelDashAction = action as EcaAccelDashAction
		data["type"] = TYPE_ACTION_ACCEL_DASH
		data["dash_speed"] = a.dash_speed
		data["max_speed"] = a.max_speed
		data["fallback_direction"] = vector2_to_dict(a.fallback_direction)
	elif action is EcaEnemyDashAction:
		var a: EcaEnemyDashAction = action as EcaEnemyDashAction
		data["type"] = TYPE_ACTION_ENEMY_DASH
		data["dash_speed"] = a.dash_speed
		data["max_speed"] = a.max_speed
	elif action is EcaContactAttackAction:
		data["type"] = TYPE_ACTION_CONTACT_ATTACK
	elif action is EcaDamageAction:
		var a: EcaDamageAction = action as EcaDamageAction
		data["type"] = TYPE_ACTION_DAMAGE
		data["target_mode"] = "self" if a.target_mode == EcaDamageAction.TargetMode.SELF else "target"
		data["amount"] = a.amount
		data["damage_variance"] = a.damage_variance
	elif action is EcaHealAction:
		var a: EcaHealAction = action as EcaHealAction
		data["type"] = TYPE_ACTION_HEAL
		data["target_mode"] = "self" if a.target_mode == EcaHealAction.TargetMode.SELF else "target"
		data["amount"] = a.amount
	elif action is EcaImpulseAction:
		var a: EcaImpulseAction = action as EcaImpulseAction
		data["type"] = TYPE_ACTION_IMPULSE
		data["target_mode"] = "self" if a.target_mode == EcaImpulseAction.TargetMode.SELF else "target"
		data["impulse_magnitude"] = a.impulse_magnitude
		data["direction"] = vector2_to_dict(a.direction)
	elif action is EcaHitSparkAction:
		var a: EcaHitSparkAction = action as EcaHitSparkAction
		data["type"] = TYPE_ACTION_HIT_SPARK
		data["use_owner_fighter_color"] = a.use_owner_fighter_color
		data["spark_color"] = color_to_dict(a.spark_color)
		data["opacity"] = a.opacity
		data["scale_multiplier"] = a.scale_multiplier
		data["scale_with_damage"] = a.scale_with_damage
		data["reference_damage"] = a.reference_damage
		data["min_damage_scale"] = a.min_damage_scale
		data["max_damage_scale"] = a.max_damage_scale
		data["require_damage_dealt"] = a.require_damage_dealt
	elif action is EcaWallGlowAction:
		var a: EcaWallGlowAction = action as EcaWallGlowAction
		data["type"] = TYPE_ACTION_WALL_GLOW
		data["use_owner_fighter_color"] = a.use_owner_fighter_color
		data["glow_color"] = color_to_dict(a.glow_color)
		data["intensity_multiplier"] = a.intensity_multiplier
		data["reference_speed"] = a.reference_speed
	elif action is EcaSpeedTrailAction:
		var a: EcaSpeedTrailAction = action as EcaSpeedTrailAction
		data["type"] = TYPE_ACTION_SPEED_TRAIL
		data["min_speed"] = a.min_speed
		data["max_speed"] = a.max_speed
		data["use_owner_fighter_color"] = a.use_owner_fighter_color
		data["trail_color"] = color_to_dict(a.trail_color)
		data["base_opacity"] = a.base_opacity
		data["base_duration"] = a.base_duration
		data["scale_multiplier"] = a.scale_multiplier
	elif action is EcaHitstopAction:
		var a: EcaHitstopAction = action as EcaHitstopAction
		data["type"] = TYPE_ACTION_HITSTOP
		data["base_duration"] = a.base_duration
		data["damage_duration_scale"] = a.damage_duration_scale
		data["knockback_duration_scale"] = a.knockback_duration_scale
		data["max_duration"] = a.max_duration
		data["time_scale"] = a.time_scale
		data["require_damage_dealt"] = a.require_damage_dealt
	elif action is EcaDeathSlowdownAction:
		var a: EcaDeathSlowdownAction = action as EcaDeathSlowdownAction
		data["type"] = TYPE_ACTION_DEATH_SLOWDOWN
		data["hold_seconds"] = a.hold_seconds
		data["ramp_seconds"] = a.ramp_seconds
		data["slow_time_scale"] = a.slow_time_scale
	elif action is EcaPlaySfxAction:
		var a: EcaPlaySfxAction = action as EcaPlaySfxAction
		data["type"] = TYPE_ACTION_PLAY_SFX
		data["sfx_id"] = a.sfx_id
		data["volume_db"] = a.volume_db
		data["pitch_scale"] = a.pitch_scale
		data["damage_mode"] = _sfx_damage_mode_to_string(a.damage_mode)
		data["big_hit_threshold"] = a.big_hit_threshold
	elif action is EcaPostDeathPulseAction:
		data["type"] = TYPE_ACTION_POST_DEATH_PULSE
	elif action is EcaQueueDeleteAction:
		data["type"] = TYPE_ACTION_QUEUE_DELETE
	else:
		ProjectLog.error("EcaJsonSerializer", "Unsupported action type for action_id '%s'" % action.action_id)
		data["type"] = "unknown"
	return data


static func action_from_dict(data: Dictionary) -> DecodeResult:
	var result := DecodeResult.new()
	var act_type: String = _read_string(data, "type", "", result.errors, true)
	if act_type.is_empty():
		return result

	var action: EcaAction = null
	match act_type:
		TYPE_ACTION_ACCEL_DASH:
			var a := EcaAccelDashAction.new()
			a.dash_speed = _read_finite_float(data, "dash_speed", 180.0, result.errors)
			a.max_speed = _read_finite_float(data, "max_speed", 650.0, result.errors)
			a.fallback_direction = _read_vector2(data, "fallback_direction", Vector2.RIGHT, result.errors)
			action = a
		TYPE_ACTION_ENEMY_DASH:
			var a := EcaEnemyDashAction.new()
			a.dash_speed = _read_finite_float(data, "dash_speed", 220.0, result.errors)
			a.max_speed = _read_finite_float(data, "max_speed", 650.0, result.errors)
			action = a
		TYPE_ACTION_CONTACT_ATTACK:
			action = EcaContactAttackAction.new()
		TYPE_ACTION_DAMAGE:
			var a := EcaDamageAction.new()
			var mode_str: String = _read_string(data, "target_mode", "target", result.errors, false)
			if mode_str == "self":
				a.target_mode = EcaDamageAction.TargetMode.SELF
			elif mode_str == "target":
				a.target_mode = EcaDamageAction.TargetMode.TARGET
			else:
				result.errors.append("invalid damage target_mode '%s'" % mode_str)
			a.amount = _read_int(data, "amount", 10, result.errors)
			a.damage_variance = clampf(_read_finite_float(data, "damage_variance", 0.0, result.errors), 0.0, 0.9)
			action = a
		TYPE_ACTION_HEAL:
			var a := EcaHealAction.new()
			var mode_str: String = _read_string(data, "target_mode", "self", result.errors, false)
			if mode_str == "self":
				a.target_mode = EcaHealAction.TargetMode.SELF
			elif mode_str == "target":
				a.target_mode = EcaHealAction.TargetMode.TARGET
			else:
				result.errors.append("invalid heal target_mode '%s'" % mode_str)
			a.amount = _read_int(data, "amount", 10, result.errors)
			action = a
		TYPE_ACTION_IMPULSE:
			var a := EcaImpulseAction.new()
			var mode_str: String = _read_string(data, "target_mode", "target", result.errors, false)
			if mode_str == "self":
				a.target_mode = EcaImpulseAction.TargetMode.SELF
			elif mode_str == "target":
				a.target_mode = EcaImpulseAction.TargetMode.TARGET
			else:
				result.errors.append("invalid impulse target_mode '%s'" % mode_str)
			a.impulse_magnitude = _read_finite_float(data, "impulse_magnitude", 150.0, result.errors)
			a.direction = _read_vector2(data, "direction", Vector2.ZERO, result.errors)
			action = a
		TYPE_ACTION_HIT_SPARK:
			var a := EcaHitSparkAction.new()
			var spark_color_key: String = "use_owner_fighter_color" if data.has("use_owner_fighter_color") else "use_owner_health_bar_color"
			a.use_owner_fighter_color = _read_bool(data, spark_color_key, true, result.errors)
			a.spark_color = _read_color(data, "spark_color", Color(1.0, 0.2, 0.2, 0.5), result.errors)
			a.opacity = _read_finite_float(data, "opacity", 0.5, result.errors)
			a.scale_multiplier = _read_finite_float(data, "scale_multiplier", 1.0, result.errors)
			a.scale_with_damage = _read_bool(data, "scale_with_damage", true, result.errors)
			a.reference_damage = _read_finite_float(data, "reference_damage", 15.0, result.errors)
			a.min_damage_scale = _read_finite_float(data, "min_damage_scale", 0.65, result.errors)
			a.max_damage_scale = _read_finite_float(data, "max_damage_scale", 2.25, result.errors)
			a.require_damage_dealt = _read_bool(data, "require_damage_dealt", true, result.errors)
			action = a
		TYPE_ACTION_WALL_GLOW:
			var a := EcaWallGlowAction.new()
			var glow_color_key: String = "use_owner_fighter_color" if data.has("use_owner_fighter_color") else "use_owner_health_bar_color"
			a.use_owner_fighter_color = _read_bool(data, glow_color_key, true, result.errors)
			a.glow_color = _read_color(data, "glow_color", Color(0.56, 0.77, 1.0, 1.0), result.errors)
			a.intensity_multiplier = _read_finite_float(data, "intensity_multiplier", 1.0, result.errors)
			a.reference_speed = _read_finite_float(data, "reference_speed", 320.0, result.errors)
			action = a
		TYPE_ACTION_SPEED_TRAIL:
			var a := EcaSpeedTrailAction.new()
			a.min_speed = _read_finite_float(data, "min_speed", 220.0, result.errors)
			a.max_speed = _read_finite_float(data, "max_speed", 900.0, result.errors)
			a.use_owner_fighter_color = _read_bool(data, "use_owner_fighter_color", true, result.errors)
			a.trail_color = _read_color(data, "trail_color", Color(0.56, 0.77, 1.0, 1.0), result.errors)
			a.base_opacity = _read_finite_float(data, "base_opacity", 0.32, result.errors)
			a.base_duration = _read_finite_float(data, "base_duration", 0.22, result.errors)
			a.scale_multiplier = _read_finite_float(data, "scale_multiplier", 1.0, result.errors)
			action = a
		TYPE_ACTION_HITSTOP:
			var a := EcaHitstopAction.new()
			a.base_duration = _read_finite_float(data, "base_duration", 0.025, result.errors)
			a.damage_duration_scale = _read_finite_float(data, "damage_duration_scale", 0.0022, result.errors)
			a.knockback_duration_scale = _read_finite_float(data, "knockback_duration_scale", 0.00018, result.errors)
			a.max_duration = _read_finite_float(data, "max_duration", 0.14, result.errors)
			a.time_scale = _read_finite_float(data, "time_scale", 0.05, result.errors)
			a.require_damage_dealt = _read_bool(data, "require_damage_dealt", true, result.errors)
			action = a
		TYPE_ACTION_DEATH_SLOWDOWN:
			var a := EcaDeathSlowdownAction.new()
			a.hold_seconds = _read_finite_float(data, "hold_seconds", 0.28, result.errors)
			a.ramp_seconds = _read_finite_float(data, "ramp_seconds", 0.55, result.errors)
			a.slow_time_scale = _read_finite_float(data, "slow_time_scale", 0.12, result.errors)
			action = a
		TYPE_ACTION_PLAY_SFX:
			var a := EcaPlaySfxAction.new()
			a.sfx_id = _read_string(data, "sfx_id", "collision", result.errors, true)
			a.volume_db = _read_finite_float(data, "volume_db", 0.0, result.errors)
			a.pitch_scale = _read_finite_float(data, "pitch_scale", 1.0, result.errors)
			var dm_str: String = _read_string(data, "damage_mode", "any", result.errors, false)
			var parsed_dm: int = _string_to_sfx_damage_mode(dm_str)
			if parsed_dm < 0:
				result.errors.append("invalid play_sfx damage_mode '%s'" % dm_str)
			else:
				a.damage_mode = parsed_dm as EcaPlaySfxAction.DamageMode
			a.big_hit_threshold = _read_int(data, "big_hit_threshold", 20, result.errors)
			action = a
		TYPE_ACTION_POST_DEATH_PULSE:
			action = EcaPostDeathPulseAction.new()
		TYPE_ACTION_QUEUE_DELETE:
			action = EcaQueueDeleteAction.new()
		_:
			result.errors.append("unknown action type '%s'" % act_type)
			return result

	action.action_id = _read_string(data, "action_id", "action", result.errors, false)
	action.enabled = _read_bool(data, "enabled", true, result.errors)

	if data.has("conditions"):
		if not (data["conditions"] is Array):
			result.errors.append("conditions must be an array")
		else:
			var raw_conds: Array = data["conditions"] as Array
			for i: int in range(raw_conds.size()):
				if not (raw_conds[i] is Dictionary):
					result.errors.append("conditions[%d] must be an object" % i)
					continue
				var cond_res: DecodeResult = condition_from_dict(raw_conds[i] as Dictionary)
				if not cond_res.is_valid():
					for err: String in cond_res.errors:
						result.errors.append("conditions[%d]: %s" % [i, err])
					continue
				action.conditions.append(cond_res.resource as EcaCondition)

	if result.errors.is_empty():
		result.resource = action
	return result


static func condition_to_dict(condition: EcaCondition) -> Dictionary:
	if condition is EcaStateCondition:
		var c: EcaStateCondition = condition as EcaStateCondition
		return {
			"type": TYPE_COND_STATE,
			"required_state": "active" if c.required_state == FighterStateMachineComponent.State.ACTIVE else "inactive",
		}
	if condition is EcaHealthCondition:
		var c: EcaHealthCondition = condition as EcaHealthCondition
		return {
			"type": TYPE_COND_HEALTH,
			"comparison": _comparison_to_string(c.comparison),
			"threshold": c.threshold,
			"use_ratio": c.use_ratio,
		}
	if condition is EcaSpeedCondition:
		var c: EcaSpeedCondition = condition as EcaSpeedCondition
		return {
			"type": TYPE_COND_SPEED,
			"comparison": _speed_comparison_to_string(c.comparison),
			"threshold": c.threshold,
		}
	ProjectLog.error("EcaJsonSerializer", "Unsupported condition type")
	return {"type": "unknown"}


static func condition_from_dict(data: Dictionary) -> DecodeResult:
	var result := DecodeResult.new()
	var cond_type: String = _read_string(data, "type", "", result.errors, true)
	if cond_type.is_empty():
		return result

	match cond_type:
		TYPE_COND_STATE:
			var c := EcaStateCondition.new()
			var state_str: String = _read_string(data, "required_state", "active", result.errors, false)
			if state_str == "active":
				c.required_state = FighterStateMachineComponent.State.ACTIVE
			elif state_str == "inactive":
				c.required_state = FighterStateMachineComponent.State.INACTIVE
			else:
				result.errors.append("invalid required_state '%s'" % state_str)
			if result.errors.is_empty():
				result.resource = c
		TYPE_COND_HEALTH:
			var c := EcaHealthCondition.new()
			var cmp_str: String = _read_string(data, "comparison", "less_or_equal", result.errors, false)
			var parsed_cmp: int = _string_to_comparison(cmp_str)
			if parsed_cmp < 0:
				result.errors.append("invalid comparison '%s'" % cmp_str)
			else:
				c.comparison = parsed_cmp as EcaHealthCondition.Comparison
			c.threshold = _read_finite_float(data, "threshold", 0.5, result.errors)
			c.use_ratio = _read_bool(data, "use_ratio", true, result.errors)
			for err: String in c.validate():
				result.errors.append(err)
			if result.errors.is_empty():
				result.resource = c
		TYPE_COND_SPEED:
			var c := EcaSpeedCondition.new()
			var cmp_str: String = _read_string(data, "comparison", "greater_or_equal", result.errors, false)
			var parsed_cmp: int = _string_to_speed_comparison(cmp_str)
			if parsed_cmp < 0:
				result.errors.append("invalid speed comparison '%s'" % cmp_str)
			else:
				c.comparison = parsed_cmp as EcaSpeedCondition.Comparison
			c.threshold = _read_finite_float(data, "threshold", 220.0, result.errors)
			for err: String in c.validate():
				result.errors.append(err)
			if result.errors.is_empty():
				result.resource = c
		_:
			result.errors.append("unknown condition type '%s'" % cond_type)
	return result
#endregion

#region Primitive Helpers
static func vector2_to_dict(vec: Vector2) -> Dictionary:
	return {"x": vec.x, "y": vec.y}


static func color_to_dict(color: Color) -> Dictionary:
	return {"r": color.r, "g": color.g, "b": color.b, "a": color.a}


static func _read_color(data: Dictionary, key: String, default_value: Color, errors: PackedStringArray) -> Color:
	if not data.has(key):
		return default_value
	if not (data[key] is Dictionary):
		errors.append("'%s' must be an object with r, g, b, a" % key)
		return default_value
	var d: Dictionary = data[key] as Dictionary
	return Color(
		_read_finite_float(d, "r", default_value.r, errors),
		_read_finite_float(d, "g", default_value.g, errors),
		_read_finite_float(d, "b", default_value.b, errors),
		_read_finite_float(d, "a", default_value.a, errors)
	)


static func _read_vector2(data: Dictionary, key: String, default_value: Vector2, errors: PackedStringArray) -> Vector2:
	if not data.has(key):
		return default_value
	if not (data[key] is Dictionary):
		errors.append("'%s' must be an object with x and y" % key)
		return default_value
	var d: Dictionary = data[key] as Dictionary
	var vx: float = _read_finite_float(d, "x", default_value.x, errors)
	var vy: float = _read_finite_float(d, "y", default_value.y, errors)
	return Vector2(vx, vy)


static func _read_string(data: Dictionary, key: String, default_value: String, errors: PackedStringArray, required: bool) -> String:
	if not data.has(key):
		if required:
			errors.append("missing required string field '%s'" % key)
		return default_value
	if not (data[key] is String):
		errors.append("field '%s' must be a string" % key)
		return default_value
	var value: String = str(data[key])
	if required and value.strip_edges().is_empty():
		errors.append("field '%s' must not be empty" % key)
	return value


static func _read_bool(data: Dictionary, key: String, default_value: bool, errors: PackedStringArray) -> bool:
	if not data.has(key):
		return default_value
	if not (data[key] is bool):
		errors.append("field '%s' must be a boolean" % key)
		return default_value
	return bool(data[key])


static func _read_int(data: Dictionary, key: String, default_value: int, errors: PackedStringArray) -> int:
	if not data.has(key):
		return default_value
	var raw: Variant = data[key]
	if raw is int:
		return int(raw)
	if raw is float:
		var f: float = float(raw)
		if is_nan(f) or is_inf(f):
			errors.append("field '%s' must be a finite integer" % key)
			return default_value
		return int(round(f))
	errors.append("field '%s' must be an integer" % key)
	return default_value


static func _read_finite_float(data: Dictionary, key: String, default_value: float, errors: PackedStringArray) -> float:
	if not data.has(key):
		return default_value
	var raw: Variant = data[key]
	if not (raw is int or raw is float):
		errors.append("field '%s' must be a number" % key)
		return default_value
	var f: float = float(raw)
	if is_nan(f) or is_inf(f):
		errors.append("field '%s' must be finite" % key)
		return default_value
	return f


static func _comparison_to_string(cmp: EcaHealthCondition.Comparison) -> String:
	match cmp:
		EcaHealthCondition.Comparison.LESS_THAN:
			return "less_than"
		EcaHealthCondition.Comparison.LESS_OR_EQUAL:
			return "less_or_equal"
		EcaHealthCondition.Comparison.GREATER_THAN:
			return "greater_than"
		EcaHealthCondition.Comparison.GREATER_OR_EQUAL:
			return "greater_or_equal"
		EcaHealthCondition.Comparison.EQUAL:
			return "equal"
	return "less_or_equal"


static func _string_to_comparison(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"less_than":
			return EcaHealthCondition.Comparison.LESS_THAN
		"less_or_equal":
			return EcaHealthCondition.Comparison.LESS_OR_EQUAL
		"greater_than":
			return EcaHealthCondition.Comparison.GREATER_THAN
		"greater_or_equal":
			return EcaHealthCondition.Comparison.GREATER_OR_EQUAL
		"equal":
			return EcaHealthCondition.Comparison.EQUAL
	return -1


static func _speed_comparison_to_string(cmp: EcaSpeedCondition.Comparison) -> String:
	match cmp:
		EcaSpeedCondition.Comparison.GREATER_OR_EQUAL:
			return "greater_or_equal"
		EcaSpeedCondition.Comparison.GREATER_THAN:
			return "greater_than"
		EcaSpeedCondition.Comparison.LESS_OR_EQUAL:
			return "less_or_equal"
		EcaSpeedCondition.Comparison.LESS_THAN:
			return "less_than"
	return "greater_or_equal"


static func _string_to_speed_comparison(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"greater_or_equal":
			return EcaSpeedCondition.Comparison.GREATER_OR_EQUAL
		"greater_than":
			return EcaSpeedCondition.Comparison.GREATER_THAN
		"less_or_equal":
			return EcaSpeedCondition.Comparison.LESS_OR_EQUAL
		"less_than":
			return EcaSpeedCondition.Comparison.LESS_THAN
	return -1


static func _sfx_damage_mode_to_string(mode: EcaPlaySfxAction.DamageMode) -> String:
	match mode:
		EcaPlaySfxAction.DamageMode.ANY:
			return "any"
		EcaPlaySfxAction.DamageMode.NO_DAMAGE_ONLY:
			return "no_damage_only"
		EcaPlaySfxAction.DamageMode.NORMAL_HIT_ONLY:
			return "normal_hit_only"
		EcaPlaySfxAction.DamageMode.BIG_HIT_ONLY:
			return "big_hit_only"
	return "any"


static func _string_to_sfx_damage_mode(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"any":
			return EcaPlaySfxAction.DamageMode.ANY
		"no_damage_only":
			return EcaPlaySfxAction.DamageMode.NO_DAMAGE_ONLY
		"normal_hit_only":
			return EcaPlaySfxAction.DamageMode.NORMAL_HIT_ONLY
		"big_hit_only":
			return EcaPlaySfxAction.DamageMode.BIG_HIT_ONLY
	return -1
#endregion
