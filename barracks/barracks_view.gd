class_name BarracksView
extends Control
## Top-level UI coordinator for Milestone 1 Play mode (scenes/incremental.tscn).
## Connects the multi-arena dashboard, Barracks roster strip, drag/click/hotkey assignment, and economy UI.

#region Constants
const TITLE_SCENE_PATH: String = "res://scenes/title_screen.tscn"
const SANDBOX_SCENE_PATH: String = "res://scenes/sandbox.tscn"
const GLADIATOR_CHIP_SCENE: PackedScene = preload("res://barracks/Components/GladiatorChip/gladiator_chip.tscn")
#endregion

#region Scene References
@export_group("Scene References")
@export var back_button: Button
@export var sandbox_button: Button
@export var gold_label: Label
@export var slots_label: Label
@export var roll_button: Button
@export var upgrade_slots_button: Button
@export var auto_wave_button: Button
@export var message_label: Label
@export var barracks_drop_zone: BarracksDropZone
@export var barracks_roster_container: HBoxContainer
@export var arena_card_1: BarracksArenaCard

var _roster: BarracksRoster
var _economy: BarracksEconomyService
var _wave_coordinator: BarracksWaveCoordinator
var _arena_states: Dictionary[String, ArenaSlotState] = {}
var _arena_cards: Dictionary[String, BarracksArenaCard] = {}
var _arena_order: Array[String] = ["arena_1"]
var _barracks_chips: Dictionary[String, GladiatorChip] = {}
var _selected_id: String = ""
var _auto_wave_enabled: bool = true
var _ui_refresh_accum: float = 0.0
#endregion

#region Initialization & Cleanup
func _ready() -> void:
	if not _validate_dependencies():
		return

	_roster = BarracksRoster.new()
	_economy = BarracksEconomyService.new()
	_wave_coordinator = BarracksWaveCoordinator.new()

	_setup_arenas()
	_connect_ui_signals()
	_wave_coordinator.initialize(_roster, _economy, _arena_states, _arena_cards)
	_wave_coordinator.status_message.connect(_set_message)
	_wave_coordinator.state_changed.connect(_refresh_all)

	_seed_starting_onboarding_rolls()
	for arena_id: String in _arena_order:
		_wave_coordinator.preview_arena_huds(arena_id)
	_refresh_all()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(back_button, "BarracksView", "back_button")
		and RequiredDependency.validate(sandbox_button, "BarracksView", "sandbox_button")
		and RequiredDependency.validate(gold_label, "BarracksView", "gold_label")
		and RequiredDependency.validate(slots_label, "BarracksView", "slots_label")
		and RequiredDependency.validate(roll_button, "BarracksView", "roll_button")
		and RequiredDependency.validate(upgrade_slots_button, "BarracksView", "upgrade_slots_button")
		and RequiredDependency.validate(auto_wave_button, "BarracksView", "auto_wave_button")
		and RequiredDependency.validate(barracks_drop_zone, "BarracksView", "barracks_drop_zone")
		and RequiredDependency.validate(barracks_roster_container, "BarracksView", "barracks_roster_container")
		and RequiredDependency.validate(arena_card_1, "BarracksView", "arena_card_1")
	)


func _setup_arenas() -> void:
	var configs: Array[Dictionary] = [
		{"id": "arena_1", "name": "Arena 1", "max_slots": 0, "default_enemies": 1, "card": arena_card_1},
	]
	for cfg: Dictionary in configs:
		var id: String = str(cfg["id"])
		var slot: ArenaSlotState = ArenaSlotState.create(
			id,
			str(cfg["name"]),
			int(cfg["max_slots"]),
			int(cfg["default_enemies"])
		)
		var card: BarracksArenaCard = cfg["card"] as BarracksArenaCard
		_arena_states[id] = slot
		_arena_cards[id] = card
		card.initialize(slot, Callable(self, "_can_drop_on_arena"))
		card.gladiator_dropped.connect(_on_gladiator_dropped_on_arena)
		card.start_wave_requested.connect(_on_start_wave_requested)
		card.assign_selected_requested.connect(_on_assign_selected_requested)


func _seed_starting_onboarding_rolls() -> void:
	# Seed Roll 1 (Anchor) so the player immediately enters with an active gladiator
	# while Rolls 2 (Synergy Partner) and 3 (Flex) remain ready to roll and teach synergy.
	var anchor: GladiatorArchetype = _economy.roll_next_archetype()
	var record: GladiatorRecord = _roster.add_gladiator(anchor)
	if record != null:
		_selected_id = record.instance_id
		_set_message("Roll 1 recruited: %s (Anchor · %s). Roll next for Synergy Partner!" % [record.display_name, record.synergy_tag])


func _connect_ui_signals() -> void:
	back_button.pressed.connect(_on_back_pressed)
	sandbox_button.pressed.connect(_on_sandbox_pressed)
	roll_button.pressed.connect(_on_roll_pressed)
	upgrade_slots_button.pressed.connect(_on_upgrade_slots_pressed)
	auto_wave_button.pressed.connect(_on_toggle_auto_wave)
	barracks_drop_zone.configure(Callable(self, "_can_drop_on_barracks"))
	barracks_drop_zone.gladiator_dropped.connect(_on_gladiator_dropped_on_barracks)


func _exit_tree() -> void:
	if _wave_coordinator != null:
		if _wave_coordinator.status_message.is_connected(_set_message):
			_wave_coordinator.status_message.disconnect(_set_message)
		if _wave_coordinator.state_changed.is_connected(_refresh_all):
			_wave_coordinator.state_changed.disconnect(_refresh_all)
		_wave_coordinator.cleanup()
	for arena_id: String in _arena_cards.keys():
		var card: BarracksArenaCard = _arena_cards[arena_id]
		if not is_instance_valid(card):
			continue
		if card.gladiator_dropped.is_connected(_on_gladiator_dropped_on_arena):
			card.gladiator_dropped.disconnect(_on_gladiator_dropped_on_arena)
		if card.start_wave_requested.is_connected(_on_start_wave_requested):
			card.start_wave_requested.disconnect(_on_start_wave_requested)
		if card.assign_selected_requested.is_connected(_on_assign_selected_requested):
			card.assign_selected_requested.disconnect(_on_assign_selected_requested)
	for chip: GladiatorChip in _barracks_chips.values():
		_disconnect_chip_signals(chip)
	_barracks_chips.clear()
#endregion

#region Frame Tick & Hotkeys
func _process(delta: float) -> void:
	if _roster == null or _wave_coordinator == null:
		return
	var active_map: Dictionary[String, bool] = _wave_coordinator.build_arena_active_map()
	var respawned: Array[String] = _roster.tick_recovery_and_regen(delta, active_map)
	if not respawned.is_empty():
		var rejoined: int = _wave_coordinator.rejoin_respawned_gladiators(respawned)
		if rejoined > 0:
			_set_message("%d gladiator(s) respawned and rejoined battle!" % rejoined)
		else:
			_set_message("%d gladiator(s) recovered to full HP." % respawned.size())
	_wave_coordinator.tick_waves(delta, _auto_wave_enabled)

	_ui_refresh_accum += delta
	if _ui_refresh_accum >= 0.12:
		_ui_refresh_accum = 0.0
		_refresh_all()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_1:
			_assign_selected_to_arena("arena_1")
		KEY_B:
			if not _selected_id.is_empty():
				_recall_gladiator(_selected_id)
		KEY_R:
			_on_roll_pressed()
#endregion

#region Assignment Commands (Unified for Drag-Drop, Click, and Hotkeys)
func _can_drop_on_arena(arena_id: String, gladiator_id: String) -> bool:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var record: GladiatorRecord = _roster.get_record(gladiator_id)
	if slot == null or record == null:
		return false
	if not record.can_drag() or record.is_ko or record.is_in_arena(arena_id):
		return false
	return slot.can_accept_player(_roster.get_arena_records(arena_id).size())


func _can_drop_on_barracks(gladiator_id: String) -> bool:
	var record: GladiatorRecord = _roster.get_record(gladiator_id)
	if record == null or record.is_in_barracks() or not record.can_drag():
		return false
	return _roster.has_barracks_space()


func _assign_selected_to_arena(arena_id: String) -> void:
	if _selected_id.is_empty():
		_set_message("Select an idle gladiator in the Barracks first.")
		return
	_execute_assign_to_arena(arena_id, _selected_id)


func _execute_assign_to_arena(arena_id: String, gladiator_id: String) -> void:
	var slot: ArenaSlotState = _arena_states.get(arena_id, null)
	var record: GladiatorRecord = _roster.get_record(gladiator_id)
	if slot == null or record == null:
		return
	if not record.can_drag():
		_set_message("%s is in active combat and cannot be moved." % record.get_display_title())
		return
	var previous_arena_id: String = record.arena_id if not record.is_in_barracks() else ""
	if not _roster.assign_to_arena(gladiator_id, arena_id, slot.max_player_slots, slot.wave_active):
		_set_message("Cannot assign %s to %s (KO or already assigned)." % [record.get_display_title(), slot.display_name])
		return

	if not previous_arena_id.is_empty():
		_wave_coordinator.recompute_arena_synergy(previous_arena_id)
		_wave_coordinator.preview_arena_huds(previous_arena_id)
	_wave_coordinator.recompute_arena_synergy(arena_id)

	if slot.wave_active:
		_wave_coordinator.hot_drop_gladiator(arena_id, record)
	else:
		_wave_coordinator.preview_arena_huds(arena_id)
		_set_message("Assigned %s to %s." % [record.get_display_title(), slot.display_name])
	_refresh_all()


func _recall_gladiator(gladiator_id: String) -> void:
	var record: GladiatorRecord = _roster.get_record(gladiator_id)
	if record == null:
		return
	if not record.can_drag():
		_set_message("%s is locked in combat — wait for bout end to recall." % record.get_display_title())
		return
	var previous_arena_id: String = record.arena_id
	if not _roster.recall_to_barracks(gladiator_id):
		_set_message("Barracks full (%d/%d). Upgrade slots or sell a gladiator." % [_roster.get_barracks_count(), _roster.barracks_capacity])
		return
	if not previous_arena_id.is_empty():
		_wave_coordinator.recompute_arena_synergy(previous_arena_id)
		_wave_coordinator.preview_arena_huds(previous_arena_id)
	_set_message("Recalled %s to Barracks (high regen active)." % record.get_display_title())
	_refresh_all()
#endregion

#region Economy & Actions
func _on_roll_pressed() -> void:
	if not _roster.has_barracks_space():
		_set_message("Barracks full (%d/%d). Upgrade slots first." % [_roster.get_barracks_count(), _roster.barracks_capacity])
		return
	if not _economy.spend_gold(BarracksConfig.BASE_ROLL_COST):
		_set_message("Need %dg to roll a gladiator." % BarracksConfig.BASE_ROLL_COST)
		return
	var rolled: GladiatorArchetype = _economy.roll_next_archetype()
	var record: GladiatorRecord = _roster.add_gladiator(rolled)
	if record != null:
		_selected_id = record.instance_id
		var roll_num: int = _economy.roll_count
		var tag: String = "Seeded #%d" % roll_num if roll_num <= BarracksConfig.SEEDED_ROLL_ORDER.size() else "Roll #%d" % roll_num
		_set_message("%s: %s (%s · %s)!" % [tag, record.display_name, record.role_label, record.synergy_tag])
	_refresh_all()


func _on_upgrade_slots_pressed() -> void:
	var cost: int = BarracksConfig.get_slot_upgrade_cost(_roster.barracks_capacity)
	if _roster.barracks_capacity >= BarracksConfig.MAX_BARRACKS_CAPACITY:
		_set_message("Barracks already at max capacity (%d)." % BarracksConfig.MAX_BARRACKS_CAPACITY)
		return
	if not _economy.spend_gold(cost):
		_set_message("Need %dg to expand Barracks slots." % cost)
		return
	_roster.upgrade_capacity()
	_set_message("Expanded Barracks capacity to %d slots." % _roster.barracks_capacity)
	_refresh_all()


func _on_sell_gladiator(gladiator_id: String) -> void:
	var record: GladiatorRecord = _roster.get_record(gladiator_id)
	if record == null:
		return
	if not _roster.can_sell_gladiator(gladiator_id):
		if record.in_combat:
			_set_message("Cannot sell while %s is in combat." % record.get_display_title())
		else:
			_set_message("Cannot sell your last gladiator.")
		return
	var refund: int = _economy.calculate_sell_refund(record)
	var old_arena: String = record.arena_id
	_roster.remove_record(gladiator_id)
	_economy.add_gold(refund)
	if not old_arena.is_empty():
		_wave_coordinator.recompute_arena_synergy(old_arena)
		_wave_coordinator.preview_arena_huds(old_arena)
	if _selected_id == gladiator_id:
		_selected_id = ""
	_set_message("Sold %s for +%dg (%d%% of cumulative %dg)." % [
		record.get_display_title(),
		refund,
		int(round(_economy.sell_refund_ratio * 100.0)),
		record.cumulative_cost,
	])
	_refresh_all()
#endregion

#region Signal Handlers & UI Refresh
func _on_gladiator_dropped_on_arena(arena_id: String, gladiator_id: String) -> void:
	_execute_assign_to_arena(arena_id, gladiator_id)


func _on_gladiator_dropped_on_barracks(gladiator_id: String) -> void:
	_recall_gladiator(gladiator_id)


func _on_start_wave_requested(arena_id: String) -> void:
	if not _wave_coordinator.start_wave(arena_id):
		_set_message("Assign at least one ready gladiator to start the wave.")
	_refresh_all()


func _on_assign_selected_requested(arena_id: String) -> void:
	_assign_selected_to_arena(arena_id)


func _on_toggle_auto_wave() -> void:
	_auto_wave_enabled = not _auto_wave_enabled
	auto_wave_button.text = "Auto-Waves: ON" if _auto_wave_enabled else "Auto-Waves: OFF"


func _on_chip_selected(gladiator_id: String) -> void:
	_selected_id = gladiator_id
	_refresh_all()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _on_sandbox_pressed() -> void:
	get_tree().change_scene_to_file(SANDBOX_SCENE_PATH)


func _set_message(text: String) -> void:
	if is_instance_valid(message_label):
		message_label.text = text


func _refresh_all() -> void:
	gold_label.text = "GOLD: %d" % _economy.gold
	slots_label.text = "BARRACKS: %d/%d" % [_roster.get_barracks_count(), _roster.barracks_capacity]

	var next_arch: GladiatorArchetype = _economy.peek_next_archetype()
	var next_hint: String = next_arch.role_label if _economy.roll_count < BarracksConfig.SEEDED_ROLL_ORDER.size() else "RNG"
	roll_button.text = "Roll (%dg · %s)" % [BarracksConfig.BASE_ROLL_COST, next_hint]
	roll_button.disabled = not _economy.can_afford(BarracksConfig.BASE_ROLL_COST) or not _roster.has_barracks_space()

	var slot_cost: int = BarracksConfig.get_slot_upgrade_cost(_roster.barracks_capacity)
	if _roster.barracks_capacity >= BarracksConfig.MAX_BARRACKS_CAPACITY:
		upgrade_slots_button.text = "Slots MAX"
		upgrade_slots_button.disabled = true
	else:
		upgrade_slots_button.text = "+%d Slots (%dg)" % [BarracksConfig.SLOT_UPGRADE_STEP, slot_cost]
		upgrade_slots_button.disabled = not _economy.can_afford(slot_cost)

	var all_records: Array[GladiatorRecord] = _roster.get_all_records()

	# Refresh arena cards and their assigned fighter chips in-place.
	for arena_id: String in _arena_order:
		var slot: ArenaSlotState = _arena_states[arena_id]
		var card: BarracksArenaCard = _arena_cards[arena_id]
		var assigned: Array[GladiatorRecord] = _roster.get_arena_records(arena_id)
		var can_assign_sel: bool = not _selected_id.is_empty() and _can_drop_on_arena(arena_id, _selected_id)
		card.update_header(slot, assigned.size(), can_assign_sel)

	# Keep all owned gladiators in the Barracks strip; deployed ones display "In Arena" instead of bouncing.
	_sync_chip_container(barracks_roster_container, all_records, false, _barracks_chips)


func _sync_chip_container(
	parent: Container,
	records: Array[GladiatorRecord],
	compact: bool,
	chip_pool: Dictionary[String, GladiatorChip]
) -> void:
	if not is_instance_valid(parent):
		return
	var keep_ids: Dictionary[String, bool] = {}
	for record: GladiatorRecord in records:
		keep_ids[record.instance_id] = true

	var existing_ids: Array = chip_pool.keys()
	for raw_id: Variant in existing_ids:
		var id: String = str(raw_id)
		var existing_chip: GladiatorChip = chip_pool.get(id, null)
		if not is_instance_valid(existing_chip):
			chip_pool.erase(id)
			continue
		if existing_chip.get_parent() == parent and not keep_ids.has(id):
			_disconnect_chip_signals(existing_chip)
			parent.remove_child(existing_chip)
			existing_chip.queue_free()
			chip_pool.erase(id)

	for i: int in range(records.size()):
		var record: GladiatorRecord = records[i]
		var chip: GladiatorChip = chip_pool.get(record.instance_id, null)
		if not is_instance_valid(chip):
			chip = GLADIATOR_CHIP_SCENE.instantiate() as GladiatorChip
			if chip == null:
				continue
			parent.add_child(chip)
			_connect_chip_signals(chip)
			chip_pool[record.instance_id] = chip
		elif chip.get_parent() != parent:
			chip.reparent(parent)

		chip.bind_record(
			record,
			record.instance_id == _selected_id,
			_economy.calculate_sell_refund(record),
			_roster.can_sell_gladiator(record.instance_id),
			compact
		)
		if chip.get_index() != i:
			parent.move_child(chip, i)


func _connect_chip_signals(chip: GladiatorChip) -> void:
	if not is_instance_valid(chip):
		return
	chip.selected.connect(_on_chip_selected)
	chip.recall_requested.connect(_recall_gladiator)
	chip.sell_requested.connect(_on_sell_gladiator)


func _disconnect_chip_signals(chip: GladiatorChip) -> void:
	if not is_instance_valid(chip):
		return
	if chip.selected.is_connected(_on_chip_selected):
		chip.selected.disconnect(_on_chip_selected)
	if chip.recall_requested.is_connected(_recall_gladiator):
		chip.recall_requested.disconnect(_recall_gladiator)
	if chip.sell_requested.is_connected(_on_sell_gladiator):
		chip.sell_requested.disconnect(_on_sell_gladiator)
#endregion
