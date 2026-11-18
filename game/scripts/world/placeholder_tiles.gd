class_name PlaceholderTiles
extends RefCounted
## Builds the placeholder isometric TileSet at startup from flat colors, so the
## project needs no art files yet. Atlas layout: column = terrain id, row = variant.
## Each terrain gets a little speckle and, for fields, water and the square, a
## simple pattern so they read at a glance.

const TILE_W := 128
const TILE_H := 64
const VARIANTS := 3
const SOURCE_ID := 0

## How strongly each terrain's pixels vary (indexed by terrain id).
const SPECKLE := [0.10, 0.12, 0.24, 0.05, 0.16, 0.10, 0.12, 0.10, 0.12]


static func build() -> TileSet:
	var img := Image.create(TILE_W * Terrain.COUNT, TILE_H * VARIANTS, false, Image.FORMAT_RGBA8)
	for terrain in Terrain.COUNT:
		for variant in VARIANTS:
			_paint(img, terrain, variant)
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(img)
	source.texture_region_size = Vector2i(TILE_W, TILE_H)
	for terrain in Terrain.COUNT:
		for variant in VARIANTS:
			source.create_tile(Vector2i(terrain, variant))
	var tiles := TileSet.new()
	configure_shape(tiles)
	tiles.add_source(source, SOURCE_ID)
	return tiles


static func configure_shape(tiles: TileSet) -> void:
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = Vector2i(TILE_W, TILE_H)


## Atlas cell for a terrain at a world tile; the variant is fixed per tile.
static func atlas_coords(terrain: int, x: int, y: int) -> Vector2i:
	return Vector2i(terrain, DetHash.hash3(x, y, 0x5eed) % VARIANTS)


static func _paint(img: Image, terrain: int, variant: int) -> void:
	var base: Color = Terrain.COLORS[terrain]
	var shade := 0.95 + 0.05 * variant
	var amount: float = SPECKLE[terrain]
	var ox := terrain * TILE_W
	var oy := variant * TILE_H
	var half_w := TILE_W * 0.5
	var half_h := TILE_H * 0.5
	for py in TILE_H:
		for px in TILE_W:
			var dx := (px + 0.5 - half_w) / half_w
			var dy := (py + 0.5 - half_h) / half_h
			var d := absf(dx) + absf(dy)
			# A hair over 1 so neighboring diamonds overlap by a pixel and leave no seams.
			if d > 1.0 + 1.0 / 64.0:
				continue
			var tx := (dx + dy) * 0.5  # position along the map's x axis, -0.5..0.5
			var ty := (dy - dx) * 0.5  # position along the map's y axis
			var noise := float(_speckle(px, py, terrain * 7 + variant)) / 255.0 - 0.5
			var k := shade * (1.0 + noise * amount) * _pattern(terrain, tx, ty)
			if d > 0.94:
				k *= 0.95
			img.set_pixel(ox + px, oy + py, Color(base.r * k, base.g * k, base.b * k, 1.0))


static func _pattern(terrain: int, tx: float, ty: float) -> float:
	if terrain == Terrain.FIELD:
		# Furrows running along the map's x axis.
		return 0.8 if posmod(floori((ty + 0.5) * 6.0), 2) == 0 else 1.0
	if terrain == Terrain.WATER:
		return 1.12 if sin((tx * 2.0 + ty) * TAU * 1.5) > 0.85 else 1.0
	if terrain == Terrain.SQUARE:
		var gx := fposmod((tx + 0.5) * 4.0, 1.0)
		var gy := fposmod((ty + 0.5) * 4.0, 1.0)
		return 0.84 if gx < 0.08 or gy < 0.08 else 1.0
	return 1.0


static func _speckle(px: int, py: int, salt: int) -> int:
	var h := (px * 374761393 + py * 668265263 + salt * 2246822519) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return (h >> 24) & 0xFF
