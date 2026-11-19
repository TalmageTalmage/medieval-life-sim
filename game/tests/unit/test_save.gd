extends TestCase
## Saving and loading (step 7): a save round trip gives back the same state, and the loaded
## world goes on exactly as the saved one does.

const SAVE_DIR := "user://test_saves"


func _village(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	StartingPeople.populate(world, StartingVillage.build(world))
	return world


## A copy of a world through a save in memory.
func _reload(world: WorldState) -> WorldState:
	var loaded := SaveManager.from_bytes(SaveManager.to_bytes(world))
	assert_eq(loaded["error"], "")
	assert_eq((loaded["warnings"] as PackedStringArray).size(), 0, "same content, no warnings")
	return loaded["world"]


func test_round_trip_mid_day_gives_the_same_state() -> void:
	var world := _village(3)
	# Into day 2, mid-afternoon: people are half way through walks and work.
	world.run_ticks(world.ticks_until_next_day() + 13 * SimClock.TICKS_PER_HOUR + 617)
	var copy := _reload(world)
	assert_eq(copy.compute_hash(), world.compute_hash(), "same state hash")
	assert_eq(copy.daily_hashes, world.daily_hashes, "the day's hash history comes along")
	# Saving the loaded world again gives the very same bytes: every value, and the order of
	# every dictionary, came back as it was.
	assert_true(SaveManager.to_bytes(copy) == SaveManager.to_bytes(world), "re-saved bytes are identical")
	assert_eq(copy.ledger.verify().size(), 0, "the ledger balances after loading")


func test_loaded_world_runs_on_exactly_as_the_saved_one() -> void:
	var world := _village(5)
	world.run_ticks(9 * SimClock.TICKS_PER_HOUR + 333)  # 15:05 on the first day
	var copy := _reload(world)
	var ticks := world.ticks_until_next_day() + SimClock.TICKS_PER_DAY + 4321
	world.run_ticks(ticks)
	copy.run_ticks(ticks)
	assert_eq(copy.daily_hashes, world.daily_hashes, "the same daily hashes")
	assert_eq(copy.compute_hash(), world.compute_hash(), "the same state after")
	assert_eq(copy.ledger_problems.size(), 0)


func test_save_file_round_trip() -> void:
	var world := _village(2)
	world.run_ticks(5 * SimClock.TICKS_PER_HOUR)
	var path := SAVE_DIR + "/world-2/autosave" + SaveManager.EXTENSION
	assert_eq(SaveManager.save_world(world, path), OK)
	assert_true(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + SaveManager.TEMP_SUFFIX), "the temporary file is moved into place")
	var head := SaveManager.read_header(path)
	assert_eq(int(head["seed"]), 2)
	assert_eq(int(head["tick"]), world.clock.tick)
	assert_eq(int(head["alive"]), 36)
	# Saving again over it replaces it.
	world.run_ticks(100)
	assert_eq(SaveManager.save_world(world, path), OK)
	var loaded := SaveManager.load_world(path)
	assert_eq(loaded["error"], "")
	var copy: WorldState = loaded["world"]
	assert_eq(copy.compute_hash(), world.compute_hash())
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_base_dir())
	DirAccess.remove_absolute(SAVE_DIR)


func test_only_changed_tiles_are_saved() -> void:
	var world := WorldState.new(4)
	var tile := Vector2i(100, 50)
	var before := world.map.get_terrain(tile)
	var changed := Terrain.WATER if before != Terrain.WATER else Terrain.GRASS
	world.map.set_terrain(tile, changed)
	var state := world.get_save_state()
	assert_eq((state["map"] as Dictionary).size(), 1, "one chunk with a change")
	var copy := _reload(world)
	assert_eq(copy.map.get_terrain(tile), changed)
	assert_eq(copy.map.get_terrain(tile + Vector2i(1, 0)), world.map.get_terrain(tile + Vector2i(1, 0)))
	assert_eq(copy.compute_hash(), world.compute_hash())


func test_state_holds_no_objects() -> void:
	# Objects can't be saved (they'd come back as nothing), so state is plain data with ids.
	var world := _village(1)
	world.run_ticks(SimClock.TICKS_PER_DAY)
	var found := PackedStringArray()
	_find_objects(world.get_save_state(), "world", found)
	assert_eq(found, PackedStringArray())


func _find_objects(value: Variant, path: String, found: PackedStringArray) -> void:
	if found.size() >= 5:
		return
	match typeof(value):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			found.append(path)
		TYPE_ARRAY:
			var i := 0
			for item in value:
				_find_objects(item, "%s[%d]" % [path, i], found)
				i += 1
		TYPE_DICTIONARY:
			var d: Dictionary = value
			for key in d:
				_find_objects(key, "%s{key}" % path, found)
				_find_objects(d[key], "%s.%s" % [path, str(key)], found)


func test_refuses_what_it_cant_read() -> void:
	assert_ne(SaveManager.from_bytes(var_to_bytes("not a save"))["error"], "")
	assert_ne(SaveManager.from_bytes(var_to_bytes([{"format": "something else"}, {}]))["error"], "")
	var newer := {"format": SaveManager.FORMAT, "version": SaveManager.VERSION + 1}
	var result := SaveManager.from_bytes(var_to_bytes([newer, {}]))
	assert_true(str(result["error"]).contains("newer"), str(result["error"]))
	assert_eq(result["world"], null)
	assert_ne(SaveManager.load_world(SAVE_DIR + "/nothing_here.save")["error"], "")


func test_different_content_loads_with_a_warning() -> void:
	var world := WorldState.new(6)
	var parts: Array = bytes_to_var(SaveManager.to_bytes(world))
	(parts[0] as Dictionary)["content"] = "made with other content"
	var result := SaveManager.from_bytes(var_to_bytes(parts))
	assert_eq(result["error"], "")
	assert_eq((result["warnings"] as PackedStringArray).size(), 1)
	assert_eq((result["world"] as WorldState).compute_hash(), world.compute_hash())
