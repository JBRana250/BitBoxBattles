class_name UserAssetRepository
extends RefCounted
## Manages user-imported image and audio files under user://assets/ with stable IDs and a JSON manifest.
## Resolves stored asset IDs into Texture2D and AudioStream instances without storing absolute paths.

#region Constants
const DEFAULT_ASSETS_DIR: String = "user://assets"
const IMAGES_SUBDIR: String = "images"
const AUDIO_SUBDIR: String = "audio"
const MANIFEST_FILENAME: String = "manifest.json"
const MANIFEST_FORMAT_VERSION: int = 1

const IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "svg"]
const AUDIO_EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]
#endregion

#region Types
class ImportResult extends RefCounted:
	var ok: bool = false
	var record: UserAssetRecord
	var error: String = ""

	static func failure(message: String) -> ImportResult:
		var r := ImportResult.new()
		r.ok = false
		r.error = message
		return r
#endregion

#region Properties
var _root_dir: String = DEFAULT_ASSETS_DIR
var _records: Array[UserAssetRecord] = []
var _last_error: String = ""
var _manifest_corrupt: bool = false
#endregion

#region Initialization & Manifest
func _init(root_dir: String = DEFAULT_ASSETS_DIR) -> void:
	var dir_err: String = SafeFileIo.validate_storage_dir(root_dir)
	if not dir_err.is_empty():
		ProjectLog.error("UserAssetRepository", "Invalid assets root '%s': %s" % [root_dir, dir_err])
		_last_error = dir_err
		_manifest_corrupt = true
		return
	_root_dir = root_dir
	reload()


func get_root_dir() -> String:
	return _root_dir


func get_manifest_path() -> String:
	return _root_dir.path_join(MANIFEST_FILENAME)


func get_last_error() -> String:
	return _last_error


func is_manifest_corrupt() -> bool:
	return _manifest_corrupt


func reload() -> bool:
	_records.clear()
	_last_error = ""
	_manifest_corrupt = false

	var manifest_path: String = get_manifest_path()
	var read_result: SafeFileIo.ReadTextResult = SafeFileIo.read_text_safely(manifest_path)
	if read_result.file_missing:
		return true
	if not read_result.ok:
		_last_error = read_result.error
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", "Failed reading manifest: %s" % _last_error)
		return false

	var json := JSON.new()
	var parse_err: Error = json.parse(read_result.text)
	if parse_err != OK:
		_last_error = "Corrupt asset manifest JSON (line %d): %s" % [json.get_error_line(), json.get_error_message()]
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", _last_error)
		return false

	if not (json.data is Dictionary):
		_last_error = "Asset manifest root must be a JSON object"
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", _last_error)
		return false

	var root: Dictionary = json.data as Dictionary
	var raw_version: Variant = root.get("format_version", -1)
	if not (raw_version is int or raw_version is float):
		_last_error = "Asset manifest format_version must be an integer"
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", _last_error)
		return false
	var version: int = int(raw_version)
	if version != MANIFEST_FORMAT_VERSION:
		_last_error = "Unsupported asset manifest format_version %d (expected %d)" % [version, MANIFEST_FORMAT_VERSION]
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", _last_error)
		return false

	var raw_assets: Variant = root.get("assets", null)
	if not (raw_assets is Array):
		_last_error = "Asset manifest 'assets' must be an array"
		_manifest_corrupt = true
		ProjectLog.error("UserAssetRepository", _last_error)
		return false

	var seen_ids: Dictionary[String, bool] = {}
	for entry_variant: Variant in raw_assets as Array:
		if not (entry_variant is Dictionary):
			ProjectLog.warning("UserAssetRepository", "Skipped non-object asset record in manifest")
			continue
		var record: UserAssetRecord = UserAssetRecord.from_dict(entry_variant as Dictionary)
		if record == null:
			ProjectLog.warning("UserAssetRepository", "Skipped invalid asset record in manifest")
			continue
		if seen_ids.has(record.asset_id):
			ProjectLog.warning("UserAssetRepository", "Skipped duplicate asset_id '%s' in manifest" % record.asset_id)
			continue
		seen_ids[record.asset_id] = true
		_records.append(record)
	return true
#endregion

#region Listing & Lookup
static func get_supported_image_extensions() -> Array[String]:
	return IMAGE_EXTENSIONS.duplicate()


static func get_supported_audio_extensions() -> Array[String]:
	return AUDIO_EXTENSIONS.duplicate()


func list_assets(filter_kind: int = -1) -> Array[UserAssetRecord]:
	var result: Array[UserAssetRecord] = []
	for record: UserAssetRecord in _records:
		if filter_kind >= 0 and int(record.kind) != filter_kind:
			continue
		result.append(record.duplicate_copy())
	return result


func find_asset(asset_id: String) -> UserAssetRecord:
	for record: UserAssetRecord in _records:
		if record.asset_id == asset_id:
			return record.duplicate_copy()
	return null


func get_asset_path(record: UserAssetRecord) -> String:
	if record == null:
		return ""
	if not SafeFileIo.validate_relative_path(record.relative_path).is_empty():
		return ""
	return _root_dir.path_join(record.relative_path)


func asset_file_exists(asset_id: String) -> bool:
	var record: UserAssetRecord = find_asset(asset_id)
	if record == null:
		return false
	var path: String = get_asset_path(record)
	return not path.is_empty() and FileAccess.file_exists(path)
#endregion

#region Import & Delete
func import_asset(
	source_path: String,
	kind: UserAssetRecord.AssetKind,
	custom_display_name: String = ""
) -> ImportResult:
	if _manifest_corrupt:
		return ImportResult.failure("Asset manifest is corrupt; refusing to overwrite: %s" % _last_error)

	var clean_source: String = source_path.strip_edges()
	if clean_source.is_empty():
		return ImportResult.failure("Source file path must not be empty")
	if not FileAccess.file_exists(clean_source):
		return ImportResult.failure("Source file not found: %s" % clean_source)

	var ext: String = clean_source.get_extension().strip_edges().to_lower()
	var allowed: Array[String] = IMAGE_EXTENSIONS if kind == UserAssetRecord.AssetKind.IMAGE else AUDIO_EXTENSIONS
	if not allowed.has(ext):
		return ImportResult.failure("Unsupported %s extension '.%s'" % [UserAssetRecord.kind_to_string(kind), ext])

	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(clean_source)
	if bytes.is_empty():
		return ImportResult.failure("Source file is empty or unreadable: %s" % clean_source)

	var validation_err: String = _validate_payload(bytes, kind, ext)
	if not validation_err.is_empty():
		return ImportResult.failure(validation_err)

	var raw_name: String = custom_display_name.strip_edges()
	if raw_name.is_empty():
		raw_name = clean_source.get_file().get_basename().strip_edges()
	if raw_name.is_empty():
		raw_name = UserAssetRecord.kind_to_string(kind)

	var asset_id: String = _generate_unique_id(raw_name, kind)
	var subdir: String = IMAGES_SUBDIR if kind == UserAssetRecord.AssetKind.IMAGE else AUDIO_SUBDIR
	var relative_path: String = "%s/%s.%s" % [subdir, asset_id, ext]
	var target_path: String = _root_dir.path_join(relative_path)

	var write_res: SafeFileIo.WriteResult = SafeFileIo.write_bytes_safely(target_path, bytes)
	if not write_res.ok:
		return ImportResult.failure("Failed copying asset: %s" % write_res.error)

	var record := UserAssetRecord.new()
	record.asset_id = asset_id
	record.display_name = raw_name
	record.kind = kind
	record.relative_path = relative_path
	record.extension = ext
	record.byte_size = bytes.size()
	record.created_unix = int(Time.get_unix_time_from_system())

	_records.append(record)
	var manifest_res: SafeFileIo.WriteResult = _save_manifest()
	if not manifest_res.ok:
		_records.pop_back()
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(target_path)
		return ImportResult.failure("Failed updating asset manifest: %s" % manifest_res.error)

	var result := ImportResult.new()
	result.ok = true
	result.record = record.duplicate_copy()
	return result


func delete_asset(asset_id: String) -> bool:
	if _manifest_corrupt:
		ProjectLog.error("UserAssetRepository", "Refusing delete while manifest is corrupt: %s" % _last_error)
		return false
	var found_index: int = -1
	for i: int in range(_records.size()):
		if _records[i].asset_id == asset_id:
			found_index = i
			break
	if found_index < 0:
		return false

	var removed_record: UserAssetRecord = _records[found_index]
	_records.remove_at(found_index)
	var manifest_res: SafeFileIo.WriteResult = _save_manifest()
	if not manifest_res.ok:
		_records.insert(found_index, removed_record)
		_last_error = manifest_res.error
		ProjectLog.error("UserAssetRepository", "Failed updating manifest on delete: %s" % _last_error)
		return false

	var file_path: String = get_asset_path(removed_record)
	if not file_path.is_empty() and FileAccess.file_exists(file_path):
		DirAccess.remove_absolute(file_path)
	return true
#endregion

#region Runtime Resolution
func load_texture(asset_id: String) -> Texture2D:
	var record: UserAssetRecord = find_asset(asset_id)
	if record == null or record.kind != UserAssetRecord.AssetKind.IMAGE:
		return null
	var path: String = get_asset_path(record)
	if path.is_empty() or not FileAccess.file_exists(path):
		ProjectLog.warning("UserAssetRepository", "Missing image asset file for ID '%s'" % asset_id)
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if not _has_valid_image_signature(bytes, record.extension):
		ProjectLog.error("UserAssetRepository", "Invalid image header for asset ID '%s'" % asset_id)
		return null
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		ProjectLog.error("UserAssetRepository", "Failed loading image asset ID '%s'" % asset_id)
		return null
	return ImageTexture.create_from_image(image)


func load_audio_stream(asset_id: String) -> AudioStream:
	var record: UserAssetRecord = find_asset(asset_id)
	if record == null or record.kind != UserAssetRecord.AssetKind.AUDIO:
		return null
	var path: String = get_asset_path(record)
	if path.is_empty() or not FileAccess.file_exists(path):
		ProjectLog.warning("UserAssetRepository", "Missing audio asset file for ID '%s'" % asset_id)
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var stream: AudioStream = _decode_audio_bytes(bytes, record.extension)
	if stream == null:
		ProjectLog.error("UserAssetRepository", "Failed decoding audio asset ID '%s'" % asset_id)
	return stream
#endregion

#region Internal Helpers
func _save_manifest() -> SafeFileIo.WriteResult:
	var assets_payload: Array[Dictionary] = []
	for record: UserAssetRecord in _records:
		assets_payload.append(record.to_dict())
	var payload: Dictionary = {
		"format_version": MANIFEST_FORMAT_VERSION,
		"assets": assets_payload,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	return SafeFileIo.write_text_safely(get_manifest_path(), json_text)


func _generate_unique_id(display_name: String, kind: UserAssetRecord.AssetKind) -> String:
	var prefix: String = "img" if kind == UserAssetRecord.AssetKind.IMAGE else "aud"
	var slug: String = SafeFileIo.sanitize_id(display_name)
	if slug.is_empty():
		slug = "asset"
	if slug.length() > 32:
		slug = slug.substr(0, 32).trim_suffix("_").trim_suffix("-")
	var base_id: String = "%s_%s" % [prefix, slug]
	var candidate: String = base_id
	var suffix: int = 2
	while _has_id(candidate):
		candidate = "%s_%d" % [base_id, suffix]
		suffix += 1
	return candidate


func _has_id(asset_id: String) -> bool:
	for record: UserAssetRecord in _records:
		if record.asset_id == asset_id:
			return true
	return false


func _validate_payload(bytes: PackedByteArray, kind: UserAssetRecord.AssetKind, ext: String) -> String:
	if kind == UserAssetRecord.AssetKind.IMAGE:
		var image: Image = _decode_image_bytes(bytes, ext)
		if image == null or image.is_empty():
			return "File is not a valid '%s' image" % ext
		return ""
	var stream: AudioStream = _decode_audio_bytes(bytes, ext)
	if stream == null:
		return "File is not a valid '%s' audio file" % ext
	return ""


static func _decode_image_bytes(bytes: PackedByteArray, ext: String) -> Image:
	if not _has_valid_image_signature(bytes, ext):
		return null
	var image := Image.new()
	var err: Error = ERR_FILE_UNRECOGNIZED
	match ext.to_lower():
		"png":
			err = image.load_png_from_buffer(bytes)
		"jpg", "jpeg":
			err = image.load_jpg_from_buffer(bytes)
		"webp":
			err = image.load_webp_from_buffer(bytes)
		"svg":
			err = image.load_svg_from_buffer(bytes)
		_:
			return null
	if err != OK or image.is_empty():
		return null
	return image


static func _has_valid_image_signature(bytes: PackedByteArray, ext: String) -> bool:
	if bytes.is_empty():
		return false
	match ext.to_lower():
		"png":
			return (
				bytes.size() >= 8
				and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47
				and bytes[4] == 0x0D and bytes[5] == 0x0A and bytes[6] == 0x1A and bytes[7] == 0x0A
			)
		"jpg", "jpeg":
			return bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF
		"webp":
			return (
				bytes.size() >= 12
				and bytes[0] == 0x52 and bytes[1] == 0x49 and bytes[2] == 0x46 and bytes[3] == 0x46
				and bytes[8] == 0x57 and bytes[9] == 0x45 and bytes[10] == 0x42 and bytes[11] == 0x50
			)
		"svg":
			var sample_len: int = mini(bytes.size(), 512)
			var header_text: String = bytes.slice(0, sample_len).get_string_from_utf8().to_lower()
			return header_text.contains("<svg")
	return false


static func _decode_audio_bytes(bytes: PackedByteArray, ext: String) -> AudioStream:
	if bytes.is_empty():
		return null
	match ext.to_lower():
		"wav":
			if bytes.size() < 44:
				return null
			var is_riff: bool = (
				bytes[0] == 0x52 and bytes[1] == 0x49 and bytes[2] == 0x46 and bytes[3] == 0x46
				and bytes[8] == 0x57 and bytes[9] == 0x41 and bytes[10] == 0x56 and bytes[11] == 0x45
			)
			if not is_riff:
				return null
			return AudioStreamWAV.load_from_buffer(bytes)
		"ogg":
			if bytes.size() < 4:
				return null
			var is_ogg: bool = bytes[0] == 0x4F and bytes[1] == 0x67 and bytes[2] == 0x67 and bytes[3] == 0x53
			if not is_ogg:
				return null
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"mp3":
			if bytes.size() < 4:
				return null
			var is_id3: bool = bytes[0] == 0x49 and bytes[1] == 0x44 and bytes[2] == 0x33
			var is_mpeg_sync: bool = bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0
			if not is_id3 and not is_mpeg_sync:
				return null
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3
	return null
#endregion
