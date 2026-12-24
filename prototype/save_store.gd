extends RefCounted

const SAVE_FORMAT := "geode_shift_save"
const SCHEMA_VERSION := 1
const BACKUP_SUFFIX := ".bak"
const TEMP_SUFFIX := ".tmp"


static func write(path: String, data: Dictionary) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER


	var temp_path := path + TEMP_SUFFIX
	var backup_path := path + BACKUP_SUFFIX
	var err := _write_temp(temp_path, data)
	if err == OK:

		if _read_envelope(path) != null:
			err = _rotate_backup(path, backup_path)
		if err == OK:
			err = DirAccess.rename_absolute(temp_path, path)
	if err != OK:
		DirAccess.remove_absolute(temp_path)
	return err


static func read_candidates(path: String) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	if path.is_empty():
		return candidates
	for candidate_path in [path, path + BACKUP_SUFFIX]:
		var envelope: Variant = _read_envelope(candidate_path)
		if envelope != null:
			candidates.append(envelope["data"])
	return candidates


static func _write_temp(path: String, data: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_var({ "format": SAVE_FORMAT, "version": SCHEMA_VERSION, "data": data }, false):
		var store_error := file.get_error()
		file.close()
		return store_error if store_error != OK else ERR_FILE_CANT_WRITE
	file.flush()
	var flush_error := file.get_error()
	file.close()
	if flush_error != OK:
		return flush_error
	return OK if _read_envelope(path) != null else ERR_FILE_CORRUPT


static func _rotate_backup(primary_path: String, backup_path: String) -> Error:
	var staged_backup := backup_path + TEMP_SUFFIX
	var err := DirAccess.copy_absolute(primary_path, staged_backup)
	if err == OK:
		if _read_envelope(staged_backup) == null:
			err = ERR_FILE_CORRUPT
		else:
			err = DirAccess.rename_absolute(staged_backup, backup_path)
	if err != OK:
		DirAccess.remove_absolute(staged_backup)
	return err


static func _read_envelope(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null



	var length := file.get_length()
	if length < 8 or file.get_32() != length - 4:
		return null
	file.seek(0)
	var envelope: Variant = file.get_var(false)
	if file.get_error() != OK or file.get_position() != length:
		return null
	if not envelope is Dictionary:
		return null
	var format: Variant = envelope.get("format")
	var version: Variant = envelope.get("version")
	if typeof(format) != TYPE_STRING or format != SAVE_FORMAT:
		return null
	if typeof(version) != TYPE_INT or version != SCHEMA_VERSION:
		return null
	if not envelope.get("data") is Dictionary:
		return null
	return envelope
