class_name EcaBuiltInEvents
extends RefCounted
## Constructs default built-in ECA events shared by all fighters.
## Built-in events run before custom events of the same type.

#region Constants
const DEFAULT_HIT_SPARK_COLOR: Color = Color(1.0, 0.2, 0.2, 1.0)
const BIG_HIT_DAMAGE_THRESHOLD: int = 20
#endregion

#region Built-In Event Factory
static func create_default_events() -> Array[EcaEvent]:
	return [
		create_contact_attack_event(),
		create_wall_collision_event(),
		create_post_death_pulse_event(),
	]


static func create_contact_attack_event() -> EcaEvent:
	var active_condition := EcaStateCondition.new()
	active_condition.required_state = FighterStateMachineComponent.State.ACTIVE

	var attack_action := EcaContactAttackAction.new()
	attack_action.action_id = "built_in_contact_attack"
	attack_action.conditions = [active_condition]

	var spark_action := EcaHitSparkAction.new()
	spark_action.action_id = "built_in_hit_spark"
	spark_action.spark_color = DEFAULT_HIT_SPARK_COLOR
	spark_action.scale_multiplier = 1.0
	spark_action.require_damage_dealt = true

	var hit_sfx := EcaPlaySfxAction.new()
	hit_sfx.action_id = "built_in_hit_sfx"
	hit_sfx.sfx_id = BattleSfxHost.SFX_HIT
	hit_sfx.damage_mode = EcaPlaySfxAction.DamageMode.NORMAL_HIT_ONLY
	hit_sfx.big_hit_threshold = BIG_HIT_DAMAGE_THRESHOLD

	var big_hit_sfx := EcaPlaySfxAction.new()
	big_hit_sfx.action_id = "built_in_big_hit_sfx"
	big_hit_sfx.sfx_id = BattleSfxHost.SFX_BIG_HIT
	big_hit_sfx.damage_mode = EcaPlaySfxAction.DamageMode.BIG_HIT_ONLY
	big_hit_sfx.big_hit_threshold = BIG_HIT_DAMAGE_THRESHOLD

	var collision_sfx := EcaPlaySfxAction.new()
	collision_sfx.action_id = "built_in_collision_sfx"
	collision_sfx.sfx_id = BattleSfxHost.SFX_COLLISION
	collision_sfx.volume_db = -5.0
	collision_sfx.damage_mode = EcaPlaySfxAction.DamageMode.NO_DAMAGE_ONLY
	collision_sfx.big_hit_threshold = BIG_HIT_DAMAGE_THRESHOLD

	var event := EcaTriggerEvent.new()
	event.event_id = "built_in_collision"
	event.enabled = true
	event.origin = EcaEvent.Origin.BUILT_IN
	event.priority = 100
	event.trigger_kind = EcaTriggerEvent.TriggerKind.COLLISION
	event.actions = [attack_action, spark_action, hit_sfx, big_hit_sfx, collision_sfx]
	return event


static func create_wall_collision_event() -> EcaEvent:
	var dust_action := EcaWallDustAction.new()
	dust_action.action_id = "built_in_wall_dust"
	dust_action.intensity_multiplier = 1.0

	var wall_sfx := EcaPlaySfxAction.new()
	wall_sfx.action_id = "built_in_wall_sfx"
	wall_sfx.sfx_id = BattleSfxHost.SFX_COLLISION
	wall_sfx.volume_db = -6.0
	wall_sfx.pitch_scale = 1.05
	wall_sfx.damage_mode = EcaPlaySfxAction.DamageMode.ANY

	var event := EcaTriggerEvent.new()
	event.event_id = "built_in_wall_collision"
	event.enabled = true
	event.origin = EcaEvent.Origin.BUILT_IN
	event.priority = 100
	event.trigger_kind = EcaTriggerEvent.TriggerKind.WALL_COLLISION
	event.actions = [dust_action, wall_sfx]
	return event


static func create_post_death_pulse_event() -> EcaEvent:
	var pulse_action := EcaPostDeathPulseAction.new()
	pulse_action.action_id = "built_in_post_death_pulse"
	pulse_action.conditions = []

	var event := EcaTriggerEvent.new()
	event.event_id = "built_in_death_pulse"
	event.enabled = true
	event.origin = EcaEvent.Origin.BUILT_IN
	event.priority = 100
	event.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
	event.actions = [pulse_action]
	return event
#endregion
