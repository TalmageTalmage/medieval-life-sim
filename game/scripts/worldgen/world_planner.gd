class_name WorldPlan
extends RefCounted
## The coarse plan of the Phase 1 map (GDD §22): where the stream, the road,
## the lord's forest, the two settlements and their fields lie. Chunks are
## generated from this plan, so any chunk can be generated alone, in any order,
## on any thread, and still fit its neighbors.
##
## Coordinates are tiles: x runs west to east (0-575), y north to south (0-191).
## On screen, north is up-right. The plan is read-only once built, which is
## what makes it safe for worker threads.

const STREAM_WIDTH := 3
const ROAD_SEGMENTS := 10

var width: int
var height: int
var noise_seed: int

## Stream: west bank x for each row y.
var stream_x := PackedInt32Array()
## Lord's forest: covers every tile with y < forest_edge_y[x].
var forest_edge_y := PackedInt32Array()
var road_points := PackedVector2Array()
## Road and track tiles (Vector2i -> true).
var road_tiles: Dictionary = {}

var hamlet_center := Vector2i(44, 118)
var hamlet_yard := Rect2i(26, 104, 36, 28)
var hamlet_field := Rect2i(30, 140, 25, 12)  # 300 tiles of wheat strips (GDD §22)
var hamlet_pasture := Rect2i(58, 136, 22, 18)
var woodward_yard := Rect2i()  # placed against the forest edge
var hunter_site := Rect2i()  # at the forest's edge, north of the road
var town_yard := Rect2i(472, 92, 56, 44)
var town_square := Rect2i(492, 104, 16, 16)
var town_field := Rect2i(520, 142, 40, 15)  # 600 tiles of wheat (GDD §22)
var town_pasture := Rect2i(470, 142, 40, 22)
## Each farm's flax plot beside its cottage (D38), 25 tiles: the hamlet farm's, then the
## town farms' (Akerman, Bond, Wheeler).
var flax_plots: Array[Rect2i] = [Rect2i(21, 120, 5, 5), Rect2i(467, 118, 5, 5), Rect2i(467, 123, 5, 5),
	Rect2i(467, 128, 5, 5)]

var _yards: Array[Rect2i] = []


func _init(world_seed: int, width_tiles: int, height_tiles: int) -> void:
	width = width_tiles
	height = height_tiles
	var rng := RandomNumberGenerator.new()
	rng.seed = RngStreams.derive_seed(world_seed, "world_plan")
	noise_seed = rng.randi() & 0x7FFFFFFF
	_plan_stream(rng)
	_plan_forest(rng)
	woodward_yard = Rect2i(34, forest_edge_y[40] + 3, 12, 10)
	hunter_site = Rect2i(244, forest_edge_y[249] + 1, 10, 8)
	_yards = [hamlet_yard, town_yard, woodward_yard, hunter_site]
	_plan_road(rng)


## West of the stream or in it: cut off from the settlements, since Phase 1 has no ford or bridge.
func beyond_stream(tile: Vector2i) -> bool:
	if tile.y < 0 or tile.y >= height:
		return true
	return tile.x < stream_x[tile.y] + STREAM_WIDTH


## The road's y at a given x (between the hamlet and the town).
func road_y_at(x: float) -> float:
	for i in road_points.size() - 1:
		var a := road_points[i]
		var b := road_points[i + 1]
		if x >= a.x and x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 0.001))
	if x < road_points[0].x:
		return road_points[0].y
	return road_points[road_points.size() - 1].y


## The generated ground type at a tile. Pure: same plan and noise -> same answer.
func terrain_at(x: int, y: int, noise: FastNoiseLite) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return Terrain.GRASS
	var sx := stream_x[y]
	if x >= sx and x < sx + STREAM_WIDTH:
		return Terrain.WATER
	var p := Vector2i(x, y)
	if road_tiles.has(p):
		return Terrain.ROAD
	if town_square.has_point(p):
		return Terrain.SQUARE
	if hamlet_field.has_point(p) or town_field.has_point(p):
		return Terrain.FIELD
	for plot in flax_plots:
		if plot.has_point(p):
			return Terrain.FIELD
	for yard in _yards:
		if yard.has_point(p):
			return Terrain.YARD
	if hamlet_pasture.has_point(p) or town_pasture.has_point(p):
		return Terrain.PASTURE
	# A grassy bank on each side of the stream; forest everywhere else north of the edge.
	if y < forest_edge_y[x] and absi(x - (sx + 1)) > 3:
		return Terrain.FOREST
	if noise.get_noise_2d(x, y) > 0.3:
		return Terrain.MEADOW
	return Terrain.GRASS


func _plan_stream(rng: RandomNumberGenerator) -> void:
	var phase_a := rng.randf() * TAU
	var phase_b := rng.randf() * TAU
	stream_x.resize(height)
	for y in height:
		stream_x[y] = 9 + roundi(3.0 * sin(y * 0.045 + phase_a) + 1.5 * sin(y * 0.13 + phase_b))


func _plan_forest(rng: RandomNumberGenerator) -> void:
	var phase_a := rng.randf() * TAU
	var phase_b := rng.randf() * TAU
	forest_edge_y.resize(width)
	for x in width:
		forest_edge_y[x] = 56 + roundi(6.0 * sin(x * 0.029 + phase_a) + 3.0 * sin(x * 0.11 + phase_b))


func _plan_road(rng: RandomNumberGenerator) -> void:
	# From the hamlet's cross, east about 400 tiles, to the middle of Hale Market's square.
	var start := Vector2(hamlet_center)
	var end := Vector2(town_square.get_center())
	road_points.append(start)
	for i in range(1, ROAD_SEGMENTS):
		var p := start.lerp(end, float(i) / ROAD_SEGMENTS)
		p.y += rng.randf_range(-6.0, 6.0)
		road_points.append(p)
	road_points.append(end)
	for x in range(roundi(start.x), roundi(end.x) + 1):
		var y := roundi(road_y_at(x))
		road_tiles[Vector2i(x, y)] = true
		road_tiles[Vector2i(x, y + 1)] = true
	# Tracks: the woodward's yard down to the hamlet, the hunter's cottage down to the road.
	var wx := woodward_yard.get_center().x
	_add_track(wx, woodward_yard.end.y, hamlet_yard.position.y)
	var hx := hunter_site.get_center().x
	_add_track(hx, hunter_site.end.y, roundi(road_y_at(hx)))


func _add_track(x: int, y_from: int, y_to: int) -> void:
	for y in range(mini(y_from, y_to), maxi(y_from, y_to) + 1):
		road_tiles[Vector2i(x, y)] = true
