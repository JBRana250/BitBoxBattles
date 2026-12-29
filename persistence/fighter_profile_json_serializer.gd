class_name FighterProfileJsonSerializer
extends RefCounted
## Serializes FighterProfile resources to versioned JSON-compatible dictionaries and reconstructs them.
## References user textures strictly by stable asset IDs and falls back safely when assets are missing.

#region Constants
const FORMAT_VERSION: int = 1
const FALLBACK_TEXTURE_PATH: String = "res://assets/fighters/test/fighter_blue.svg"

const REF_SOURCE_NONE: String = "none"
const REF_SOURCE_BUILT_IN: String = "built_in"
const REF_SOURCE_ASSET: String = "asset"
#endregion

#region Types
class LoadResult extends RefCounted:
	var profile: FighterProfile
	var errors: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()
	var missing_asset_ids: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return profile != null and errors.is_empty()
#endregion

#region Serialization
static func to_dict(profile: FighterProfile) -> Dictionary:
	return {
		"format_version": FORMAT_VERSION,
		"profile_id": profile.profile_id,
		"display_name": profile.display_name,
		"stats": {
			"max_health": profile.max_health,
			"mass": profile.mass,
			"contact_damage": profile.contact_damage,
			"damage_variance": profile.damage_variance,
			"contact_knockback": profile.contact_knockback,
			"contact_cooldown": profile.contact_cooldown,
		},
		"appearance": {
			"accent_color": _color_to_dict(profile.accent_color),
			"fighter_color": _color_to_dict(profile.fighter_color),
			"idle_texture": _texture_ref_to_dict(profile.appearance_texture, profile.appearance_asset_id),
			"inactive_texture": _texture_ref_to_dict(profile.inactive_texture, profile.inactive_asset_id),
		},
		"eca_events": EcaJsonSerializer.events_to_array(profile.eca_events),
	}


static func to_json_string(profile: FighterProfile) -> String:
	return JSON.stringify(to_dict(profile), "\t")


static func _texture_ref_to_dict(texture: Texture2D, asset_id: String) -> Dictionary:
	var clean_id: String = asset_id.strip_edges()
	if not clean_id.is_empty():
		return {"source": REF_SOURCE_ASSET, "id": clean_id}
	if texture != null and texture.resource_path.begins_with("res://"):
		return {"source": REF_SOURCE_BUILT_IN, "id": texture.resource_path}
	return {"source": REF_SOURCE_NONE, "id": ""}


static func _color_to_dict(color: Color) -> Dictionary:
	return {"r": color.r, "g": color.g, "b": color.b, "a": color.a}
#endregion

#region Deserialization
static func from_json_string(
	json_text: String,
	asset_repository: UserAssetRepository = null
) -> LoadResult:
	var result := LoadResult.new()
	var json := JSON.new()
	var parse_err: Error = json.parse(json_text)
	if parse_err != OK:
		result.errors.append("Invalid profile JSON (line %d): %s" % [json.get_error_line(), json.get_error_message()])
		return result
	if not (json.data is Dictionary):
		result.errors.append("Profile JSON root must be an object")
		return result
	return from_dict(json.data as Dictionary, asset_repository)


static func from_dict(
	data: Dictionary,
	asset_repository: UserAssetRepository = null
) -> LoadResult:
	var result := LoadResult.new()
	var raw_version: Variant = data.get("format_version", null)
	if not (raw_version is int or raw_version is float):
		result.errors.append("Profile format_version is missing or invalid")
		return result
	var version: int = int(raw_version)
	if version != FORMAT_VERSION:
		result.errors.append("Unsupported profile format_version %d (expected %d)" % [version, FORMAT_VERSION])
		return result

	var profile := FighterProfile.new()
	profile.profile_id = _read_required_string(data, "profile_id", result.errors)
	profile.display_name = _read_required_string(data, "display_name", result.errors)

	var stats_variant: Variant = data.get("stats", null)
	if not (stats_variant is Dictionary):
		result.errors.append("Missing required 'stats' object")
	else:
		var stats: Dictionary = stats_variant as Dictionary
		profile.max_health = _read_int(stats, "max_health", 100, result.errors)
		profile.mass = _read_finite_float(stats, "mass", 1.0, result.errors)
		profile.contact_damage = _read_int(stats, "contact_damage", 10, result.errors)
		profile.damage_variance = clampf(_read_finite_float(stats, "damage_variance", 0.15, result.errors), 0.0, 0.9)
		profile.contact_knockback = _read_finite_float(stats, "contact_knockback", 100.0, result.errors)
		profile.contact_cooldown = _read_finite_float(stats, "contact_cooldown", 0.5, result.errors)

	var appearance_variant: Variant = data.get("appearance", null)
	if not (appearance_variant is Dictionary):
		result.errors.append("Missing required 'appearance' object")
	else:
		var appearance: Dictionary = appearance_variant as Dictionary
		profile.accent_color = _read_color(appearance, "accent_color", Color(0.56, 0.77, 1.0, 1.0), result.errors)
		var color_key: String = "fighter_color" if appearance.has("fighter_color") else "health_bar_color"
		profile.fighter_color = _read_color(appearance, color_key, Color(0.23, 0.53, 0.91, 1.0), result.errors)

		var idle_resolved: Dictionary = _resolve_texture_ref(
			appearance.get("idle_texture", null),
			true,
			asset_repository,
			result
		)
		profile.appearance_texture = idle_resolved["texture"] as Texture2D
		profile.appearance_asset_id = str(idle_resolved["asset_id"])

		var inactive_resolved: Dictionary = _resolve_texture_ref(
			appearance.get("inactive_texture", null),
			false,
			asset_repository,
			result
		)
		profile.inactive_texture = inactive_resolved["texture"] as Texture2D
		profile.inactive_asset_id = str(inactive_resolved["asset_id"])

	var eca_res: EcaJsonSerializer.DecodeResult = EcaJsonSerializer.events_from_array(data.get("eca_events", []))
	if not eca_res.is_valid():
		for err: String in eca_res.errors:
			result.errors.append("eca_events: %s" % err)
	else:
		profile.eca_events = eca_res.events

	if not result.errors.is_empty():
		return result

	var validation_errors: PackedStringArray = profile.validate()
	if not validation_errors.is_empty():
		for err: String in validation_errors:
			result.errors.append(err)
		return result

	result.profile = profile
	return result


static func _resolve_texture_ref(
	raw_ref: Variant,
	use_fallback_when_missing: bool,
	asset_repository: UserAssetRepository,
	result: LoadResult
) -> Dictionary:
	var fallback_tex: Texture2D = ResourceLoader.load(FALLBACK_TEXTURE_PATH) as Texture2D if use_fallback_when_missing else null
	if not (raw_ref is Dictionary):
		if use_fallback_when_missing:
			result.warnings.append("Missing idle texture reference; using default texture")
		return {"texture": fallback_tex, "asset_id": ""}

	var ref_dict: Dictionary = raw_ref as Dictionary
	var source: String = str(ref_dict.get("source", REF_SOURCE_NONE)).strip_edges().to_lower()
	var ref_id: String = str(ref_dict.get("id", "")).strip_edges()

	match source:
		REF_SOURCE_ASSET:
			if ref_id.is_empty():
				result.warnings.append("Empty user texture asset ID; using fallback")
				return {"texture": fallback_tex, "asset_id": ""}
			var loaded: Texture2D = asset_repository.load_texture(ref_id) if asset_repository != null else null
			if loaded != null:
				return {"texture": loaded, "asset_id": ref_id}
			result.missing_asset_ids.append(ref_id)
			result.warnings.append("User image asset '%s' is missing; using fallback texture" % ref_id)
			return {"texture": fallback_tex, "asset_id": ref_id}
		REF_SOURCE_BUILT_IN:
			if ref_id.begins_with("res://") and ResourceLoader.exists(ref_id):
				var built_in_tex: Texture2D = ResourceLoader.load(ref_id) as Texture2D
				if built_in_tex != null:
					return {"texture": built_in_tex, "asset_id": ""}
			result.warnings.append("Built-in texture '%s' not found; using fallback texture" % ref_id)
			return {"texture": fallback_tex, "asset_id": ""}
		REF_SOURCE_NONE:
			return {"texture": fallback_tex, "asset_id": ""}
		_:
			result.warnings.append("Unknown texture source '%s'; using fallback texture" % source)
			return {"texture": fallback_tex, "asset_id": ""}
#endregion

#region Primitive Validation Helpers
static func _read_required_string(data: Dictionary, key: String, errors: PackedStringArray) -> String:
	if not data.has(key) or not (data[key] is String):
		errors.append("missing required string field '%s'" % key)
		return ""
	var value: String = str(data[key]).strip_edges()
	if value.is_empty():
		errors.append("field '%s' must not be empty" % key)
	return value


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


static func _read_color(data: Dictionary, key: String, default_value: Color, errors: PackedStringArray) -> Color:
	if not data.has(key):
		return default_value
	if not (data[key] is Dictionary):
		errors.append("field '%s' must be an RGBA object" % key)
		return default_value
	var d: Dictionary = data[key] as Dictionary
	var r: float = _read_finite_float(d, "r", default_value.r, errors)
	var g: float = _read_finite_float(d, "g", default_value.g, errors)
	var b: float = _read_finite_float(d, "b", default_value.b, errors)
	var a: float = _read_finite_float(d, "a", default_value.a, errors)
	return Color(r, g, b, a)
#endregion
