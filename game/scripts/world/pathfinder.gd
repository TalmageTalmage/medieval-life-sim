class_name Pathfinder
extends RefCounted
## Outdoor paths over the tile map (AStarGrid2D), with the ground's walking cost:
## roads are quick, forest and ploughed fields slow, water impassable. Building
## footprints are blocked here; WorldState.find_path joins outdoor paths to the
## walks inside buildings through their doors. Kept up to date when tiles change.
## Phase 4 adds a coarse graph of chunks and roads for long routes.

var grid := AStarGrid2D.new()
var map: WorldMap
## Tiles blocked whatever the ground (building footprints).
var _blocked: Dictionary = {}


func _init(world_map: WorldMap) -> void:
	map = world_map
	grid.region = Rect2i(0, 0, map.width_tiles(), map.height_tiles())
	grid.cell_size = Vector2(1, 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in map.height_tiles():
		for x in map.width_tiles():
			_apply(Vector2i(x, y), map.get_terrain(Vector2i(x, y)))
	map.tile_changed.connect(_apply)


func _apply(tile: Vector2i, terrain: int) -> void:
	var walkable := Terrain.is_walkable(terrain)
	grid.set_point_solid(tile, not walkable or _blocked.has(tile))
	if walkable:
		grid.set_point_weight_scale(tile, Terrain.MOVE_COST[terrain])


func set_blocked(tile: Vector2i, blocked: bool) -> void:
	if not grid.is_in_boundsv(tile):
		return
	if blocked:
		_blocked[tile] = true
	else:
		_blocked.erase(tile)
	_apply(tile, map.get_terrain(tile))


func is_walkable(tile: Vector2i) -> bool:
	return grid.is_in_boundsv(tile) and not grid.is_point_solid(tile)


## Outdoor tiles from `from` to `to`, both included; empty if there is no way.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not is_walkable(from) or not is_walkable(to):
		return []
	return grid.get_id_path(from, to)


## The cost of stepping onto a tile (1 for grass).
func cost_at(tile: Vector2i) -> float:
	return grid.get_point_weight_scale(tile)
