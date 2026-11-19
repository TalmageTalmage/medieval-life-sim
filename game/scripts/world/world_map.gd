class_name WorldMap
extends RefCounted
## All terrain tile data. A chunk is generated from the world plan the first
## time anything asks for it, from any thread; generation is a pure function of
## the seed and the chunk's coordinates, so the order never matters.
##
## Threading: get_chunk() and copy_chunk_terrain() are safe from any thread.
## get_terrain() and set_terrain() belong to the simulation (main) thread.

signal tile_changed(tile: Vector2i, terrain: int)

const CHUNK_SIZE := 32
const CHUNK_SHIFT := 5
const CHUNK_MASK := CHUNK_SIZE - 1

var plan: WorldPlan
var width_chunks: int
var height_chunks: int

var _chunks: Dictionary = {}  # Vector2i -> Chunk
var _mutex := Mutex.new()


func _init(world_plan: WorldPlan, chunks_wide: int, chunks_high: int) -> void:
	plan = world_plan
	width_chunks = chunks_wide
	height_chunks = chunks_high


func width_tiles() -> int:
	return width_chunks * CHUNK_SIZE


func height_tiles() -> int:
	return height_chunks * CHUNK_SIZE


func chunk_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width_chunks and c.y < height_chunks


func tile_in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width_tiles() and t.y < height_tiles()


## Floor division, so negative tiles land in negative chunks.
static func tile_to_chunk(t: Vector2i) -> Vector2i:
	return Vector2i(t.x >> CHUNK_SHIFT, t.y >> CHUNK_SHIFT)


static func local_index(t: Vector2i) -> int:
	return (t.y & CHUNK_MASK) * CHUNK_SIZE + (t.x & CHUNK_MASK)


func get_chunk(c: Vector2i) -> Chunk:
	_mutex.lock()
	var existing: Chunk = _chunks.get(c)
	_mutex.unlock()
	if existing != null:
		return existing
	# Generate outside the lock so worker threads can generate in parallel.
	# If two threads race on the same chunk, both results are identical and the first one wins.
	var generated := Chunk.new(c, ChunkGenerator.generate(plan, c))
	_mutex.lock()
	if _chunks.has(c):
		existing = _chunks[c]
	else:
		_chunks[c] = generated
		existing = generated
	_mutex.unlock()
	return existing


func is_generated(c: Vector2i) -> bool:
	_mutex.lock()
	var result := _chunks.has(c)
	_mutex.unlock()
	return result


func generated_count() -> int:
	_mutex.lock()
	var result := _chunks.size()
	_mutex.unlock()
	return result


## A snapshot of a chunk's current terrain (any thread).
func copy_chunk_terrain(c: Vector2i) -> PackedByteArray:
	var chunk := get_chunk(c)
	_mutex.lock()
	var copy := chunk.terrain.duplicate()
	_mutex.unlock()
	return copy


## Terrain id at a tile, or -1 outside the map.
func get_terrain(t: Vector2i) -> int:
	if not tile_in_bounds(t):
		return -1
	return get_chunk(tile_to_chunk(t)).terrain[local_index(t)]


func set_terrain(t: Vector2i, value: int) -> void:
	if not tile_in_bounds(t):
		return
	var chunk := get_chunk(tile_to_chunk(t))
	var index := local_index(t)
	if chunk.terrain[index] == value:
		return
	_mutex.lock()
	chunk.set_local(index, value)
	_mutex.unlock()
	tile_changed.emit(t, value)


## Chunk coords -> {local index: terrain id}, only for chunks with changes.
func get_modified_state() -> Dictionary:
	var out := {}
	_mutex.lock()
	for c in _chunks:
		var chunk: Chunk = _chunks[c]
		if not chunk.overrides.is_empty():
			out[c] = chunk.overrides.duplicate()
	_mutex.unlock()
	return out


## Puts back the changes get_modified_state() gave, over freshly generated chunks (loading a save).
func set_modified_state(state: Dictionary) -> void:
	for c in state:
		var chunk := get_chunk(c)
		var changes: Dictionary = state[c]
		_mutex.lock()
		for index in changes:
			chunk.set_local(int(index), int(changes[index]))
		_mutex.unlock()


func modified_tile_count() -> int:
	var count := 0
	_mutex.lock()
	for c in _chunks:
		var chunk: Chunk = _chunks[c]
		count += chunk.overrides.size()
	_mutex.unlock()
	return count
