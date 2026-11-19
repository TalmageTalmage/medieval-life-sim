class_name DevOverlays
extends Node2D
## Dev overlays drawn over the map: chunk borders (F2), the map's outline, the tile under the
## mouse, what the inspector shows, and the map overlays (F4 or the console's `overlay`;
## MapOverlay says what each shows). A map overlay paints each chunk on view into a 32x32
## image, one pixel a tile, and draws it skewed onto the diamond grid. The chunks on view are
## repainted in turn, a few each frame within PAINT_BUDGET_MS, starting again every
## REPAINT_SECONDS, so the game doesn't stutter. Routes (paths) and reputation markers are
## drawn as lines and diamonds over the top. main.gd puts this node on its own canvas layer
## above the night's tint, so the colours read the same by day and night.

const REPAINT_SECONDS := 0.5
const PAINT_BUDGET_MS := 8.0

var show_chunk_borders := true
var hover_tile := Vector2i(-1, -1)
## What the inspector shows (an empty rect when it's shut).
var selected_area := Rect2i()
## The map overlay (one of MapOverlay.MODES).
var mode := "off"
## The owners on view in the ownership overlay, for its legend.
var owners_on_view := PackedStringArray()

var _world: WorldState
var _map: WorldMap
var _origin: FloatingOrigin
var _streamer: ChunkStreamer
var _camera: FreeCamera
var _textures: Dictionary = {}  # chunk -> ImageTexture
var _painted_mode := ""
var _since_paint := 0.0
var _to_paint: Array[Vector2i] = []
var _owners: Dictionary = {}
var _round_open := false


func setup(world: WorldState, floating_origin: FloatingOrigin, streamer: ChunkStreamer, camera: FreeCamera) -> void:
	_world = world
	_map = world.map
	_origin = floating_origin
	_streamer = streamer
	_camera = camera
	z_index = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_mode(new_mode: String) -> void:
	mode = new_mode if MapOverlay.MODES.has(new_mode) else "off"


func _process(delta: float) -> void:
	_since_paint += delta
	if _uses_tiles():
		if mode != _painted_mode:
			_textures.clear()
			_to_paint.clear()
			_painted_mode = mode
		if _to_paint.is_empty() and (_textures.is_empty() or _since_paint >= REPAINT_SECONDS):
			_start_round()
		_paint_some()
	queue_redraw()


func _uses_tiles() -> bool:
	return mode != "off" and mode != "reputation"


## The chunks on view (and loaded), by the camera's corners.
func _chunks_on_view() -> Array[Vector2i]:
	var r := _camera.view_rect()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var t := _origin.render_to_tile(corner)
		lo = lo.min(t)
		hi = hi.max(t)
	var c0 := WorldMap.tile_to_chunk(Vector2i(floori(lo.x), floori(lo.y)))
	var c1 := WorldMap.tile_to_chunk(Vector2i(ceili(hi.x), ceili(hi.y)))
	var out: Array[Vector2i] = []
	for c in _streamer.loaded_chunk_coords():
		if c.x >= c0.x and c.x <= c1.x and c.y >= c0.y and c.y <= c1.y:
			out.append(c)
	return out


## A new round: every chunk on view, to be painted over the next frames.
func _start_round() -> void:
	_since_paint = 0.0
	_to_paint = _chunks_on_view()
	for c in _textures.keys():
		if not _to_paint.has(c):
			_textures.erase(c)
	_owners.clear()
	_round_open = true


## Paints chunks from this round until the frame's budget is spent.
func _paint_some() -> void:
	var started := Time.get_ticks_usec()
	var size := WorldMap.CHUNK_SIZE
	var tick := _world.clock.tick
	while not _to_paint.is_empty() and (Time.get_ticks_usec() - started) / 1000.0 < PAINT_BUDGET_MS:
		var c: Vector2i = _to_paint.pop_back()
		var area := Rect2i(c * size, Vector2i(size, size))
		var colors := MapOverlay.colors(_world, mode, area, tick)
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		for tile: Vector2i in colors:
			image.set_pixel(tile.x - area.position.x, tile.y - area.position.y, colors[tile])
			if mode == "ownership":
				_owners[MapOverlay.owner_at(_world, tile)] = true
		var texture: ImageTexture = _textures.get(c)
		if texture == null:
			_textures[c] = ImageTexture.create_from_image(image)
		else:
			texture.update(image)
	if _round_open and _to_paint.is_empty():
		# The round is done: the owners it found make the ownership legend.
		_round_open = false
		var keys := PackedStringArray(_owners.keys())
		keys.sort()
		owners_on_view = keys


func _draw() -> void:
	if _map == null:
		return
	var width := 1.5 / _camera.zoom.x
	var s := float(WorldMap.CHUNK_SIZE)
	if _uses_tiles():
		for c: Vector2i in _textures:
			# A texel (i, j) is tile c * 32 + (i, j); tile space maps linearly onto the screen.
			var corner := _origin.tile_to_render(Vector2(c) * s - Vector2(0.5, 0.5))
			draw_set_transform_matrix(Transform2D(Vector2(FloatingOrigin.HALF_TILE_W, FloatingOrigin.HALF_TILE_H),
				Vector2(-FloatingOrigin.HALF_TILE_W, FloatingOrigin.HALF_TILE_H), corner))
			draw_texture(_textures[c], Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if mode == "paths":
		_draw_routes(width)
	elif mode == "reputation":
		_draw_reputation()
	if show_chunk_borders:
		for c in _streamer.loaded_chunk_coords():
			_draw_tile_rect(Rect2(Vector2(c) * s - Vector2(0.5, 0.5), Vector2(s, s)), Color(1, 1, 1, 0.22), width)
		var map_rect := Rect2(Vector2(-0.5, -0.5), Vector2(_map.width_tiles(), _map.height_tiles()))
		_draw_tile_rect(map_rect, Color(1.0, 0.8, 0.25, 0.7), width * 2.0)
	if selected_area.has_area():
		_draw_tile_rect(Rect2(Vector2(selected_area.position) - Vector2(0.5, 0.5), Vector2(selected_area.size)),
			Color(1.0, 0.85, 0.2, 0.95), width * 2.5)
	if _map.tile_in_bounds(hover_tile):
		_draw_tile_rect(Rect2(Vector2(hover_tile) - Vector2(0.5, 0.5), Vector2.ONE), Color(1, 1, 1, 0.9), width * 1.5)


## Everyone's route: the rest of the walk they're on, and where it ends; the cart's too.
func _draw_routes(width: float) -> void:
	for pawn_id in _world.people_ids():
		var p: Pawn = _world.people[pawn_id]
		if not p.alive or p.actions.is_empty():
			continue
		var a: Dictionary = p.actions[0]
		if a["type"] != "move" or not a.has("path"):
			continue
		var path: Array = a["path"]
		var points := PackedVector2Array([_origin.tile_to_render(_position_of(p))])
		for i in range(int(a.get("i", 0)), path.size()):
			points.append(_origin.tile_to_render(Vector2(path[i] as Vector2i)))
		if points.size() >= 2:
			var color := MapOverlay.person_color(p.id)
			draw_polyline(points, color, width * 2.0)
			draw_circle(points[points.size() - 1], 6.0 / _camera.zoom.x, color)
	for cart_id in _world.carts:
		var cart: Cart = _world.carts[cart_id]
		if cart.path.is_empty() or cart.path_index >= cart.path.size():
			continue
		var points := PackedVector2Array([_origin.tile_to_render(Vector2(cart.tile))])
		for i in range(cart.path_index, cart.path.size()):
			points.append(_origin.tile_to_render(Vector2(cart.path[i])))
		draw_polyline(points, Color(1, 1, 1, 0.9), width * 3.0)


## A diamond over each living person, coloured by their reputation with their own faction.
func _draw_reputation() -> void:
	var r := 0.35
	for pawn_id in _world.people_ids():
		var p: Pawn = _world.people[pawn_id]
		if not p.alive:
			continue
		var at := _position_of(p)
		var color := MapOverlay.reputation_color(int(p.faction_rep.get(p.faction_id, 0)))
		draw_colored_polygon(PackedVector2Array([_origin.tile_to_render(at + Vector2(-r, -r)), _origin.tile_to_render(at + Vector2(r, -r)),
			_origin.tile_to_render(at + Vector2(r, r)), _origin.tile_to_render(at + Vector2(-r, r))]), Color(color, 0.85))


func _position_of(p: Pawn) -> Vector2:
	var at := Vector2(p.tile)
	if p.move_progress > 0.0:
		at = at.lerp(Vector2(p.move_next), p.move_progress)
	return at


## Outlines a tile-space rectangle (which is a diamond on screen).
func _draw_tile_rect(r: Rect2, color: Color, width: float) -> void:
	var points := PackedVector2Array([
		_origin.tile_to_render(r.position),
		_origin.tile_to_render(Vector2(r.end.x, r.position.y)),
		_origin.tile_to_render(r.end),
		_origin.tile_to_render(Vector2(r.position.x, r.end.y)),
		_origin.tile_to_render(r.position),
	])
	draw_polyline(points, color, width)
