class_name EcaNodeCatalog
extends RefCounted
## Registry of all supported ECA node types for the Fighter Creator workspace.
## Maps catalog kind IDs to display labels, colors and default ECA resource instances.

#region Constants
const COLOR_ACTION_FLOW: Color = Color(0.561, 0.773, 1.0, 1.0)
const COLOR_CONDITION_GATE: Color = Color(0.965, 0.827, 0.545, 1.0)

const KIND_EVENT_BATTLE_START: String = "event_battle_start"
const KIND_EVENT_COLLISION: String = "event_collision"
const KIND_EVENT_DAMAGE_TAKEN: String = "event_damage_taken"
const KIND_EVENT_DEATH: String = "event_death"
const KIND_EVENT_REPEATING_TIMER: String = "event_repeating_timer"
const KIND_EVENT_WALL_COLLISION: String = "event_wall_collision"

const KIND_ACTION_ACCEL_DASH: String = "action_accel_dash"
const KIND_ACTION_ENEMY_DASH: String = "action_enemy_dash"
const KIND_ACTION_CONTACT_ATTACK: String = "action_contact_attack"
const KIND_ACTION_DAMAGE: String = "action_damage"
const KIND_ACTION_HEAL: String = "action_heal"
const KIND_ACTION_IMPULSE: String = "action_impulse"
const KIND_ACTION_HIT_SPARK: String = "action_hit_spark"
const KIND_ACTION_WALL_GLOW: String = "action_wall_glow"
const KIND_ACTION_SPEED_TRAIL: String = "action_speed_trail"
const KIND_ACTION_HITSTOP: String = "action_hitstop"
const KIND_ACTION_PLAY_SFX: String = "action_play_sfx"
const KIND_ACTION_POST_DEATH_PULSE: String = "action_post_death_pulse"
const KIND_ACTION_QUEUE_DELETE: String = "action_queue_delete"

const KIND_COND_STATE: String = "cond_state"
const KIND_COND_HEALTH: String = "cond_health"
const KIND_COND_SPEED: String = "cond_speed"
#endregion

#region Catalog Listings
static func get_event_entries() -> Array[Dictionary]:
	return [
		{"kind": KIND_EVENT_REPEATING_TIMER, "label": "Repeating Timer"},
		{"kind": KIND_EVENT_BATTLE_START, "label": "Battle Start"},
		{"kind": KIND_EVENT_COLLISION, "label": "Collision"},
		{"kind": KIND_EVENT_WALL_COLLISION, "label": "Wall Collision"},
		{"kind": KIND_EVENT_DAMAGE_TAKEN, "label": "Damage Taken"},
		{"kind": KIND_EVENT_DEATH, "label": "Death (Post-Death Safe)"},
	]


static func get_action_entries() -> Array[Dictionary]:
	return [
		{"kind": KIND_ACTION_ACCEL_DASH, "label": "Accel Dash"},
		{"kind": KIND_ACTION_ENEMY_DASH, "label": "Enemy Dash"},
		{"kind": KIND_ACTION_CONTACT_ATTACK, "label": "Contact Attack"},
		{"kind": KIND_ACTION_DAMAGE, "label": "Damage"},
		{"kind": KIND_ACTION_HEAL, "label": "Heal"},
		{"kind": KIND_ACTION_IMPULSE, "label": "Impulse"},
		{"kind": KIND_ACTION_HIT_SPARK, "label": "Hit Spark VFX"},
		{"kind": KIND_ACTION_WALL_GLOW, "label": "Wall Glow VFX"},
		{"kind": KIND_ACTION_SPEED_TRAIL, "label": "Speed Trail VFX"},
		{"kind": KIND_ACTION_HITSTOP, "label": "Hitstop"},
		{"kind": KIND_ACTION_PLAY_SFX, "label": "Play SFX"},
		{"kind": KIND_ACTION_POST_DEATH_PULSE, "label": "Post-Death Pulse"},
		{"kind": KIND_ACTION_QUEUE_DELETE, "label": "Queue Delete"},
	]


static func get_condition_entries() -> Array[Dictionary]:
	return [
		{"kind": KIND_COND_STATE, "label": "Fighter State"},
		{"kind": KIND_COND_HEALTH, "label": "Health Check"},
		{"kind": KIND_COND_SPEED, "label": "Speed Check"},
	]


static func get_display_title(kind: String) -> String:
	for entry: Dictionary in get_event_entries():
		if str(entry["kind"]) == kind:
			return "EVENT · %s" % str(entry["label"])
	for entry: Dictionary in get_action_entries():
		if str(entry["kind"]) == kind:
			return "ACTION · %s" % str(entry["label"])
	for entry: Dictionary in get_condition_entries():
		if str(entry["kind"]) == kind:
			return "COND · %s" % str(entry["label"])
	return kind
#endregion

#region Factory & Inference
static func get_category_for_kind(kind: String) -> EcaNodeDefinition.Category:
	if kind.begins_with("event_"):
		return EcaNodeDefinition.Category.EVENT
	if kind.begins_with("action_"):
		return EcaNodeDefinition.Category.ACTION
	return EcaNodeDefinition.Category.CONDITION


static func create_default_resource(kind: String, suggested_id: String = "") -> Resource:
	match kind:
		KIND_EVENT_BATTLE_START:
			var ev := EcaTriggerEvent.new()
			ev.trigger_kind = EcaTriggerEvent.TriggerKind.BATTLE_START
			ev.event_id = suggested_id if not suggested_id.is_empty() else "on_battle_start"
			return ev
		KIND_EVENT_COLLISION:
			var ev := EcaTriggerEvent.new()
			ev.trigger_kind = EcaTriggerEvent.TriggerKind.COLLISION
			ev.event_id = suggested_id if not suggested_id.is_empty() else "on_collision"
			return ev
		KIND_EVENT_DAMAGE_TAKEN:
			var ev := EcaTriggerEvent.new()
			ev.trigger_kind = EcaTriggerEvent.TriggerKind.DAMAGE_TAKEN
			ev.event_id = suggested_id if not suggested_id.is_empty() else "on_damage_taken"
			return ev
		KIND_EVENT_DEATH:
			var ev := EcaTriggerEvent.new()
			ev.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
			ev.event_id = suggested_id if not suggested_id.is_empty() else "on_death"
			return ev
		KIND_EVENT_WALL_COLLISION:
			var ev := EcaTriggerEvent.new()
			ev.trigger_kind = EcaTriggerEvent.TriggerKind.WALL_COLLISION
			ev.event_id = suggested_id if not suggested_id.is_empty() else "on_wall_collision"
			return ev
		KIND_EVENT_REPEATING_TIMER:
			var ev := EcaRepeatingTimerEvent.new()
			ev.interval_seconds = 0.5
			ev.event_id = suggested_id if not suggested_id.is_empty() else "timer_event"
			return ev
		KIND_ACTION_ACCEL_DASH:
			var act := EcaAccelDashAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "accel_dash"
			return act
		KIND_ACTION_ENEMY_DASH:
			var act := EcaEnemyDashAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "enemy_dash"
			return act
		KIND_ACTION_CONTACT_ATTACK:
			var act := EcaContactAttackAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "contact_attack"
			return act
		KIND_ACTION_DAMAGE:
			var act := EcaDamageAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "damage"
			return act
		KIND_ACTION_HEAL:
			var act := EcaHealAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "heal"
			return act
		KIND_ACTION_IMPULSE:
			var act := EcaImpulseAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "impulse"
			return act
		KIND_ACTION_HIT_SPARK:
			var act := EcaHitSparkAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "hit_spark"
			return act
		KIND_ACTION_WALL_GLOW:
			var act := EcaWallGlowAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "wall_glow"
			return act
		KIND_ACTION_SPEED_TRAIL:
			var act := EcaSpeedTrailAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "speed_trail"
			return act
		KIND_ACTION_HITSTOP:
			var act := EcaHitstopAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "hitstop"
			return act
		KIND_ACTION_PLAY_SFX:
			var act := EcaPlaySfxAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "play_sfx"
			return act
		KIND_ACTION_POST_DEATH_PULSE:
			var act := EcaPostDeathPulseAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "post_death_pulse"
			return act
		KIND_ACTION_QUEUE_DELETE:
			var act := EcaQueueDeleteAction.new()
			act.action_id = suggested_id if not suggested_id.is_empty() else "queue_delete"
			return act
		KIND_COND_STATE:
			return EcaStateCondition.new()
		KIND_COND_HEALTH:
			return EcaHealthCondition.new()
		KIND_COND_SPEED:
			return EcaSpeedCondition.new()
	ProjectLog.error("EcaNodeCatalog", "Unknown ECA node kind: '%s'" % kind)
	return null


static func infer_kind(resource: Resource) -> String:
	if resource is EcaRepeatingTimerEvent:
		return KIND_EVENT_REPEATING_TIMER
	if resource is EcaTriggerEvent:
		var trig: EcaTriggerEvent = resource as EcaTriggerEvent
		match trig.trigger_kind:
			EcaTriggerEvent.TriggerKind.BATTLE_START:
				return KIND_EVENT_BATTLE_START
			EcaTriggerEvent.TriggerKind.COLLISION:
				return KIND_EVENT_COLLISION
			EcaTriggerEvent.TriggerKind.DAMAGE_TAKEN:
				return KIND_EVENT_DAMAGE_TAKEN
			EcaTriggerEvent.TriggerKind.DEATH:
				return KIND_EVENT_DEATH
			EcaTriggerEvent.TriggerKind.WALL_COLLISION:
				return KIND_EVENT_WALL_COLLISION
	if resource is EcaAccelDashAction:
		return KIND_ACTION_ACCEL_DASH
	if resource is EcaEnemyDashAction:
		return KIND_ACTION_ENEMY_DASH
	if resource is EcaContactAttackAction:
		return KIND_ACTION_CONTACT_ATTACK
	if resource is EcaDamageAction:
		return KIND_ACTION_DAMAGE
	if resource is EcaHealAction:
		return KIND_ACTION_HEAL
	if resource is EcaImpulseAction:
		return KIND_ACTION_IMPULSE
	if resource is EcaHitSparkAction:
		return KIND_ACTION_HIT_SPARK
	if resource is EcaWallGlowAction:
		return KIND_ACTION_WALL_GLOW
	if resource is EcaSpeedTrailAction:
		return KIND_ACTION_SPEED_TRAIL
	if resource is EcaHitstopAction:
		return KIND_ACTION_HITSTOP
	if resource is EcaPlaySfxAction:
		return KIND_ACTION_PLAY_SFX
	if resource is EcaPostDeathPulseAction:
		return KIND_ACTION_POST_DEATH_PULSE
	if resource is EcaQueueDeleteAction:
		return KIND_ACTION_QUEUE_DELETE
	if resource is EcaStateCondition:
		return KIND_COND_STATE
	if resource is EcaHealthCondition:
		return KIND_COND_HEALTH
	if resource is EcaSpeedCondition:
		return KIND_COND_SPEED
	return ""
#endregion
