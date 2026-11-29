extends TestCase


func _map(seed_value: int) -> WorldMap:
	return WorldState.new(seed_value).map


func _count_terrain(map: WorldMap) -> Dictionary:
	var counts := {}
	for y in map.height_tiles():
		for x in map.width_tiles():
			var t := map.get_terrain(Vector2i(x, y))
			counts[t] = int(counts.get(t, 0)) + 1
	return counts


func test_generation_is_deterministic() -> void:
	var a := _map(5)
	var b := _map(5)
	for c in [Vector2i(0, 0), Vector2i(1, 3), Vector2i(15, 3), Vector2i(17, 5)]:
		assert_eq(a.copy_chunk_terrain(c), b.copy_chunk_terrain(c), "chunk %s" % c)


func test_different_seeds_give_different_ground() -> void:
	var a := _map(5)
	var b := _map(6)
	var differs := false
	for cx in 18:
		if a.copy_chunk_terrain(Vector2i(cx, 2)) != b.copy_chunk_terrain(Vector2i(cx, 2)):
			differs = true
	assert_true(differs)


func test_generation_order_and_thread_do_not_matter() -> void:
	var on_worker := _map(11)
	var result := []
	var task := WorkerThreadPool.add_task(func(): result.append(on_worker.copy_chunk_terrain(Vector2i(8, 3))))
	WorkerThreadPool.wait_for_task_completion(task)
	var on_main := _map(11)
	# Generate other chunks first on the main-thread map, to vary the order.
	on_main.get_chunk(Vector2i(9, 3))
	on_main.get_chunk(Vector2i(7, 3))
	assert_eq(result.size(), 1)
	assert_eq(result[0], on_main.copy_chunk_terrain(Vector2i(8, 3)))


func test_only_changed_tiles_are_recorded() -> void:
	var map := _map(3)
	var tile := Vector2i(100, 150)
	var original := map.get_terrain(tile)
	var other := (original + 1) % Terrain.COUNT
	map.set_terrain(tile, other)
	assert_eq(map.modified_tile_count(), 1)
	assert_eq(map.get_terrain(tile), other)
	map.set_terrain(tile, original)
	assert_eq(map.modified_tile_count(), 0, "setting a tile back to its generated value clears the change")
	assert_eq(map.get_modified_state().size(), 0)


func test_tile_changed_signal() -> void:
	var map := _map(3)
	var seen := []
	map.tile_changed.connect(func(tile, terrain): seen.append([tile, terrain]))
	map.set_terrain(Vector2i(10, 10), Terrain.ROAD)
	map.set_terrain(Vector2i(10, 10), Terrain.ROAD)  # no change, no signal
	assert_eq(seen.size(), 1)


func test_chunk_coordinates_floor_negative_tiles() -> void:
	assert_eq(WorldMap.tile_to_chunk(Vector2i(-1, 33)), Vector2i(-1, 1))
	assert_eq(WorldMap.tile_to_chunk(Vector2i(31, 32)), Vector2i(0, 1))
	assert_eq(WorldMap.local_index(Vector2i(33, 2)), 2 * 32 + 1)
	assert_eq(_map(1).get_terrain(Vector2i(-1, 0)), -1)


func test_phase1_map_matches_the_design() -> void:
	var map := _map(1)
	var plan := map.plan
	assert_eq(map.width_tiles(), 576)
	assert_eq(map.height_tiles(), 192)
	var counts := _count_terrain(map)
	# GDD §22: hamlet field 300 tiles, town field 600 tiles, and the four farms' flax plots of 25 (D38).
	assert_eq(int(counts.get(Terrain.FIELD, 0)), 900 + 4 * 25)
	assert_eq(plan.hamlet_field.get_area(), 300)
	assert_eq(plan.town_field.get_area(), 600)
	# The stream runs the full height along the west edge, and the hamlet sits just east of it.
	var widest := 0
	for y in map.height_tiles():
		var row_has_water := false
		for x in 20:
			if map.get_terrain(Vector2i(x, y)) == Terrain.WATER:
				row_has_water = true
				widest = maxi(widest, x)
		check(row_has_water, "row %d has no stream" % y)
	assert_true(plan.hamlet_yard.position.x > widest, "hamlet is east of the stream")
	assert_true(plan.hamlet_yard.position.x - widest < 15, "hamlet is close to the stream")
	# About 400 tiles of road between the two settlements.
	var gap := plan.town_yard.position.x - plan.hamlet_yard.end.x
	assert_true(gap >= 380 and gap <= 420, "road between settlements is %d tiles" % gap)
	# The forest lies along the north side.
	assert_true(int(counts.get(Terrain.FOREST, 0)) > 20000)
	assert_eq(map.get_terrain(Vector2i(300, 5)), Terrain.FOREST)


func test_road_connects_hamlet_and_town() -> void:
	var map := _map(1)
	var plan := map.plan
	var start := plan.hamlet_center
	var goal := plan.town_square.get_center()
	var walkable := func(t: Vector2i) -> bool:
		var terrain := map.get_terrain(t)
		return terrain == Terrain.ROAD or terrain == Terrain.SQUARE
	assert_true(walkable.call(start), "road starts at the hamlet center")
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	var reached := false
	while not frontier.is_empty():
		var t: Vector2i = frontier.pop_back()
		if t == goal:
			reached = true
			break
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = t + d
			if not seen.has(n) and walkable.call(n):
				seen[n] = true
				frontier.append(n)
	assert_true(reached, "a continuous road runs from the hamlet to the town square")
	# Tracks reach the woodward's yard and the hunter's cottage.
	assert_true(seen.has(Vector2i(plan.hunter_site.get_center().x, plan.hunter_site.end.y)), "hunter's track joins the road")
