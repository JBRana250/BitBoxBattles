class_name BattleEventLogPanel
extends PanelContainer
## Subscribes to one battle-scoped BattleEventBus and displays a color-coded event log.
## Tracks all signal connections explicitly and disconnects safely on cleanup.

#region Properties
@export var max_entries: int = 50

@export_group("Scene References")
@export var listener_count_label: Label
@export var log_text: RichTextLabel

var _event_bus: BattleEventBus
var _lifecycle: BattleLifecycle
var _entries: PackedStringArray = PackedStringArray()
var _refresh_accum: float = 0.0
#endregion

#region Binding & Cleanup
func bind_battle(controller: BattleController) -> bool:
	unbind()
	if not RequiredDependency.validate(controller, "BattleEventLogPanel", "controller"):
		return false
	if not RequiredDependency.validate(controller.event_bus, "BattleEventLogPanel", "event_bus"):
		return false
	if not RequiredDependency.validate(log_text, "BattleEventLogPanel", "log_text"):
		return false

	_event_bus = controller.event_bus
	_lifecycle = controller.lifecycle
	_event_bus.battle_started.connect(_on_battle_started)
	_event_bus.fighter_spawned.connect(_on_fighter_spawned)
	_event_bus.fighter_damaged.connect(_on_fighter_damaged)
	_event_bus.fighter_state_changed.connect(_on_fighter_state_changed)
	_event_bus.eca_rule_executed.connect(_on_eca_rule_executed)
	_event_bus.fighter_died.connect(_on_fighter_died)
	_event_bus.post_death_effect_started.connect(_on_effect_started)
	_event_bus.post_death_effect_finished.connect(_on_effect_finished)
	_event_bus.battle_ended.connect(_on_battle_ended)
	_event_bus.battle_cleaned_up.connect(_on_battle_cleaned_up)
	_update_listener_label()
	return true


func unbind() -> void:
	if _event_bus != null:
		if _event_bus.battle_started.is_connected(_on_battle_started):
			_event_bus.battle_started.disconnect(_on_battle_started)
		if _event_bus.fighter_spawned.is_connected(_on_fighter_spawned):
			_event_bus.fighter_spawned.disconnect(_on_fighter_spawned)
		if _event_bus.fighter_damaged.is_connected(_on_fighter_damaged):
			_event_bus.fighter_damaged.disconnect(_on_fighter_damaged)
		if _event_bus.fighter_state_changed.is_connected(_on_fighter_state_changed):
			_event_bus.fighter_state_changed.disconnect(_on_fighter_state_changed)
		if _event_bus.eca_rule_executed.is_connected(_on_eca_rule_executed):
			_event_bus.eca_rule_executed.disconnect(_on_eca_rule_executed)
		if _event_bus.fighter_died.is_connected(_on_fighter_died):
			_event_bus.fighter_died.disconnect(_on_fighter_died)
		if _event_bus.post_death_effect_started.is_connected(_on_effect_started):
			_event_bus.post_death_effect_started.disconnect(_on_effect_started)
		if _event_bus.post_death_effect_finished.is_connected(_on_effect_finished):
			_event_bus.post_death_effect_finished.disconnect(_on_effect_finished)
		if _event_bus.battle_ended.is_connected(_on_battle_ended):
			_event_bus.battle_ended.disconnect(_on_battle_ended)
		if _event_bus.battle_cleaned_up.is_connected(_on_battle_cleaned_up):
			_event_bus.battle_cleaned_up.disconnect(_on_battle_cleaned_up)
	_event_bus = null
	_lifecycle = null


func _exit_tree() -> void:
	unbind()
#endregion

#region Signal Handlers
func _process(delta: float) -> void:
	if _event_bus == null:
		return
	_refresh_accum += delta
	if _refresh_accum >= 0.15:
		_refresh_accum = 0.0
		_update_listener_label()


func _on_battle_started(battle_id: String, fighter_count: int) -> void:
	_push_entry("#8fc5ff", "battle_started", "%s started with %d fighters" % [battle_id, fighter_count])


func _on_fighter_spawned(fighter_id: String, display_name: String, _fighter: Fighter) -> void:
	_push_entry("#a8b3c9", "fighter_spawned", "Spawned %s (%s)" % [display_name, fighter_id])


func _on_fighter_damaged(fighter_id: String, current_health: int, max_health: int, damage: int) -> void:
	_push_entry("#cfd6e6", "fighter_damaged", "%s took %d dmg (%d/%d HP)" % [fighter_id, damage, current_health, max_health])


func _on_fighter_state_changed(fighter_id: String, state_label: String) -> void:
	var color: String = "#8ce0b3" if state_label == "ACTIVE" else "#f6d38b"
	_push_entry(color, "fighter_state", "%s -> %s" % [fighter_id, state_label])


func _on_eca_rule_executed(fighter_id: String, event_label: String, rule_id: String) -> void:
	_push_entry("#b7c4e0", "eca_%s" % event_label, "%s executed '%s'" % [fighter_id, rule_id])


func _on_fighter_died(snapshot: FighterDeathSnapshot) -> void:
	_push_entry(
		"#ffb0a0",
		"fighter_died",
		"Snapshot captured for %s at (%d, %d) before queue_free()" % [
			snapshot.display_name,
			roundi(snapshot.death_position.x),
			roundi(snapshot.death_position.y),
		]
	)


func _on_effect_started(snapshot: FighterDeathSnapshot) -> void:
	_push_entry("#f6d38b", "post_death_effect_started", "Arena pulse started from surviving snapshot (%s)" % snapshot.fighter_id)


func _on_effect_finished(fighter_id: String, _battle_id: String) -> void:
	_push_entry("#8ce0b3", "post_death_effect_finished", "Arena pulse finished for freed fighter (%s)" % fighter_id)


func _on_battle_ended(result: BattleResult) -> void:
	var summary: String = "VICTORY: %s" % result.winner_display_name if result.outcome == BattleResult.Outcome.VICTORY else "DRAW"
	_push_entry("#8fc5ff", "battle_ended", "%s in %.2fs" % [summary, result.elapsed_seconds])


func _on_battle_cleaned_up(battle_id: String) -> void:
	_entries.clear()
	_push_entry("#8e98ad", "battle_cleaned_up", "Cleaned up %s subscriptions and containers" % battle_id)
#endregion

#region Rendering
func _push_entry(topic_color: String, topic: String, message: String) -> void:
	var t: float = _lifecycle.get_elapsed_seconds() if _lifecycle != null else 0.0
	var line: String = "[color=#6d778c]%.2fs[/color] [color=%s]%s[/color]\n    [color=#cfd6e6]%s[/color]" % [t, topic_color, topic, message]
	_entries.insert(0, line)
	if _entries.size() > max_entries:
		_entries.resize(max_entries)
	if log_text != null:
		log_text.text = "\n".join(_entries)
	_update_listener_label()


func _update_listener_label() -> void:
	if listener_count_label == null:
		return
	var count: int = _event_bus.get_total_connection_count() if _event_bus != null else 0
	listener_count_label.text = "%d active listeners" % count
#endregion
