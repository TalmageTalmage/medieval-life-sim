class_name SaveManager
extends RefCounted
## Saving and loading a world (GDD §3, PLAN step 7). A save holds the seed, the whole
## simulation state, and only the map tiles that differ from what the seed generates:
## loading generates the map again from the seed and puts the changes back.
##
## A save is a header and the world's state (WorldState.get_save_state), each written with
## Godot's own variant encoding: ints, floats (to the last bit), vectors and dictionary order
## come back exactly, so a loaded world goes on precisely as the saved one would have.
## Files are zstd-compressed and written to a temporary file first, then moved over the
## old save, so a crash while saving never leaves a half-written save behind.
##
## The header: {"format", "version", "content" (ContentDB.content_hash), "seed", "tick", "day",
## "date", "alive"}. A save from a newer version, or not a save at all, won't load; one made
## with different content loads with a warning (dev builds change content all the time).

const FORMAT := "medieval-life-sim save"
const VERSION := 1
const EXTENSION := ".save"
const TEMP_SUFFIX := ".tmp"
## Where saves live: one folder per world, with its one autosave slot (GDD §3).
const SAVES_DIR := "user://saves"
## The game autosaves this often in real time (GDD §41), and on quit.
const AUTOSAVE_SECONDS := 600.0


## A world's one save slot. Worlds are named by their seed until Phase 2 names them.
static func slot_path(world_seed: int) -> String:
	return "%s/world-%d/autosave%s" % [SAVES_DIR, world_seed, EXTENSION]


## The save's header for a world.
static func header(world: WorldState) -> Dictionary:
	var alive := 0
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).alive:
			alive += 1
	return {"format": FORMAT, "version": VERSION, "content": world.content.content_hash(), "seed": world.world_seed,
		"tick": world.clock.tick, "day": world.clock.day_index(), "date": world.clock.date_string(), "alive": alive}


## A whole save in memory (a dev snapshot, or what save_world writes, uncompressed).
static func to_bytes(world: WorldState) -> PackedByteArray:
	return var_to_bytes([header(world), world.get_save_state()])


## Loads a save made by to_bytes: {"world": WorldState or null, "header", "error", "warnings"}.
static func from_bytes(data: PackedByteArray) -> Dictionary:
	var decoded: Variant = bytes_to_var(data)
	if typeof(decoded) != TYPE_ARRAY or (decoded as Array).size() != 2:
		return _failed({}, "not a save")
	var parts: Array = decoded
	return _open(parts[0], parts[1])


## Writes the world's save to `path` (e.g. "user://saves/world-1/autosave.save"), making
## its folder if need be. Returns OK or the error.
static func save_world(world: WorldState, path: String) -> Error:
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return made
	var temp := path + TEMP_SUFFIX
	var file := FileAccess.open_compressed(temp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var(header(world))
	file.store_var(world.get_save_state())
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(temp)
		return error
	return DirAccess.rename_absolute(temp, path)


## Reads only a save's header (to show what's in a slot): empty if there is no readable save.
static func read_header(path: String) -> Dictionary:
	var file := _open_file(path)
	if file == null:
		return {}
	var head: Variant = file.get_var()
	return head if typeof(head) == TYPE_DICTIONARY else {}


## Loads a world from a save file: {"world": WorldState or null, "header", "error", "warnings"}.
static func load_world(path: String) -> Dictionary:
	var file := _open_file(path)
	if file == null:
		return _failed({}, "no save at %s" % path)
	var head: Variant = file.get_var()
	if typeof(head) != TYPE_DICTIONARY:
		return _failed({}, "%s is not a save" % path)
	var state: Variant = file.get_var()
	if file.get_error() != OK and file.get_error() != ERR_FILE_EOF:
		return _failed(head, "could not read %s (error %d)" % [path, file.get_error()])
	return _open(head, state)


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + TEMP_SUFFIX)


## The save file, or (if the game stopped between writing a save and moving it into place)
## the finished temporary one.
static func _open_file(path: String) -> FileAccess:
	for candidate in [path, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(candidate):
			var file := FileAccess.open_compressed(candidate, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
			if file != null:
				return file
	return null


static func _open(head: Variant, state: Variant) -> Dictionary:
	if typeof(head) != TYPE_DICTIONARY or (head as Dictionary).get("format", "") != FORMAT:
		return _failed({}, "not a save")
	var h: Dictionary = head
	var version := int(h.get("version", 0))
	if version > VERSION:
		return _failed(h, "the save is from a newer version (%d; this build reads up to %d)" % [version, VERSION])
	if version < 1:
		return _failed(h, "unknown save version %d" % version)
	if typeof(state) != TYPE_DICTIONARY:
		return _failed(h, "the save has no world in it")
	var warnings := PackedStringArray()
	if str(h.get("content", "")) != ContentDB.shared().content_hash():
		warnings.append("the save was made with different content (items, recipes...): it may not behave as it did")
	var world := WorldState.from_save_state(state)
	return {"world": world, "header": h, "error": "", "warnings": warnings}


static func _failed(head: Dictionary, why: String) -> Dictionary:
	return {"world": null, "header": head, "error": why, "warnings": PackedStringArray()}
