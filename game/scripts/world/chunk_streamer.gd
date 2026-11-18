class_name ChunkStreamer
extends Node2D
## Keeps one TileMapLayer per chunk near the camera. Chunks that still need
## generating are generated on worker threads; layers are built on the main
## thread a few per frame, nearest first. Chunks well outside the view are freed.
##
## Rendering only: the simulation never waits for streaming or depends on when
## a chunk finishes loading (in Phase 1 the whole map is simulated anyway).

const MAX_TASKS_IN_FLIGHT := 6
const MAX_BUILDS_PER_FRAME := 3

var world_map: WorldMap
var origin: FloatingOrigin
var tile_set: TileSet

var _layers: Dictionary = {}  # Vector2i -> TileMapLayer
var _tasks: Dictionary = {}  # Vector2i -> WorkerThreadPool task id
var _finished: Array = []  # Vector2i chunks whose generation finished (written by workers)
var _finished_mutex := Mutex.new()
var _load_rect := Rect2()  # render-space area whose chunks should be shown
var _keep_rect := Rect2()  # render-space area outside which chunks are freed
var _missing := 0
var _cell_offset := Vector2.ZERO  # map_to_local() of cell (0, 0) for this tile set


func setup(map: WorldMap, floating_origin: FloatingOrigin, tiles: TileSet) -> void:
	world_map = map
	origin = floating_origin
	tile_set = tiles
	var probe := TileMapLayer.new()
	probe.tile_set = tile_set
	_cell_offset = probe.map_to_local(Vector2i.ZERO)
	probe.free()
	origin.origin_changed.connect(_on_origin_changed)
	world_map.tile_changed.connect(_on_tile_changed)


## Both rects are in render space (what the camera sees, plus margins).
func set_view(load_rect: Rect2, keep_rect: Rect2) -> void:
	_load_rect = load_rect
	_keep_rect = keep_rect


func loaded_count() -> int:
	return _layers.size()


func pending_count() -> int:
	return _tasks.size() + _missing


func is_idle() -> bool:
	return _tasks.is_empty() and _missing == 0


func loaded_chunk_coords() -> Array:
	return _layers.keys()


## The screen-aligned box around a chunk's diamond, in render space.
func chunk_render_rect(c: Vector2i) -> Rect2:
	var s := float(WorldMap.CHUNK_SIZE)
	var x0 := c.x * s - 0.5
	var y0 := c.y * s - 0.5
	var top := origin.tile_to_render(Vector2(x0, y0))
	var right := origin.tile_to_render(Vector2(x0 + s, y0))
	var bottom := origin.tile_to_render(Vector2(x0 + s, y0 + s))
	var left := origin.tile_to_render(Vector2(x0, y0 + s))
	return Rect2(left.x, top.y, right.x - left.x, bottom.y - top.y)


func _process(_delta: float) -> void:
	if world_map == null:
		return
	_build_finished()
	_unload_far()
	_start_loads()


func _exit_tree() -> void:
	for id in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _wanted_chunks(rect: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return out
	# Bounding box, in tile space, of the render rect's four corners...
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in corners:
		var t := origin.render_to_tile(corner)
		lo = Vector2(minf(lo.x, t.x), minf(lo.y, t.y))
		hi = Vector2(maxf(hi.x, t.x), maxf(hi.y, t.y))
	var s := float(WorldMap.CHUNK_SIZE)
	var c0 := Vector2i(maxi(floori(lo.x / s), 0), maxi(floori(lo.y / s), 0))
	var c1 := Vector2i(mini(floori(hi.x / s), world_map.width_chunks - 1), mini(floori(hi.y / s), world_map.height_chunks - 1))
	# ...then only the chunks whose diamond actually reaches the rect.
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cy)
			if chunk_render_rect(c).intersects(rect):
				out.append(c)
	return out


func _start_loads() -> void:
	var center := origin.render_to_tile(_load_rect.get_center()) / float(WorldMap.CHUNK_SIZE)
	var missing := []
	for c in _wanted_chunks(_load_rect):
		if not _layers.has(c) and not _tasks.has(c):
			missing.append([Vector2(c).distance_squared_to(center), c])
	_missing = missing.size()
	if missing.is_empty():
		return
	missing.sort_custom(func(a, b): return a[0] < b[0])
	for item in missing:
		if _tasks.size() >= MAX_TASKS_IN_FLIGHT:
			break
		var c: Vector2i = item[1]
		_tasks[c] = WorkerThreadPool.add_task(_generate_on_worker.bind(c), false, "Generate chunk")
		_missing -= 1


## Worker thread: make sure the chunk exists. Building the layer happens on the main thread.
func _generate_on_worker(c: Vector2i) -> void:
	world_map.get_chunk(c)
	_finished_mutex.lock()
	_finished.append(c)
	_finished_mutex.unlock()


func _build_finished() -> void:
	_finished_mutex.lock()
	var batch := _finished.slice(0, MAX_BUILDS_PER_FRAME)
	_finished = _finished.slice(MAX_BUILDS_PER_FRAME)
	_finished_mutex.unlock()
	for c in batch:
		WorkerThreadPool.wait_for_task_completion(_tasks[c])
		_tasks.erase(c)
		if _layers.has(c) or not chunk_render_rect(c).intersects(_keep_rect):
			continue
		_build_layer(c)


func _build_layer(c: Vector2i) -> void:
	# Copied on the main thread, so any tile change made before this point is included
	# and any change after it arrives through tile_changed.
	var data := world_map.copy_chunk_terrain(c)
	var layer := TileMapLayer.new()
	layer.name = "Chunk_%d_%d" % [c.x, c.y]
	layer.tile_set = tile_set
	var s := WorldMap.CHUNK_SIZE
	var bx := c.x * s
	var by := c.y * s
	for ly in s:
		for lx in s:
			var terrain := data[ly * s + lx]
			layer.set_cell(Vector2i(lx, ly), PlaceholderTiles.SOURCE_ID, PlaceholderTiles.atlas_coords(terrain, bx + lx, by + ly))
	layer.position = _layer_position(c)
	add_child(layer)
	_layers[c] = layer


func _layer_position(c: Vector2i) -> Vector2:
	return origin.tile_to_render(Vector2(c * WorldMap.CHUNK_SIZE)) - _cell_offset


func _unload_far() -> void:
	for c in _layers.keys():
		if not chunk_render_rect(c).intersects(_keep_rect):
			var layer: TileMapLayer = _layers[c]
			layer.queue_free()
			_layers.erase(c)


func _on_origin_changed(_old_origin: Vector2i, _new_origin: Vector2i) -> void:
	for c in _layers:
		var layer: TileMapLayer = _layers[c]
		layer.position = _layer_position(c)


func _on_tile_changed(tile: Vector2i, terrain: int) -> void:
	var c := WorldMap.tile_to_chunk(tile)
	var layer: TileMapLayer = _layers.get(c)
	if layer == null:
		return
	layer.set_cell(tile - c * WorldMap.CHUNK_SIZE, PlaceholderTiles.SOURCE_ID, PlaceholderTiles.atlas_coords(terrain, tile.x, tile.y))
