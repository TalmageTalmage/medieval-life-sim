extends TestCase


func test_tileset_has_every_terrain_and_variant() -> void:
	var tiles := PlaceholderTiles.build()
	assert_eq(tiles.tile_shape, TileSet.TILE_SHAPE_ISOMETRIC)
	assert_eq(tiles.tile_size, Vector2i(128, 64))
	var source := tiles.get_source(PlaceholderTiles.SOURCE_ID) as TileSetAtlasSource
	assert_true(source != null)
	assert_eq(source.get_tiles_count(), Terrain.COUNT * PlaceholderTiles.VARIANTS)


func test_variant_is_fixed_per_tile() -> void:
	var seen := {}
	for x in 50:
		var a := PlaceholderTiles.atlas_coords(Terrain.GRASS, x, 7)
		assert_eq(a, PlaceholderTiles.atlas_coords(Terrain.GRASS, x, 7))
		check(a.y >= 0 and a.y < PlaceholderTiles.VARIANTS, "variant in range")
		seen[a.y] = true
	assert_eq(seen.size(), PlaceholderTiles.VARIANTS, "all variants get used")
