class_name PersistenceTestSuite
extends RefCounted
## Deterministic test suite for Phase 6 JSON persistence, user asset repository,
## missing-asset fallbacks, invalid file handling, safe write preservation and signal cleanup.

const TEST_ROOT_DIR: String = "user://test_phase6_persistence"
const TEST_PROFILES_DIR: String = "user://test_phase6_persistence/fighters"
const TEST_ASSETS_DIR: String = "user://test_phase6_persistence/assets"
const TEST_SCRATCH_DIR: String = "user://test_phase6_persistence/scratch"

#region Suite Execution
static func run_all() -> Array[Dictionary]:
	return [
		_test_profile_json_round_trip(),
		_test_profile_json_has_no_absolute_paths(),
		_test_graph_json_round_trip(),
		_test_asset_repository_import_persist_and_resolve(),
		_test_missing_user_asset_fallback(),
		_test_invalid_json_and_version_rejected(),
		_test_failed_save_preserves_existing_profile(),
		_test_invalid_asset_import_preserves_manifest(),
		_test_profile_reconstruction_isolation(),
		_test_path_validation_rejects_traversal(),
		_test_gallery_item_signal_cleanup(),
		_test_store_ignores_built_in_files_in_user_dir(),
	]
#endregion

#region Serialization Tests
static func _test_profile_json_round_trip() -> Dictionary:
	var profile := FighterProfile.new()
	profile.profile_id = "json_roundtrip_bot"
	profile.display_name = "JSON Roundtrip Bot"
	profile.max_health = 240
	profile.mass = 1.75
	profile.contact_damage = 19
	profile.damage_variance = 0.22
	profile.contact_knockback = 215.5
	profile.contact_cooldown = 1.25
	profile.appearance_texture = ResourceLoader.load("res://assets/fighters/past_bot/past_bot_idle.png") as Texture2D
	profile.inactive_texture = ResourceLoader.load("res://assets/fighters/past_bot/past_bot_thinking.png") as Texture2D
	profile.accent_color = Color(0.25, 0.55, 0.9, 1.0)
	profile.fighter_color = Color(0.8, 0.3, 0.25, 1.0)

	var timer_ev := EcaRepeatingTimerEvent.new()
	timer_ev.event_id = "timer_main"
	timer_ev.interval_seconds = 0.65
	timer_ev.priority = 7
	timer_ev.trigger_immediately = true

	var cond_hp := EcaHealthCondition.new()
	cond_hp.comparison = EcaHealthCondition.Comparison.LESS_OR_EQUAL
	cond_hp.threshold = 0.45
	cond_hp.use_ratio = true

	var dash_act := EcaAccelDashAction.new()
	dash_act.action_id = "dash_boost"
	dash_act.dash_speed = 320.0
	dash_act.max_speed = 900.0
	dash_act.fallback_direction = Vector2(-0.5, 0.8)
	dash_act.conditions = [cond_hp]

	var heal_act := EcaHealAction.new()
	heal_act.action_id = "self_repair"
	heal_act.target_mode = EcaHealAction.TargetMode.SELF
	heal_act.amount = 14
	timer_ev.actions = [dash_act, heal_act]

	var death_ev := EcaTriggerEvent.new()
	death_ev.event_id = "death_fx"
	death_ev.trigger_kind = EcaTriggerEvent.TriggerKind.DEATH
	var pulse_act := EcaPostDeathPulseAction.new()
	pulse_act.action_id = "final_pulse"
	death_ev.actions = [pulse_act]

	profile.eca_events = [timer_ev, death_ev]

	var json_text: String = FighterProfileJsonSerializer.to_json_string(profile)
	var load_res: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string(json_text)
	var ok: bool = false
	if load_res.is_valid():
		var loaded: FighterProfile = load_res.profile
		var ev0: EcaRepeatingTimerEvent = loaded.eca_events[0] as EcaRepeatingTimerEvent if loaded.eca_events.size() >= 1 else null
		var ev1: EcaTriggerEvent = loaded.eca_events[1] as EcaTriggerEvent if loaded.eca_events.size() >= 2 else null
		var a0: EcaAccelDashAction = ev0.actions[0] as EcaAccelDashAction if ev0 != null and ev0.actions.size() >= 1 else null
		var c0: EcaHealthCondition = a0.conditions[0] as EcaHealthCondition if a0 != null and a0.conditions.size() >= 1 else null
		ok = (
			loaded.profile_id == "json_roundtrip_bot"
			and loaded.display_name == "JSON Roundtrip Bot"
			and loaded.max_health == 240
			and is_equal_approx(loaded.mass, 1.75)
			and loaded.contact_damage == 19
			and is_equal_approx(loaded.damage_variance, 0.22)
			and is_equal_approx(loaded.contact_knockback, 215.5)
			and is_equal_approx(loaded.contact_cooldown, 1.25)
			and loaded.appearance_texture != null
			and loaded.inactive_texture != null
			and loaded.accent_color.is_equal_approx(profile.accent_color)
			and loaded.fighter_color.is_equal_approx(profile.fighter_color)
			and loaded.eca_events.size() == 2
			and ev0 != null
			and is_equal_approx(ev0.interval_seconds, 0.65)
			and ev0.trigger_immediately
			and ev0.priority == 7
			and a0 != null
			and a0.fallback_direction.is_equal_approx(Vector2(-0.5, 0.8))
			and c0 != null
			and is_equal_approx(c0.threshold, 0.45)
			and ev1 != null
			and ev1.trigger_kind == EcaTriggerEvent.TriggerKind.DEATH
			and ev1.actions.size() == 1
			and ev1.actions[0] is EcaPostDeathPulseAction
		)
	return _result(
		"p6_profile_json_roundtrip",
		"Profile JSON round trip",
		ok,
		"All stats, colors, textures, conditions and actions survived JSON round trip" if ok else "Profile JSON mismatch: %s" % "; ".join(load_res.errors)
	)


static func _test_profile_json_has_no_absolute_paths() -> Dictionary:
	var profile: FighterProfile = FighterProfileStore.create_default_profile()
	profile.appearance_asset_id = "img_custom_hero"
	profile.inactive_asset_id = "img_custom_idle"
	var json_text: String = FighterProfileJsonSerializer.to_json_string(profile)
	var data: Dictionary = JSON.parse_string(json_text) as Dictionary
	var appearance: Dictionary = data.get("appearance", {}) as Dictionary if data != null else {}
	var idle_ref: Dictionary = appearance.get("idle_texture", {}) as Dictionary
	var inactive_ref: Dictionary = appearance.get("inactive_texture", {}) as Dictionary
	var ok: bool = (
		data != null
		and int(data.get("format_version", 0)) == FighterProfileJsonSerializer.FORMAT_VERSION
		and str(idle_ref.get("source", "")) == "asset"
		and str(idle_ref.get("id", "")) == "img_custom_hero"
		and str(inactive_ref.get("source", "")) == "asset"
		and str(inactive_ref.get("id", "")) == "img_custom_idle"
		and not json_text.contains("C:/")
		and not json_text.contains("C:\\")
		and not json_text.contains("user://")
	)
	return _result(
		"p6_stable_asset_ids",
		"JSON stores stable asset IDs",
		ok,
		"Profile JSON uses versioned schema and stable IDs with no OS paths" if ok else "JSON leaked path or missed asset ID"
	)


static func _test_graph_json_round_trip() -> Dictionary:
	var graph := EcaGraphData.new()
	var ev := EcaRepeatingTimerEvent.new()
	ev.event_id = "g_timer"
	var act := EcaEnemyDashAction.new()
	act.action_id = "g_dash"
	act.dash_speed = -190.0
	var cond := EcaStateCondition.new()
	cond.required_state = FighterStateMachineComponent.State.INACTIVE

	graph.add_node(EcaNodeDefinition.create("ev_1", EcaNodeDefinition.Category.EVENT, EcaNodeCatalog.KIND_EVENT_REPEATING_TIMER, ev, Vector2(12.0, 24.0)))
	graph.add_node(EcaNodeDefinition.create("act_1", EcaNodeDefinition.Category.ACTION, EcaNodeCatalog.KIND_ACTION_ENEMY_DASH, act, Vector2(310.0, 48.0)))
	graph.add_node(EcaNodeDefinition.create("cond_1", EcaNodeDefinition.Category.CONDITION, EcaNodeCatalog.KIND_COND_STATE, cond, Vector2(610.0, 48.0)))
	graph.add_connection("ev_1", 0, "act_1", 0)
	graph.add_connection("act_1", 0, "cond_1", 0)

	var json_text: String = EcaGraphJsonSerializer.to_json_string(graph)
	var decode_res: EcaGraphJsonSerializer.LoadResult = EcaGraphJsonSerializer.from_json_string(json_text)
	var ok: bool = false
	if decode_res.is_valid():
		var loaded: EcaGraphData = decode_res.graph
		var loaded_act_node: EcaNodeDefinition = loaded.find_node("act_1")
		var loaded_cond_node: EcaNodeDefinition = loaded.find_node("cond_1")
		ok = (
			loaded.nodes.size() == 3
			and loaded.connections.size() == 2
			and loaded_act_node != null
			and loaded_act_node.position_offset.is_equal_approx(Vector2(310.0, 48.0))
			and loaded_act_node.eca_resource is EcaEnemyDashAction
			and loaded_cond_node != null
			and loaded_cond_node.eca_resource is EcaStateCondition
			and (loaded_cond_node.eca_resource as EcaStateCondition).required_state == FighterStateMachineComponent.State.INACTIVE
		)
	return _result(
		"p6_graph_json_roundtrip",
		"Graph layout JSON round trip",
		ok,
		"Nodes, positions, connections and ECA resources restored from JSON" if ok else "Graph JSON failed: %s" % "; ".join(decode_res.errors)
	)
#endregion

#region Asset Repository & Failure Tests
static func _test_asset_repository_import_persist_and_resolve() -> Dictionary:
	_reset_test_dirs()
	var img_path: String = _write_test_png("hero_sprite.png")
	var wav_path: String = _write_test_wav("hit_sfx.wav")

	var repo := UserAssetRepository.new(TEST_ASSETS_DIR)
	var img_import: UserAssetRepository.ImportResult = repo.import_asset(img_path, UserAssetRecord.AssetKind.IMAGE, "Hero Sprite")
	var wav_import: UserAssetRepository.ImportResult = repo.import_asset(wav_path, UserAssetRecord.AssetKind.AUDIO, "Hit SFX")

	# Simulate restart by creating a fresh repository reading only manifest.json on disk.
	var restarted_repo := UserAssetRepository.new(TEST_ASSETS_DIR)
	var all_assets: Array[UserAssetRecord] = restarted_repo.list_assets()
	var loaded_tex: Texture2D = restarted_repo.load_texture(img_import.record.asset_id) if img_import.ok else null
	var loaded_wav: AudioStream = restarted_repo.load_audio_stream(wav_import.record.asset_id) if wav_import.ok else null

	var deleted_ok: bool = (
		img_import.ok and restarted_repo.delete_asset(img_import.record.asset_id)
		and wav_import.ok and restarted_repo.delete_asset(wav_import.record.asset_id)
	)
	var empty_after: bool = restarted_repo.list_assets().is_empty()
	_cleanup_test_dirs()

	var ok: bool = (
		img_import.ok
		and wav_import.ok
		and all_assets.size() == 2
		and loaded_tex != null
		and loaded_wav != null
		and deleted_ok
		and empty_after
	)
	return _result(
		"p6_asset_repo_roundtrip",
		"Asset import, restart & resolve",
		ok,
		"Imported PNG/WAV, reloaded fresh manifest, resolved Texture2D/AudioStream and deleted cleanly" if ok else "Asset repo test failed"
	)


static func _test_missing_user_asset_fallback() -> Dictionary:
	_reset_test_dirs()
	var repo := UserAssetRepository.new(TEST_ASSETS_DIR)
	var profile: FighterProfile = FighterProfileStore.create_default_profile()
	profile.profile_id = "missing_asset_bot"
	profile.appearance_asset_id = "img_does_not_exist"
	var save_err: String = FighterProfileStore.save_custom_profile(profile, null, TEST_PROFILES_DIR)
	var load_res: FighterProfileJsonSerializer.LoadResult = FighterProfileStore.load_custom_profile("missing_asset_bot", TEST_PROFILES_DIR, repo)
	_cleanup_test_dirs()

	var ok: bool = (
		save_err.is_empty()
		and load_res.is_valid()
		and load_res.profile.appearance_texture != null
		and load_res.profile.appearance_asset_id == "img_does_not_exist"
		and load_res.missing_asset_ids.has("img_does_not_exist")
		and not load_res.warnings.is_empty()
	)
	return _result(
		"p6_missing_asset_fallback",
		"Missing user asset fallback",
		ok,
		"Loaded profile with fallback texture and reported missing asset ID warning" if ok else "Missing asset fallback failed"
	)


static func _test_invalid_json_and_version_rejected() -> Dictionary:
	var bad_syntax: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string("{not valid json")
	var bad_version: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string('{"format_version": 999, "profile_id": "x", "display_name": "X"}')
	var bad_eca: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string('{"format_version": 1, "profile_id": "x", "display_name": "X", "stats": {}, "appearance": {}, "eca_events": [{"type": "bogus_event", "event_id": "e", "actions": []}]}')
	var bad_graph: EcaGraphJsonSerializer.LoadResult = EcaGraphJsonSerializer.from_json_string('{"format_version": 42, "nodes": [], "connections": []}')
	var ok: bool = (
		not bad_syntax.is_valid()
		and not bad_version.is_valid()
		and not bad_eca.is_valid()
		and not bad_graph.is_valid()
	)
	return _result(
		"p6_invalid_json_rejected",
		"Invalid JSON & version rejected",
		ok,
		"Rejected corrupt syntax, wrong format versions and unknown ECA type tags" if ok else "Accepted invalid JSON data"
	)


static func _test_failed_save_preserves_existing_profile() -> Dictionary:
	_reset_test_dirs()
	var valid_profile: FighterProfile = FighterProfileStore.create_default_profile()
	valid_profile.profile_id = "preserve_me"
	valid_profile.display_name = "Original Name"
	valid_profile.max_health = 175
	var first_err: String = FighterProfileStore.save_custom_profile(valid_profile, null, TEST_PROFILES_DIR)

	var broken_profile: FighterProfile = FighterProfileStore.create_default_profile()
	broken_profile.profile_id = "preserve_me"
	broken_profile.display_name = ""
	broken_profile.max_health = -10
	var bad_save_err: String = FighterProfileStore.save_custom_profile(broken_profile, null, TEST_PROFILES_DIR)

	var reloaded: FighterProfileJsonSerializer.LoadResult = FighterProfileStore.load_custom_profile("preserve_me", TEST_PROFILES_DIR)
	_cleanup_test_dirs()

	var ok: bool = (
		first_err.is_empty()
		and not bad_save_err.is_empty()
		and reloaded.is_valid()
		and reloaded.profile.display_name == "Original Name"
		and reloaded.profile.max_health == 175
	)
	return _result(
		"p6_failed_save_preserves",
		"Failed save preserves old file",
		ok,
		"Invalid overwrite was rejected and original JSON remained intact" if ok else "Existing save was damaged on failed write"
	)


static func _test_invalid_asset_import_preserves_manifest() -> Dictionary:
	_reset_test_dirs()
	var repo := UserAssetRepository.new(TEST_ASSETS_DIR)
	var valid_png: String = _write_test_png("good_icon.png")
	var good_res: UserAssetRepository.ImportResult = repo.import_asset(valid_png, UserAssetRecord.AssetKind.IMAGE, "Good Icon")

	var corrupt_png_path: String = TEST_SCRATCH_DIR.path_join("corrupt.png")
	SafeFileIo.write_text_safely(corrupt_png_path, "this is not a png")
	var bad_ext_path: String = TEST_SCRATCH_DIR.path_join("notes.txt")
	SafeFileIo.write_text_safely(bad_ext_path, "hello")

	var bad_corrupt: UserAssetRepository.ImportResult = repo.import_asset(corrupt_png_path, UserAssetRecord.AssetKind.IMAGE)
	var bad_ext: UserAssetRepository.ImportResult = repo.import_asset(bad_ext_path, UserAssetRecord.AssetKind.IMAGE)
	var bad_missing: UserAssetRepository.ImportResult = repo.import_asset(TEST_SCRATCH_DIR.path_join("missing.png"), UserAssetRecord.AssetKind.IMAGE)

	var reloaded := UserAssetRepository.new(TEST_ASSETS_DIR)
	var ok: bool = (
		good_res.ok
		and not bad_corrupt.ok
		and not bad_ext.ok
		and not bad_missing.ok
		and not reloaded.is_manifest_corrupt()
		and reloaded.list_assets().size() == 1
		and reloaded.list_assets()[0].asset_id == good_res.record.asset_id
	)
	_cleanup_test_dirs()
	return _result(
		"p6_invalid_asset_rejected",
		"Invalid asset preserves manifest",
		ok,
		"Rejected corrupt, unsupported and missing imports without harming existing manifest" if ok else "Invalid asset import corrupted state"
	)
#endregion

#region Isolation, Paths & Cleanup Tests
static func _test_profile_reconstruction_isolation() -> Dictionary:
	var source: FighterProfile = FighterProfileStore.create_default_profile()
	source.profile_id = "iso_json"
	var timer_ev := EcaRepeatingTimerEvent.new()
	timer_ev.event_id = "iso_ev"
	var dmg := EcaDamageAction.new()
	dmg.action_id = "iso_act"
	dmg.amount = 12
	timer_ev.actions = [dmg]
	source.eca_events = [timer_ev]

	var json_text: String = FighterProfileJsonSerializer.to_json_string(source)
	var copy_a: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string(json_text)
	var copy_b: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string(json_text)
	var ok: bool = false
	if copy_a.is_valid() and copy_b.is_valid():
		(copy_a.profile.eca_events[0].actions[0] as EcaDamageAction).amount = 999
		copy_a.profile.max_health = 555
		ok = (
			copy_b.profile.max_health == source.max_health
			and (copy_b.profile.eca_events[0].actions[0] as EcaDamageAction).amount == 12
			and dmg.amount == 12
		)
	return _result(
		"p6_json_isolation",
		"Reconstructed profile isolation",
		ok,
		"Mutating one loaded profile left sibling and source untouched" if ok else "Loaded JSON profiles shared mutable state"
	)


static func _test_path_validation_rejects_traversal() -> Dictionary:
	var traversal: String = SafeFileIo.validate_relative_path("../evil.png")
	var absolute: String = SafeFileIo.validate_relative_path("/etc/passwd")
	var backslash: String = SafeFileIo.validate_relative_path("images\\a.png")
	var valid: String = SafeFileIo.validate_relative_path("images/hero_1.png")
	var ok: bool = (
		not traversal.is_empty()
		and not absolute.is_empty()
		and not backslash.is_empty()
		and valid.is_empty()
	)
	return _result(
		"p6_path_validation",
		"Relative path traversal guard",
		ok,
		"Blocked traversal, absolute and backslash paths; allowed safe relative path" if ok else "Path validation failed"
	)


static func _test_gallery_item_signal_cleanup() -> Dictionary:
	var scene: PackedScene = ResourceLoader.load(AssetGalleryPanel.ITEM_SCENE_PATH) as PackedScene
	if scene == null:
		return _result("p6_gallery_cleanup", "Gallery item signal cleanup", false, "Could not load asset_gallery_item.tscn")
	var item := scene.instantiate() as AssetGalleryItem
	var record := UserAssetRecord.new()
	record.asset_id = "img_test_card"
	record.display_name = "Test Card"
	record.kind = UserAssetRecord.AssetKind.IMAGE
	record.relative_path = "images/img_test_card.png"
	record.extension = "png"
	record.byte_size = 128
	item.bind_record(record, null, true, false)
	var had_connections: bool = item.select_button.pressed.get_connections().size() > 0
	item.cleanup()
	var zero_after: bool = (
		item.select_button.pressed.get_connections().is_empty()
		and item.play_button.pressed.get_connections().is_empty()
		and item.delete_button.pressed.get_connections().is_empty()
	)
	item.free()
	var ok: bool = had_connections and zero_after
	return _result(
		"p6_gallery_cleanup",
		"Gallery item signal cleanup",
		ok,
		"Cleanup disconnected all button listeners cleanly" if ok else "Gallery item leaked button connections"
	)


static func _test_store_ignores_built_in_files_in_user_dir() -> Dictionary:
	_reset_test_dirs()
	SafeFileIo.write_text_safely(
		TEST_PROFILES_DIR.path_join("Future Bot.json"),
		'{"name": "Legacy Future Bot"}'
	)
	var repo := UserAssetRepository.new(TEST_ASSETS_DIR)
	var entries: Array[FighterProfileStore.ProfileEntry] = FighterProfileStore.list_profiles(TEST_PROFILES_DIR, repo)
	var found_builtin: bool = false
	var found_custom_dup: bool = false
	for entry: FighterProfileStore.ProfileEntry in entries:
		if entry.profile_id == "future_bot":
			if entry.is_custom:
				found_custom_dup = true
			else:
				found_builtin = true

	var built_in_clone: FighterProfile = FighterProfileStore.create_default_profile()
	built_in_clone.profile_id = "future_bot"
	var save_err: String = FighterProfileStore.save_custom_profile(built_in_clone, null, TEST_PROFILES_DIR)
	_cleanup_test_dirs()

	var ok: bool = found_builtin and not found_custom_dup and not save_err.is_empty()
	return _result(
		"p6_builtin_separation",
		"Built-in vs user fighter separation",
		ok,
		"Ignored legacy user:// Future Bot.json and blocked saving reserved built-in ID" if ok else "Built-in separation check failed"
	)
#endregion

#region Helpers
static func _write_test_png(filename: String) -> String:
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.35, 0.65, 1.0, 1.0))
	var bytes: PackedByteArray = image.save_png_to_buffer()
	var path: String = TEST_SCRATCH_DIR.path_join(filename)
	SafeFileIo.write_bytes_safely(path, bytes)
	return path


static func _write_test_wav(filename: String) -> String:
	# Minimal valid 44-byte RIFF/WAVE header + 16 samples of 8-bit PCM silence.
	var data_size: int = 16
	var bytes := PackedByteArray()
	bytes.resize(44 + data_size)
	# "RIFF"
	bytes[0] = 0x52; bytes[1] = 0x49; bytes[2] = 0x46; bytes[3] = 0x46
	bytes.encode_u32(4, 36 + data_size)
	# "WAVEfmt "
	bytes[8] = 0x57; bytes[9] = 0x41; bytes[10] = 0x56; bytes[11] = 0x45
	bytes[12] = 0x66; bytes[13] = 0x6D; bytes[14] = 0x74; bytes[15] = 0x20
	bytes.encode_u32(16, 16) # fmt chunk size
	bytes.encode_u16(20, 1)  # PCM
	bytes.encode_u16(22, 1)  # mono
	bytes.encode_u32(24, 8000) # sample rate
	bytes.encode_u32(28, 8000) # byte rate
	bytes.encode_u16(32, 1)  # block align
	bytes.encode_u16(34, 8)  # bits per sample
	# "data"
	bytes[36] = 0x64; bytes[37] = 0x61; bytes[38] = 0x74; bytes[39] = 0x61
	bytes.encode_u32(40, data_size)
	for i: int in range(data_size):
		bytes[44 + i] = 128
	var path: String = TEST_SCRATCH_DIR.path_join(filename)
	SafeFileIo.write_bytes_safely(path, bytes)
	return path


static func _reset_test_dirs() -> void:
	_cleanup_test_dirs()
	DirAccess.make_dir_recursive_absolute(TEST_PROFILES_DIR)
	DirAccess.make_dir_recursive_absolute(TEST_ASSETS_DIR)
	DirAccess.make_dir_recursive_absolute(TEST_SCRATCH_DIR)


static func _cleanup_test_dirs() -> void:
	_remove_tree(TEST_ROOT_DIR)


static func _remove_tree(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child: String = dir_path.path_join(name)
			if dir.current_is_dir():
				_remove_tree(child)
			else:
				DirAccess.remove_absolute(child)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(dir_path)


static func _result(id: String, test_name: String, passed: bool, detail: String) -> Dictionary:
	return {
		"id": id,
		"name": test_name,
		"passed": passed,
		"detail": detail,
	}
#endregion
