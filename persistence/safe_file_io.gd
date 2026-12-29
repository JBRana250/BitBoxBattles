class_name SafeFileIo
extends RefCounted
## Validates storage paths and performs safe atomic file writes and reads.
## Replaces target files via temp-file + backup rename so failed writes preserve existing saves.

#region Constants
const MAX_PATH_LENGTH: int = 512
#endregion

#region Types
class WriteResult extends RefCounted:
	var ok: bool = false
	var error: String = ""

	static func success() -> WriteResult:
		var r := WriteResult.new()
		r.ok = true
		return r

	static func failure(message: String) -> WriteResult:
		var r := WriteResult.new()
		r.ok = false
		r.error = message
		return r


class ReadTextResult extends RefCounted:
	var ok: bool = false
	var text: String = ""
	var error: String = ""
	var file_missing: bool = false
#endregion

#region Path Validation
static func validate_relative_path(relative_path: String) -> String:
	if relative_path.is_empty():
		return "path must not be empty"
	if relative_path.length() > MAX_PATH_LENGTH:
		return "path exceeds maximum length"
	if relative_path.begins_with("/") or relative_path.begins_with("\\"):
		return "path must be relative"
	if relative_path.contains(":") or relative_path.contains("\\"):
		return "path must not contain drive letters or backslashes"
	for i: int in range(relative_path.length()):
		if relative_path.unicode_at(i) < 32:
			return "path must not contain control characters"
	var parts: PackedStringArray = relative_path.split("/", false)
	if parts.is_empty():
		return "path must not be empty"
	for part: String in parts:
		if part == "." or part == "..":
			return "path must not contain traversal segments"
	return ""


static func validate_storage_dir(storage_dir: String) -> String:
	if storage_dir.strip_edges().is_empty():
		return "storage directory must not be empty"
	if storage_dir.contains(".."):
		return "storage directory must not contain '..'"
	for i: int in range(storage_dir.length()):
		if storage_dir.unicode_at(i) < 32:
			return "storage directory must not contain control characters"
	return ""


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
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")
#endregion

#region Safe Read & Atomic Write
static func read_text_safely(path: String) -> ReadTextResult:
	var result := ReadTextResult.new()
	if path.strip_edges().is_empty():
		result.error = "File path is empty"
		return result
	if not FileAccess.file_exists(path):
		result.file_missing = true
		result.error = "File does not exist: %s" % path
		return result
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		var open_err: Error = FileAccess.get_open_error()
		result.error = "Failed to open file '%s' (error %d)" % [path, open_err]
		return result
	result.text = file.get_as_text()
	var read_err: Error = file.get_error()
	file.close()
	if read_err != OK and read_err != ERR_FILE_EOF:
		result.error = "Failed reading file '%s' (error %d)" % [path, read_err]
		return result
	result.ok = true
	return result


static func write_text_safely(target_path: String, content: String) -> WriteResult:
	return write_bytes_safely(target_path, content.to_utf8_buffer())


static func write_bytes_safely(target_path: String, bytes: PackedByteArray) -> WriteResult:
	if target_path.strip_edges().is_empty():
		return WriteResult.failure("Target path must not be empty")
	var parent_dir: String = target_path.get_base_dir()
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
	if dir_err != OK:
		return WriteResult.failure("Could not create directory '%s' (error %d)" % [parent_dir, dir_err])

	var temp_path: String = _make_sibling_path(target_path, "tmp")
	var backup_path: String = _make_sibling_path(target_path, "bak")
	_remove_if_exists(temp_path)

	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		var open_err: Error = FileAccess.get_open_error()
		return WriteResult.failure("Could not open temp file '%s' (error %d)" % [temp_path, open_err])

	file.store_buffer(bytes)
	file.flush()
	var write_err: Error = file.get_error()
	file.close()

	if write_err != OK:
		_remove_if_exists(temp_path)
		return WriteResult.failure("Failed writing temp file '%s' (error %d)" % [temp_path, write_err])

	if not FileAccess.file_exists(temp_path):
		return WriteResult.failure("Temp file disappeared before commit: %s" % temp_path)

	var had_existing: bool = FileAccess.file_exists(target_path)
	if had_existing:
		_remove_if_exists(backup_path)
		var bak_err: Error = DirAccess.rename_absolute(target_path, backup_path)
		if bak_err != OK:
			_remove_if_exists(temp_path)
			return WriteResult.failure("Could not protect existing file '%s' (error %d)" % [target_path, bak_err])

	var commit_err: Error = DirAccess.rename_absolute(temp_path, target_path)
	if commit_err != OK:
		_remove_if_exists(temp_path)
		if had_existing and FileAccess.file_exists(backup_path):
			var restore_err: Error = DirAccess.rename_absolute(backup_path, target_path)
			if restore_err != OK:
				ProjectLog.error("SafeFileIo", "CRITICAL: Failed to restore backup '%s' to '%s' (error %d)" % [backup_path, target_path, restore_err])
		return WriteResult.failure("Could not commit '%s' (error %d)" % [target_path, commit_err])

	if had_existing:
		_remove_if_exists(backup_path)
	return WriteResult.success()


static func _make_sibling_path(target_path: String, tag: String) -> String:
	return "%s.%s" % [target_path, tag]


static func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
#endregion
