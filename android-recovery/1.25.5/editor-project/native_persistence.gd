extends RefCounted
## Native readers share one validity rule. A valid empty primary is a reset, not damage.
const SETTINGS := "user://nullroom_settings.cfg"
const SAVE := "user://nullroom_save_v1.json"
const SLOT := "dark_ruins_hd_dawn_v1"
const ROOM_PROGRESS := "room_progress"
const PROLOGUE_COMPLETED := "prologue_completed"
const CAMPAIGN_SELECTOR := "user://nullroom_campaign_active.json"
const MIRROR_STORY := "mirror_story_v2"
const CAMPAIGN_PREFIX := "user://nullroom_campaign_"

static func whole(value: Variant) -> bool:
	if value is int: return true
	if value is String: return value.is_valid_int()
	return value is float and is_finite(value) and absf(value) < 9.0e18 and value == floorf(value)

static func readable_slot(bundle: Dictionary) -> bool:
	var slot: Variant = bundle.get(SLOT, {})
	if not slot is Dictionary: return false
	for field in ["level", "cp", "cleared_through", "ash_stock", "watcher_map_revision"]:
		if slot.has(field) and not whole(slot[field]): return false
	var level := int(slot.get("level", 1))
	var clear := int(slot.get("cleared_through", 0))
	if level < 1 or level > 6 or clear < 0 or clear > 6: return false
	for data in [slot, slot.get("mage_journey", {})]:
		if not data is Dictionary: continue
		for field in ["complete", "ash_mage_spoken", "met", "ending"]:
			if data.has(field) and not typeof(data[field]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]: return false
	return true

static func read_bundle(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var decoder := JSON.new()
	if decoder.parse(FileAccess.get_file_as_string(path)) != OK: return null
	return decoder.data if decoder.data is Dictionary else null

# The selector is the sole reset commit. Its absence means legacy paths; an
# unreadable selector never falls back to the previous campaign files.
static func _selector() -> Variant:
	if DirAccess.dir_exists_absolute(CAMPAIGN_SELECTOR):
		return null
	if not FileAccess.file_exists(CAMPAIGN_SELECTOR):
		return {}
	var data: Variant = read_bundle(CAMPAIGN_SELECTOR)
	if data == null or not data.get("id") is String or not data.get("metadata") is Dictionary:
		return null
	var id: String = data.id
	if id.length() != 32:
		return null
	for ch in id:
		if not "0123456789abcdef".contains(ch):
			return null
	return data

static func campaign_save_path() -> String:
	var selection: Variant = _selector()
	if selection == null:
		return ""
	return SAVE if selection.is_empty() else CAMPAIGN_PREFIX + selection.id + ".json"

static func _room_state_path() -> String:
	var selection: Variant = _selector()
	if selection == null:
		return ""
	return SETTINGS if selection.is_empty() else CAMPAIGN_PREFIX + selection.id + ".cfg"

static func campaign_bundle() -> Dictionary:
	var selection: Variant = _selector()
	if selection == null:
		return {}
	var existing: Dictionary = {} if selection.is_empty() else selection.metadata.duplicate(true)
	existing.erase(SLOT)
	var path: String = SAVE if selection.is_empty() else CAMPAIGN_PREFIX + selection.id + ".json"
	var primary: Variant = read_bundle(path)
	if primary == null:
		primary = read_bundle(path + ".bak")
	if primary is Dictionary:
		existing.merge(primary, true)
	if not readable_slot(existing):
		# Keep unrelated metadata even if only the slot was unreadable.
		existing.erase(SLOT)
		var backup: Variant = read_bundle(path + ".bak")
		if backup != null and backup.has(SLOT) and readable_slot(backup):
			existing[SLOT] = backup[SLOT]
	return existing

static func read_room_state() -> ConfigFile:
	var cfg := ConfigFile.new()
	var path := _room_state_path()
	if not path.is_empty() and cfg.load(path) != OK:
		cfg.clear()
	return cfg

static func set_room_state(section: String, key: String, value: Variant, suffix := ".tmp") -> bool:
	var path := _room_state_path()
	if path.is_empty():
		return false
	return _set_cfg(path, section, key, value, suffix)

static func reset_campaign() -> Error:
	var selection: Variant = _selector()
	if selection == null:
		return ERR_FILE_CORRUPT
	var metadata := campaign_bundle()
	# Older builds may only have stored the touch scheme inside the slot.
	var slot: Dictionary = metadata.get(SLOT, {})
	if not metadata.has("nullroom_move_mode") and slot.get("mode") is String:
		metadata["nullroom_move_mode"] = slot.mode
	metadata.erase(SLOT)
	var id: String = Crypto.new().generate_random_bytes(16).hex_encode()
	if id.length() != 32:
		return ERR_CANT_CREATE
	var prefix := CAMPAIGN_PREFIX + id
	for suffix in [".json", ".json.bak", ".cfg"]:
		if FileAccess.file_exists(prefix + suffix) or DirAccess.dir_exists_absolute(prefix + suffix):
			return ERR_ALREADY_EXISTS
	# No changes to the previous JSON, its backup, or the settings CFG. A crash
	# before rename leaves the old selector; after rename all readers see only
	# the new paths, even when neither has been written yet.
	return replace_text(CAMPAIGN_SELECTOR, JSON.stringify({"id": id, "metadata": metadata}), ".reset.tmp")

static func prepare_new_campaign() -> Error:
	var selection: Variant = _selector()
	var path := campaign_save_path()
	if selection == null or path.is_empty():
		return ERR_FILE_CORRUPT
	var room_path := _room_state_path()
	var cfg := ConfigFile.new()
	var bad_room_state := DirAccess.dir_exists_absolute(room_path) or (FileAccess.file_exists(room_path) and cfg.load(room_path) != OK)
	# Truly fresh installs and preferences-only installs need no disk write.
	# Isolate unreadable story storage rather than overwriting it or failing to
	# record the new prologue later.
	if not bad_room_state and not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak") and not DirAccess.dir_exists_absolute(path) and not cfg.has_section(ROOM_PROGRESS) and not cfg.has_section(MIRROR_STORY):
		return OK
	return reset_campaign()

static func has_resumable_progress() -> bool:
	var cfg := read_room_state()
	var prologue: Variant = cfg.get_value(ROOM_PROGRESS, PROLOGUE_COMPLETED, false)
	if prologue is bool and prologue:
		return true
	var mirror_stage: Variant = cfg.get_value(MIRROR_STORY, "stage", 0)
	if whole(mirror_stage) and int(mirror_stage) in [1, 2, 3]:
		return true
	var bundle := campaign_bundle()
	var slot: Dictionary = bundle.get(SLOT, {})
	# Stable IDs cover current lanterns (0–6) and older eight-lantern saves.
	var checkpoint := int(slot.get("cp", -1))
	if (checkpoint >= 0 and checkpoint <= 7) or int(slot.get("cleared_through", 0)) > 0:
		return true
	# Older campaigns expressed progression through the current chapter and
	# complete flag instead of cleared_through.
	if not slot.has("cleared_through") and int(slot.get("level", 1)) > 1:
		return true
	var complete: Variant = slot.get("complete", false)
	if complete == true or (whole(complete) and int(complete) == 1):
		return true
	var claims: Variant = slot.get("coin_claims", {})
	if claims is Dictionary:
		for claim: Variant in claims.values():
			if claim is bool and claim:
				return true
	return false

static func replace_text(path: String, value: String, suffix := ".tmp", save_backup := false) -> Error:
	# Stage bytes in the same directory. Never remove a path we did not open.
	var temp := path + suffix
	var stream := FileAccess.open(temp, FileAccess.WRITE)
	if stream == null: return FileAccess.get_open_error()
	var bytes := value.to_utf8_buffer()
	var stored := stream.store_buffer(bytes)
	stream.flush()
	var written := stream.get_error()
	stream.close()
	if not stored or written != OK or FileAccess.get_file_as_bytes(temp) != bytes:
		DirAccess.remove_absolute(temp)
		return ERR_FILE_CANT_WRITE
	if save_backup:
		# Avoid rotating a known-good backup if staging itself failed.
		var previous: Variant = read_bundle(path)
		if previous != null and readable_slot(previous) and replace_text(path + ".bak", JSON.stringify(previous)) != OK:
			push_warning("Could not refresh the DARK RUINS save backup.")
	var moved := DirAccess.rename_absolute(temp, path)
	if moved != OK: DirAccess.remove_absolute(temp)
	return moved

static func set_preference(section: String, key: String, value: Variant, suffix := ".tmp") -> bool:
	return _set_cfg(SETTINGS, section, key, value, suffix)

static func _set_cfg(path: String, section: String, key: String, value: Variant, suffix: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK and FileAccess.file_exists(path):
		push_warning("Settings unreadable; preserving the original file.")
		return false
	cfg.set_value(section, key, value)
	if replace_text(path, cfg.encode_to_text(), suffix) != OK:
		push_warning("Settings write failed; preserving the original file.")
		return false
	return true
