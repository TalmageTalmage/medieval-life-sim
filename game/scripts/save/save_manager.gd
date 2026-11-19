class_name SaveManager
extends RefCounted
## Saving and loading a world (GDD §3, PLAN step 7). A save holds the seed, the whole
## simulation state, and only the map tiles that differ from what the seed generates:
## loading generates the map again from the seed and puts the changes back.
##
## A save is a header and the world's state (WorldState.get_save_state), written with
## Godot's own variant encoding: ints, floats (to the last bit), vectors and dictionary order
## come back exactly, so a loaded world goes on precisely as the saved one would have.
## Files are zstd-compressed and written to a temporary file first, read back to check it,
## then moved over the old save, so a crash or a full disk while saving never leaves a
## half-written save in its place.
##
## The header: {"format", "version", "content" (ContentDB.content_hash), "map" (map_fingerprint),
## "seed", "tick", "day", "date", "alive"}. A save from a newer version, not a save at all, or one
## holding things this build's content doesn't have (a removed or renamed item...) won't load.
## One made with different content or different map generation loads with a warning (D19: dev
## builds change both all the time).

const FORMAT := "medieval-life-sim save"
## A save file starts with these 4 bytes, then two sizes (see _pack).
const MAGIC := "MLSS"
const HEAD_BYTES := 12
## Saves made before this format (Godot's own compressed files) start with this; they're
## still read when they can be.
const OLD_MAGIC := "GCPF"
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
	return {"format": FORMAT, "version": VERSION, "content": world.content.content_hash(), "map": map_fingerprint(world.plan),
		"seed": world.world_seed, "tick": world.clock.tick, "day": world.clock.day_index(), "date": world.clock.date_string(),
		"alive": alive}


## A hash of what the map generation makes from this plan's seed: the plan's stream, forest
## edge, road and sites, and the generated ground of the chunks around the settlements and at
## the corners. A save is laid over a map generated afresh, so if the map code has changed
## since the save, this differs and the load warns.
static func map_fingerprint(plan: WorldPlan) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes([plan.width, plan.height, plan.noise_seed, plan.stream_x, plan.forest_edge_y, plan.road_points,
		plan.hamlet_center, plan.hamlet_yard, plan.hamlet_field, plan.hamlet_pasture, plan.woodward_yard, plan.hunter_site,
		plan.town_yard, plan.town_square, plan.town_field, plan.town_pasture]))
	var chunks: Array[Vector2i] = [Vector2i.ZERO, WorldMap.tile_to_chunk(Vector2i(plan.width - 1, plan.height - 1))]
	for site: Vector2i in [plan.hamlet_center, plan.town_square.get_center(), plan.woodward_yard.get_center(), plan.hunter_site.get_center()]:
		chunks.append(WorldMap.tile_to_chunk(site))
	for c in chunks:
		ctx.update(ChunkGenerator.generate(plan, c))
	return ctx.finish().hex_encode()


## A whole save in memory (a dev snapshot, or what save_world writes before compressing it).
static func to_bytes(world: WorldState) -> PackedByteArray:
	return var_to_bytes([header(world), world.get_save_state()])


## Loads a save made by to_bytes: {"world": WorldState or null, "header", "error", "warnings"}.
## `setup` (optional) is called with the new world before its state goes in, to add any
## systems beyond the game's own (WorldState.from_save_state).
static func from_bytes(data: PackedByteArray, setup: Callable = Callable()) -> Dictionary:
	var decoded: Variant = bytes_to_var(data)
	if typeof(decoded) != TYPE_ARRAY or (decoded as Array).size() != 2:
		return _failed({}, "not a save")
	var parts: Array = decoded
	return _open(parts[0], parts[1], setup)


## Writes the world's save to `path` (e.g. "user://saves/world-1/autosave.save"), making
## its folder if need be. Returns OK or the error; on an error the old save is left as it was.
static func save_world(world: WorldState, path: String) -> Error:
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return made
	var temp := path + TEMP_SUFFIX
	var packed := _pack(to_bytes(world))
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(packed)
	file.close()
	# Writes are buffered and close() reports nothing (a full disk, say), so the file is read
	# back and must match before it replaces the old save.
	if FileAccess.get_file_as_bytes(temp) != packed:
		DirAccess.remove_absolute(temp)
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temp, path)


## Reads only a save's header (to show what's in a slot): empty if there is no readable save.
static func read_header(path: String) -> Dictionary:
	var data := _read(path)
	if data.is_empty():
		return {}
	var decoded: Variant = bytes_to_var(data)
	if typeof(decoded) == TYPE_ARRAY and (decoded as Array).size() == 2 and typeof(decoded[0]) == TYPE_DICTIONARY:
		return decoded[0]
	return {}


## Loads a world from a save file: {"world": WorldState or null, "header", "error", "warnings"}.
## `setup` as for from_bytes.
static func load_world(path: String, setup: Callable = Callable()) -> Dictionary:
	if not exists(path):
		return _failed({}, "no save at %s" % path)
	var data := _read(path)
	if data.is_empty():
		return _failed({}, "%s is not a whole save" % path)
	return from_bytes(data, setup)


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + TEMP_SUFFIX)


## A save file's bytes: MAGIC, the size of the save's data (to_bytes) and of that data
## zstd-compressed (both 32-bit), then the compressed data.
static func _pack(data: PackedByteArray) -> PackedByteArray:
	var compressed := data.compress(FileAccess.COMPRESSION_ZSTD)
	var out := MAGIC.to_ascii_buffer()
	out.resize(HEAD_BYTES)
	out.encode_u32(4, data.size())
	out.encode_u32(8, compressed.size())
	out.append_array(compressed)
	return out


## The save's data from a file's bytes, or empty if they aren't a whole save (cut short, or
## not a save at all).
static func _unpack(packed: PackedByteArray) -> PackedByteArray:
	if packed.size() < HEAD_BYTES or packed.slice(0, 4).get_string_from_ascii() != MAGIC:
		return PackedByteArray()
	var size := packed.decode_u32(4)
	if packed.size() != HEAD_BYTES + packed.decode_u32(8) or size == 0:
		return PackedByteArray()
	var data := packed.slice(HEAD_BYTES).decompress(size, FileAccess.COMPRESSION_ZSTD)
	return data if data.size() == size else PackedByteArray()


## The save's data from its file, or (if the game stopped between writing a save and moving
## it into place) from the finished temporary one. Empty if neither is a whole save.
static func _read(path: String) -> PackedByteArray:
	for candidate: String in [path, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(candidate):
			var bytes := FileAccess.get_file_as_bytes(candidate)
			var data := _unpack(bytes)
			if data.is_empty() and bytes.slice(0, 4).get_string_from_ascii() == OLD_MAGIC:
				data = _read_old(candidate)
			if not data.is_empty():
				return data
	return PackedByteArray()


## A save in the first format (Godot's compressed file holding the header and the state),
## as to_bytes gives it, or empty. Best effort: that format can't tell a file cut short.
static func _read_old(path: String) -> PackedByteArray:
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return PackedByteArray()
	var head: Variant = file.get_var()
	var state: Variant = file.get_var()
	if typeof(head) != TYPE_DICTIONARY or typeof(state) != TYPE_DICTIONARY:
		return PackedByteArray()
	return var_to_bytes([head, state])


static func _open(head: Variant, state: Variant, setup: Callable = Callable()) -> Dictionary:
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
	var world := WorldState.from_save_state(state, setup)
	var missing := world.missing_content()
	if not missing.is_empty():
		return _failed(h, "the save holds things this build's content doesn't have: %s" % ", ".join(missing))
	# Saves from before the map fingerprint have nothing to check.
	if h.has("map") and str(h["map"]) != map_fingerprint(world.plan):
		warnings.append("the map is generated differently from when the save was made: buildings and changed tiles may not fit the ground")
	warnings.append_array(world.load_warnings)
	return {"world": world, "header": h, "error": "", "warnings": warnings}


static func _failed(head: Dictionary, why: String) -> Dictionary:
	return {"world": null, "header": head, "error": why, "warnings": PackedStringArray()}
