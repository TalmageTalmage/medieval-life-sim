extends TestCase


func test_iso_axes() -> void:
	assert_eq(FloatingOrigin.iso(Vector2(1, 0)), Vector2(64, 32))
	assert_eq(FloatingOrigin.iso(Vector2(0, 1)), Vector2(-64, 32))


func test_iso_round_trip() -> void:
	for t in [Vector2(0, 0), Vector2(3.25, -7.5), Vector2(575, 191), Vector2(-40, 12)]:
		assert_vec_near(FloatingOrigin.iso_inverse(FloatingOrigin.iso(t)), t, 0.0001)


func test_matches_godot_tilemap_layout() -> void:
	var tiles := TileSet.new()
	PlaceholderTiles.configure_shape(tiles)
	var layer := TileMapLayer.new()
	layer.tile_set = tiles
	var cell0 := layer.map_to_local(Vector2i.ZERO)
	for cell in [Vector2i(3, 5), Vector2i(-2, 7), Vector2i(31, 31), Vector2i(31, 0)]:
		assert_vec_near(layer.map_to_local(cell) - cell0, FloatingOrigin.iso(Vector2(cell)), 0.001, "cell %s" % cell)
	layer.free()


func test_rebase_keeps_world_positions() -> void:
	var origin := FloatingOrigin.new()
	var changes := []
	origin.origin_changed.connect(func(old_origin, new_origin): changes.append([old_origin, new_origin]))
	var tile := Vector2(100.5, 40.25)
	origin.rebase(Vector2i(90, 30))
	assert_eq(changes.size(), 1)
	assert_vec_near(origin.tile_to_render(tile), FloatingOrigin.iso(Vector2(10.5, 10.25)), 0.001)
	assert_vec_near(origin.render_to_tile(origin.tile_to_render(tile)), tile, 0.001)


func test_maybe_rebase_only_when_far() -> void:
	var origin := FloatingOrigin.new()
	assert_false(origin.maybe_rebase(Vector2(60, -60), 64.0))
	assert_true(origin.maybe_rebase(Vector2(70.4, 3), 64.0))
	assert_eq(origin.origin_tile, Vector2i(70, 3))


func test_far_corner_of_full_world_stays_precise() -> void:
	# The full world is 16,384 tiles across (Phase 4). Near the far corner, with the
	# origin rebased nearby, render positions must stay small and exact.
	var origin := FloatingOrigin.new()
	var tile := Vector2(16380.25, 16379.75)
	origin.maybe_rebase(tile, 64.0)
	var render := origin.tile_to_render(tile)
	assert_true(render.length() < 200.0, "render position stays small: %s" % render)
	assert_vec_near(origin.render_to_tile(render), tile, 0.01)
