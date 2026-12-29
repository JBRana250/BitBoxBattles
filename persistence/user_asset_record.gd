class_name UserAssetRecord
extends RefCounted
## Typed metadata record for one user-imported image or audio asset.
## Handles validation and conversion to/from JSON-compatible dictionaries.

#region Types
enum AssetKind {
	IMAGE = 0,
	AUDIO = 1,
}
#endregion

#region Properties
var asset_id: String = ""
var display_name: String = ""
var kind: AssetKind = AssetKind.IMAGE
var relative_path: String = ""
var extension: String = ""
var byte_size: int = 0
var created_unix: int = 0
#endregion

#region Helpers & Validation
static func kind_to_string(asset_kind: AssetKind) -> String:
	return "audio" if asset_kind == AssetKind.AUDIO else "image"


static func string_to_kind(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"image":
			return AssetKind.IMAGE
		"audio":
			return AssetKind.AUDIO
	return -1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if asset_id.strip_edges().is_empty():
		errors.append("asset_id must not be empty")
	elif SafeFileIo.sanitize_id(asset_id) != asset_id:
		errors.append("asset_id '%s' contains invalid characters" % asset_id)
	if display_name.strip_edges().is_empty():
		errors.append("display_name must not be empty")
	if kind != AssetKind.IMAGE and kind != AssetKind.AUDIO:
		errors.append("invalid asset kind")
	var rel_err: String = SafeFileIo.validate_relative_path(relative_path)
	if not rel_err.is_empty():
		errors.append("relative_path invalid: %s" % rel_err)
	if extension.strip_edges().is_empty():
		errors.append("extension must not be empty")
	if byte_size < 0:
		errors.append("byte_size must not be negative")
	return errors


func duplicate_copy() -> UserAssetRecord:
	var copy := UserAssetRecord.new()
	copy.asset_id = asset_id
	copy.display_name = display_name
	copy.kind = kind
	copy.relative_path = relative_path
	copy.extension = extension
	copy.byte_size = byte_size
	copy.created_unix = created_unix
	return copy
#endregion

#region JSON Conversion
func to_dict() -> Dictionary:
	return {
		"asset_id": asset_id,
		"display_name": display_name,
		"kind": kind_to_string(kind),
		"relative_path": relative_path,
		"extension": extension,
		"byte_size": byte_size,
		"created_unix": created_unix,
	}


static func from_dict(data: Dictionary) -> UserAssetRecord:
	if not data.has("asset_id") or not data.has("kind") or not data.has("relative_path"):
		return null
	if not (data["asset_id"] is String) or not (data["kind"] is String) or not (data["relative_path"] is String):
		return null
	var parsed_kind: int = string_to_kind(str(data["kind"]))
	if parsed_kind < 0:
		return null

	var record := UserAssetRecord.new()
	record.asset_id = str(data["asset_id"]).strip_edges()
	record.kind = parsed_kind as AssetKind
	record.relative_path = str(data["relative_path"])
	record.extension = str(data.get("extension", record.relative_path.get_extension())).strip_edges().to_lower()
	record.display_name = str(data.get("display_name", record.asset_id)).strip_edges()

	var raw_size: Variant = data.get("byte_size", 0)
	if raw_size is int or raw_size is float:
		record.byte_size = int(raw_size)
	else:
		return null

	var raw_created: Variant = data.get("created_unix", 0)
	if raw_created is int or raw_created is float:
		record.created_unix = int(raw_created)
	else:
		return null

	if not record.validate().is_empty():
		return null
	return record
#endregion
