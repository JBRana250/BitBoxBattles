class_name FighterProfileStore
extends RefCounted
## Discovers built-in and player-saved FighterProfiles and persists custom profiles safely.
## Stores companion EcaGraphData layouts separately so FighterProfile stays runtime-clean.

#region Constants
const DEFAULT_CUSTOM_DIR: String = "user://fighters"
const GRAPHS_SUBDIR: String = "graphs"
const TEXTURES_SUBDIR: String = "textures"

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
#endregion

#region Listing & Assets
static func list_profiles(custom_dir: String = DEFAULT_CUSTOM_DIR) -> Array[ProfileEntry]:
	var entries: Array[ProfileEntry] = []
	for path: String in BUILT_IN_PROFILE_PATHS:
		var built_in: FighterProfile = ResourceLoader.load(path, "Resource", ResourceLoader.CACHE_MODE_REUSE) as FighterProfile
		if built_in == null:
			continue
		entries.append(_make_entry(built_in, path, false))

	var dir: DirAccess = DirAccess.open(custom_dir)
	if dir != null:
		var filenames: PackedStringArray = PackedStringArray()
		dir.list_dir_begin()
		var filename: String = dir.get_next()
		while not filename.is_empty():
			if not dir.current_is_dir() and filename.ends_with(".tres") and not filename.ends_with(".tmp.tres"):
				filenames.append(filename)
			filename = dir.get_next()
		dir.list_dir_end()
		filenames.sort()

		for file_name: String in filenames:
			var full_path: String = custom_dir.path_join(file_name)
			var custom_profile: FighterProfile = ResourceLoader.load(
				full_path,
				"Resource",
				ResourceLoader.CACHE_MODE_REPLACE
			) as FighterProfile
			if custom_profile == null:
				ProjectLog.warning("FighterProfileStore", "Skipped unreadable profile: %s" % full_path)
				continue
			entries.append(_make_entry(custom_profile, full_path, true))
	return entries


static func list_built_in_textures() -> Array[Dictionary]:
	return BUILT_IN_TEXTURE_ENTRIES.duplicate(true)


static func load_external_texture(file_path: String) -> Texture2D:
	if file_path.strip_edges().is_empty():
		return null
	if file_path.begins_with("res://"):
		return ResourceLoader.load(file_path) as Texture2D
	var image: Image = Image.load_from_file(file_path)
	if image == null or image.is_empty():
		ProjectLog.error("FighterProfileStore", "Failed to load image file: %s" % file_path)
		return null
	return ImageTexture.create_from_image(image)


static func create_default_profile() -> FighterProfile:
	var profile := FighterProfile.new()
	profile.profile_id = "custom_fighter"
	profile.display_name = "Custom Fighter"
	profile.max_health = 100
	profile.mass = 1.0
	profile.contact_damage = 15
	profile.contact_knockback = 140.0
	profile.contact_cooldown = 0.75
	profile.appearance_texture = ResourceLoader.load("res://assets/fighters/test/fighter_blue.svg") as Texture2D
	profile.inactive_texture = null
	profile.accent_color = Color(0.561, 0.773, 1.0, 1.0)
	profile.health_bar_color = Color(0.227, 0.525, 0.91, 1.0)
	return profile
#endregion

#region Save, Load & Delete
static func sanitize_id(raw_id: String) -> String:
	var clean: String = raw_id.strip_edges().to_lower()
	var out: String = ""
	for i: int in range(clean.length()):
		var ch: String = clean[i]
		var is_alnum: bool = (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if is_alnum or ch == "_" or ch == "-":
			out += ch
		elif ch == " ":
			out += "_"
	return out.strip_edges()


static func get_profile_path(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> String:
	return custom_dir.path_join("%s.tres" % sanitize_id(profile_id))


static func get_graph_path(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> String:
	return custom_dir.path_join(GRAPHS_SUBDIR).path_join("%s.tres" % sanitize_id(profile_id))


static func save_custom_profile(
	profile: FighterProfile,
	graph_data: EcaGraphData = null,
	custom_dir: String = DEFAULT_CUSTOM_DIR
) -> String:
	if profile == null:
		return "Profile is null"
	var safe_id: String = sanitize_id(profile.profile_id)
	if safe_id.is_empty():
		return "profile_id must contain letters or numbers"
	profile.profile_id = safe_id

	var errors: PackedStringArray = profile.validate()
	if not errors.is_empty():
		return "; ".join(errors)

	var make_err: Error = DirAccess.make_dir_recursive_absolute(custom_dir)
	if make_err != OK:
		return "Could not create profile directory (error %d)" % make_err

	var target_path: String = get_profile_path(safe_id, custom_dir)
	var profile_to_save: FighterProfile = profile.duplicate(true) as FighterProfile
	var save_err: Error = _save_resource_safely(profile_to_save, target_path)
	if save_err != OK:
		return "Failed to save profile (error %d)" % save_err

	if graph_data != null:
		var graph_dir: String = custom_dir.path_join(GRAPHS_SUBDIR)
		var g_dir_err: Error = DirAccess.make_dir_recursive_absolute(graph_dir)
		if g_dir_err == OK:
			var graph_path: String = get_graph_path(safe_id, custom_dir)
			var g_save_err: Error = _save_resource_safely(graph_data.duplicate_isolated(), graph_path)
			if g_save_err != OK:
				ProjectLog.warning("FighterProfileStore", "Saved profile but failed to save graph layout (error %d)" % g_save_err)
		else:
			ProjectLog.warning("FighterProfileStore", "Could not create graph layout directory (error %d)" % g_dir_err)

	return ""


static func load_custom_graph(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> EcaGraphData:
	var path: String = get_graph_path(profile_id, custom_dir)
	if not FileAccess.file_exists(path):
		return null
	return ResourceLoader.load(path, "Resource", ResourceLoader.CACHE_MODE_REPLACE) as EcaGraphData


static func delete_custom_profile(profile_id: String, custom_dir: String = DEFAULT_CUSTOM_DIR) -> bool:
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


static func _save_resource_safely(resource: Resource, target_path: String) -> Error:
	var extension: String = target_path.get_extension()
	var temp_path: String = (
		"%s.tmp.%s" % [target_path.get_basename(), extension]
		if not extension.is_empty()
		else "%s.tmp" % target_path
	)
	var err: Error = ResourceSaver.save(resource, temp_path)
	if err != OK:
		if FileAccess.file_exists(temp_path):
			DirAccess.remove_absolute(temp_path)
		return err
	var rename_err: Error = DirAccess.rename_absolute(temp_path, target_path)
	if rename_err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(target_path)
			rename_err = DirAccess.rename_absolute(temp_path, target_path)
		if rename_err != OK and FileAccess.file_exists(temp_path):
			DirAccess.remove_absolute(temp_path)
		return rename_err
	return OK


static func _make_entry(profile: FighterProfile, path: String, is_custom: bool) -> ProfileEntry:
	var entry := ProfileEntry.new()
	entry.profile_id = profile.profile_id
	entry.display_name = profile.display_name
	entry.path = path
	entry.is_custom = is_custom
	entry.profile = profile
	return entry
#endregion
