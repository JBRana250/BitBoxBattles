class_name FighterProfileStore
extends RefCounted
## Discovers built-in profiles from res://fighter/profiles/ and custom JSON profiles from user://fighters/.
## Delegates JSON serialization, path validation and atomic replacement to persistence helpers.

#region Constants
const BUILT_IN_PROFILES_DIR: String = "res://fighter/profiles"
const DEFAULT_CUSTOM_DIR: String = "user://fighters"
const GRAPHS_SUBDIR: String = "graphs"
const PROFILE_EXTENSION: String = ".json"

const BUILT_IN_PROFILE_PATHS: Array[String] = [
	"res://fighter/profiles/past_bot.tres",
	"res://fighter/profiles/future_bot.tres",
	"res://fighter/profiles/test/blue_fighter.tres",
	"res://fighter/profiles/test/red_fighter.tres",
]

const BUILT_IN_TEXTURE_ENTRIES: Array[Dictionary] = [
	{"label": "Past Bot (Idle)", "path": "res://assets/fighters/past_bot/past_bot_idle.png"},
	{"label": "Past Bot (Thinking)", "path": "res://assets/fighters/past_bot/past_bot_thinking.png"},
	{"label": "Future Bot (Idle)", "path": "res://assets/fighters/future_bot/future_bot_idle.png"},
	{"label": "Future Bot (Thinking)", "path": "res://assets/fighters/future_bot/future_bot_thinking.png"},
	{"label": "Blue Fighter (Test)", "path": "res://assets/fighters/test/fighter_blue.svg"},
	{"label": "Red Fighter (Test)", "path": "res://assets/fighters/test/fighter_red.svg"},
]
#endregion

#region Types
class ProfileEntry extends RefCounted:
	var profile_id: String = ""
	var display_name: String = ""
	var path: String = ""
	var is_custom: bool = false
	var profile: FighterProfile
	var warnings: PackedStringArray = PackedStringArray()
	var missing_asset_ids: PackedStringArray = PackedStringArray()
#endregion

#region Listing & Defaults
static func list_profiles(
	custom_dir: String = DEFAULT_CUSTOM_DIR,
	asset_repository: UserAssetRepository = null
) -> Array[ProfileEntry]:
	var entries: Array[ProfileEntry] = []
	var built_in_keys: Dictionary[String, bool] = {}

	var repo: UserAssetRepository = asset_repository if asset_repository != null else UserAssetRepository.new()
	for path: String in _discover_built_in_profile_paths():
		var built_in: FighterProfile = _load_built_in_profile(path, repo)
		if built_in == null:
			continue
		_register_built_in_keys(built_in_keys, built_in, path)
		entries.append(_make_entry(built_in, path, false))

	if not SafeFileIo.validate_storage_dir(custom_dir).is_empty():
		ProjectLog.error("FighterProfileStore", "Invalid custom profile directory: '%s'" % custom_dir)
		return entries

	var dir: DirAccess = DirAccess.open(custom_dir)
	if dir == null:
		return entries

	var filenames: PackedStringArray = PackedStringArray()
	dir.list_dir_begin()
	var filename: String = dir.get_next()
	while not filename.is_empty():
		if (
			not dir.current_is_dir()
			and filename.ends_with(PROFILE_EXTENSION)
			and not filename.ends_with(".tmp")
			and not filename.ends_with(".bak")
		):
			filenames.append(filename)
		filename = dir.get_next()
	dir.list_dir_end()
	filenames.sort()

	for file_name: String in filenames:
		var base_key: String = sanitize_id(file_name.get_basename())
		if built_in_keys.has(base_key):
			continue
		var full_path: String = custom_dir.path_join(file_name)
		var load_res: FighterProfileJsonSerializer.LoadResult = _load_profile_from_file(full_path, repo)
		if not load_res.is_valid():
			ProjectLog.warning(
				"FighterProfileStore",
				"Skipped invalid profile '%s': %s" % [full_path, "; ".join(load_res.errors)]
			)
			continue
		if built_in_keys.has(sanitize_id(load_res.profile.profile_id)):
			continue
		var entry: ProfileEntry = _make_entry(load_res.profile, full_path, true)
		entry.warnings = load_res.warnings
		entry.missing_asset_ids = load_res.missing_asset_ids
		entries.append(entry)
	return entries


static func is_built_in_id(raw_id: String) -> bool:
	var key: String = sanitize_id(raw_id)
	if key.is_empty():
		return false
	for path: String in _discover_built_in_profile_paths():
		var built_in: FighterProfile = _load_built_in_profile(path, null)
		if built_in == null:
			continue
		if sanitize_id(built_in.profile_id) == key or sanitize_id(built_in.display_name) == key:
			return true
		if sanitize_id(path.get_file().get_basename()) == key:
			return true
	return false


static func list_built_in_textures() -> Array[Dictionary]:
	return BUILT_IN_TEXTURE_ENTRIES.duplicate(true)


static func create_default_profile() -> FighterProfile:
	var profile := FighterProfile.new()
	profile.profile_id = "custom_fighter"
	profile.display_name = "Custom Fighter"
	profile.max_health = 100
	profile.mass = 1.0
	profile.contact_damage = 15
	profile.damage_variance = 0.15
	profile.contact_knockback = 140.0
	profile.contact_cooldown = 0.75
	profile.appearance_texture = ResourceLoader.load("res://assets/fighters/test/fighter_blue.svg") as Texture2D
	profile.inactive_texture = null
	profile.appearance_asset_id = ""
	profile.inactive_asset_id = ""
	profile.accent_color = Color(0.561, 0.773, 1.0, 1.0)
	profile.fighter_color = Color(0.227, 0.525, 0.91, 1.0)
	return profile
#endregion

#region Save, Load & Delete
static func sanitize_id(raw_id: String) -> String:
	return SafeFileIo.sanitize_id(raw_id)


static func get_profile_path(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> String:
	return custom_dir.path_join("%s%s" % [sanitize_id(profile_id), PROFILE_EXTENSION])


static func get_graph_path(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> String:
	return custom_dir.path_join(GRAPHS_SUBDIR).path_join("%s%s" % [sanitize_id(profile_id), PROFILE_EXTENSION])


static func save_custom_profile(
	profile: FighterProfile,
	graph_data: EcaGraphData = null,
	custom_dir: String = DEFAULT_CUSTOM_DIR
) -> String:
	if profile == null:
		return "Profile is null"
	var dir_err: String = SafeFileIo.validate_storage_dir(custom_dir)
	if not dir_err.is_empty():
		return "Invalid save directory: %s" % dir_err

	var safe_id: String = sanitize_id(profile.profile_id)
	if safe_id.is_empty():
		return "profile_id must contain letters or numbers"
	if is_built_in_id(safe_id):
		return "profile_id '%s' is reserved for a built-in fighter; choose a different ID" % safe_id
	profile.profile_id = safe_id

	var errors: PackedStringArray = profile.validate()
	if not errors.is_empty():
		return "; ".join(errors)

	var profile_json: String = FighterProfileJsonSerializer.to_json_string(profile)
	var verify_res: FighterProfileJsonSerializer.LoadResult = FighterProfileJsonSerializer.from_json_string(profile_json)
	if not verify_res.is_valid():
		return "Profile serialization check failed: %s" % "; ".join(verify_res.errors)

	var target_path: String = get_profile_path(safe_id, custom_dir)
	var write_res: SafeFileIo.WriteResult = SafeFileIo.write_text_safely(target_path, profile_json)
	if not write_res.ok:
		return "Failed to save profile: %s" % write_res.error

	if graph_data != null:
		var graph_path: String = get_graph_path(safe_id, custom_dir)
		var graph_json: String = EcaGraphJsonSerializer.to_json_string(graph_data)
		var graph_write_res: SafeFileIo.WriteResult = SafeFileIo.write_text_safely(graph_path, graph_json)
		if not graph_write_res.ok:
			ProjectLog.warning(
				"FighterProfileStore",
				"Saved profile '%s' but failed saving graph layout: %s" % [safe_id, graph_write_res.error]
			)
	return ""


static func load_custom_profile(
	profile_id: String,
	custom_dir: String = DEFAULT_CUSTOM_DIR,
	asset_repository: UserAssetRepository = null
) -> FighterProfileJsonSerializer.LoadResult:
	var result := FighterProfileJsonSerializer.LoadResult.new()
	var dir_err: String = SafeFileIo.validate_storage_dir(custom_dir)
	if not dir_err.is_empty():
		result.errors.append(dir_err)
		return result
	var safe_id: String = sanitize_id(profile_id)
	if safe_id.is_empty():
		result.errors.append("profile_id must not be empty")
		return result
	var repo: UserAssetRepository = asset_repository if asset_repository != null else UserAssetRepository.new()
	return _load_profile_from_file(get_profile_path(safe_id, custom_dir), repo)


static func load_custom_graph(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> EcaGraphData:
	if not SafeFileIo.validate_storage_dir(custom_dir).is_empty():
		return null
	var safe_id: String = sanitize_id(profile_id)
	if safe_id.is_empty():
		return null
	var path: String = get_graph_path(safe_id, custom_dir)
	var read_res: SafeFileIo.ReadTextResult = SafeFileIo.read_text_safely(path)
	if read_res.file_missing:
		return null
	if not read_res.ok:
		ProjectLog.warning("FighterProfileStore", "Failed reading graph '%s': %s" % [path, read_res.error])
		return null
	var decode_res: EcaGraphJsonSerializer.LoadResult = EcaGraphJsonSerializer.from_json_string(read_res.text)
	if not decode_res.is_valid():
		ProjectLog.warning(
			"FighterProfileStore",
			"Invalid graph JSON '%s': %s" % [path, "; ".join(decode_res.errors)]
		)
		return null
	return decode_res.graph


static func delete_custom_profile(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> bool:
	if not SafeFileIo.validate_storage_dir(custom_dir).is_empty():
		return false
	var safe_id: String = sanitize_id(profile_id)
	if safe_id.is_empty():
		return false
	var removed: bool = false
	var profile_path: String = get_profile_path(safe_id, custom_dir)
	if FileAccess.file_exists(profile_path):
		removed = DirAccess.remove_absolute(profile_path) == OK
	var graph_path: String = get_graph_path(safe_id, custom_dir)
	if FileAccess.file_exists(graph_path):
		DirAccess.remove_absolute(graph_path)
	return removed


static func _discover_built_in_profile_paths() -> Array[String]:
	var found: Array[String] = []
	var seen: Dictionary[String, bool] = {}
	for path: String in BUILT_IN_PROFILE_PATHS:
		if not seen.has(path):
			seen[path] = true
			found.append(path)
	var scanned: Array[String] = []
	_scan_built_in_dir(BUILT_IN_PROFILES_DIR, scanned)
	scanned.sort()
	for path: String in scanned:
		if not seen.has(path):
			seen[path] = true
			found.append(path)
	return found


static func _scan_built_in_dir(dir_path: String, out_paths: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var full_path: String = dir_path.path_join(name)
			if dir.current_is_dir():
				_scan_built_in_dir(full_path, out_paths)
			else:
				var normalized: String = name.trim_suffix(".remap")
				if normalized.ends_with(".tres") or normalized.ends_with(PROFILE_EXTENSION):
					out_paths.append(dir_path.path_join(normalized))
		name = dir.get_next()
	dir.list_dir_end()


static func _load_built_in_profile(path: String, asset_repository: UserAssetRepository) -> FighterProfile:
	if path.ends_with(PROFILE_EXTENSION):
		var load_res: FighterProfileJsonSerializer.LoadResult = _load_profile_from_file(path, asset_repository)
		return load_res.profile if load_res.is_valid() else null
	return ResourceLoader.load(path, "Resource", ResourceLoader.CACHE_MODE_REUSE) as FighterProfile


static func _register_built_in_keys(
	keys: Dictionary[String, bool],
	profile: FighterProfile,
	path: String
) -> void:
	var id_key: String = sanitize_id(profile.profile_id)
	var name_key: String = sanitize_id(profile.display_name)
	var file_key: String = sanitize_id(path.get_file().get_basename())
	if not id_key.is_empty():
		keys[id_key] = true
	if not name_key.is_empty():
		keys[name_key] = true
	if not file_key.is_empty():
		keys[file_key] = true


static func _load_profile_from_file(
	full_path: String,
	asset_repository: UserAssetRepository
) -> FighterProfileJsonSerializer.LoadResult:
	var read_res: SafeFileIo.ReadTextResult = SafeFileIo.read_text_safely(full_path)
	if not read_res.ok:
		var err_res := FighterProfileJsonSerializer.LoadResult.new()
		err_res.errors.append(read_res.error)
		return err_res
	return FighterProfileJsonSerializer.from_json_string(read_res.text, asset_repository)


static func _make_entry(profile: FighterProfile, path: String, is_custom: bool) -> ProfileEntry:
	var entry := ProfileEntry.new()
	entry.profile_id = profile.profile_id
	entry.display_name = profile.display_name
	entry.path = path
	entry.is_custom = is_custom
	entry.profile = profile
	return entry
#endregion
