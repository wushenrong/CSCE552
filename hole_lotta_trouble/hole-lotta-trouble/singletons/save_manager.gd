extends Node


# The autosave is written by Save & Exit and on window close, the others by the Save Game menu
const SLOTS = ["autosave", "slot_1", "slot_2"]
const SAVE_DIR = "user://saves/"
# Bump when the save format changes, older saves then count as empty
const SAVE_VERSION = 3

# The single save from before slots, moved into the autosave on first launch
const OLD_SAVE_FILE = "user://savegame.save"
const OLD_TEMP_FILE = "user://savegame.save.tmp"
const OLD_SAVE_VERSION = 2

# The autosave takes the run's save name, or this when the run was never named
const NEW_SAVE_NAME = "New Save"
# What autosaves were called before they took the run's name
const OLD_AUTOSAVE_NAME = "Autosave"


# Filled by set_pending_slot, picked up once by the GameWorld when it starts
var pending_run := {}

# Where the current run was loaded from or last saved to, so the save menu can prefill the name.
# current_slot is never the autosave, current_name is the run's name wherever it came from
var current_slot := ""
var current_name := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_migrate_old_save()


# The name the autosave is written under
func run_name() -> String:
	return current_name if current_name != "" else NEW_SAVE_NAME


# Called by the main and pause menus to enable Continue and Load
func has_save_file() -> bool:
	return latest_slot() != ""


# Returns "" when every slot is empty
func latest_slot() -> String:
	var latest := ""
	var latest_time := -1

	for slot in SLOTS:
		var info := slot_info(slot)
		if not info.is_empty() and info["saved_at"] > latest_time:
			latest = slot
			latest_time = info["saved_at"]

	return latest


# Returns {"name", "saved_at"}, or an empty Dictionary for an empty slot
func slot_info(slot: String) -> Dictionary:
	var data := _load_slot(slot)
	if data.is_empty():
		return {}

	return {"name": data["name"], "saved_at": data["saved_at"]}


# run: one Dictionary per GameWorld child, see GameWorld.save_game
func save_slot(slot: String, run: Dictionary, save_name: String) -> bool:
	if not slot in SLOTS:
		push_error("Could not save the game: no save slot called %s" % slot)
		return false

	var saved := _write_slot(slot, {
		"version": SAVE_VERSION,
		"name": save_name,
		"saved_at": int(Time.get_unix_time_from_system()),
		"run": run,
	})

	# The autosave slot isn't picked by the player, so it isn't offered back to them
	if saved:
		current_name = save_name
		if slot != "autosave":
			current_slot = slot

	return saved


# Called by the menus right before they change to the GameWorld
func set_pending_slot(slot: String) -> void:
	var data := _load_slot(slot)
	pending_run = data.get("run", {})

	current_slot = slot if slot != "autosave" and not data.is_empty() else ""
	current_name = data.get("name", "")

	# Older autosaves were all called "Autosave", the next one names the run fresh
	if current_name == OLD_AUTOSAVE_NAME:
		current_name = ""


# Returns the run once, so a later fresh GameWorld doesn't load it again
func take_pending_run() -> Dictionary:
	var run := pending_run
	pending_run = {}
	return run


# Called by New Game, the next GameWorld starts fresh
func clear_pending() -> void:
	pending_run = {}
	current_slot = ""
	current_name = ""


func _slot_path(slot: String) -> String:
	return SAVE_DIR + slot + ".save"


# Returns the whole save ({"version", "name", "saved_at", "run"}) or {} when there is none
func _load_slot(slot: String) -> Dictionary:
	if not slot in SLOTS:
		return {}

	var path := _slot_path(slot)
	var data := _read_save(path)
	if not data.is_empty():
		return data

	# A crash between writing and renaming leaves only the temp file
	data = _read_save(path + ".tmp")
	if not data.is_empty():
		DirAccess.rename_absolute(path + ".tmp", path)

	return data


func _write_slot(slot: String, data: Dictionary) -> bool:
	var path := _slot_path(slot)
	# Written first, then renamed over the save, so a crash mid-write never breaks the old save
	var temp_path := path + ".tmp"

	var save_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if save_file == null:
		push_error("Could not save the game: %s" % error_string(FileAccess.get_open_error()))
		return false

	save_file.store_line(JSON.stringify(data))
	save_file.close()

	# Read it back so a half-written file never replaces a good save
	if _read_save(temp_path).is_empty():
		push_error("Could not save the game: the written save did not read back")
		return false

	var error := DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		push_error("Could not save the game: %s" % error_string(error))
		return false

	return true


# A missing, empty, corrupt or old-version file reads as no save
func _read_save(path: String) -> Dictionary:
	var data = _read_json(path)
	if not data is Dictionary or data.get("version") != SAVE_VERSION:
		return {}

	if not data.get("run") is Dictionary or data["run"].is_empty():
		return {}

	# JSON numbers come back as floats
	var saved_at = data.get("saved_at")
	if not data.get("name") is String or not (saved_at is float or saved_at is int):
		return {}

	data["saved_at"] = int(saved_at)
	return data


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null

	var save_file := FileAccess.open(path, FileAccess.READ)
	if save_file == null:
		return null

	# JSON.new().parse fails quietly, JSON.parse_string would log an error for a corrupt save
	var json := JSON.new()
	if json.parse(save_file.get_line()) != OK:
		return null

	return json.data


# The old file is left in place, it is only read while the autosave is empty
func _migrate_old_save() -> void:
	if not slot_info("autosave").is_empty():
		return

	for path in [OLD_SAVE_FILE, OLD_TEMP_FILE]:
		var data = _read_json(path)
		if not data is Dictionary or data.get("version") != OLD_SAVE_VERSION:
			continue
		if not data.get("run") is Dictionary or data["run"].is_empty():
			continue

		_write_slot("autosave", {
			"version": SAVE_VERSION,
			"name": NEW_SAVE_NAME,
			# The old format had no date, the file's own time is the closest match
			"saved_at": FileAccess.get_modified_time(path),
			"run": data["run"],
		})
		return
