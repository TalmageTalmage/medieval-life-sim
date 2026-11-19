class_name DevOverlays
extends Node2D
## Dev overlays drawn over the map. Step 1 has chunk borders (F2), the map's
## outline, and the tile under the mouse. Later steps add fertility, ownership,
## fire, light and pathfinding overlays here.

var show_chunk_borders := true
var hover_tile := Vector2i(-1, -1)
## What the inspector shows (an empty rect when it's shut).
var selected_area := Rect2i()

var _map: WorldMap
var _origin: FloatingOrigin
var _streamer: ChunkStreamer
var _camera: Camera2D


func setup(map: WorldMap, floating_origin: FloatingOrigin, streamer: ChunkStreamer, camera: Camera2D) -> void:
	_map = map
	_origin = floating_origin
	_streamer = streamer
	_camera = camera
	z_index = 100


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _map == null:
		return
	var width := 1.5 / _camera.zoom.x
	var s := float(WorldMap.CHUNK_SIZE)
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
