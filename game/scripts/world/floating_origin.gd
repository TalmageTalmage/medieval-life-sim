class_name FloatingOrigin
extends RefCounted
## Rendering-only floating origin. The simulation uses integer tile coordinates
## that can grow large (16,384 tiles in the full world); everything drawn is
## placed relative to origin_tile so render positions stay small and precise.
## When the camera wanders too far, rebase() moves the origin and everything
## listening to origin_changed repositions itself. The simulation never sees it.
##
## Isometric layout: 128 x 64 tiles, map x pointing down-right on screen and
## map y pointing down-left (Godot's TILE_LAYOUT_DIAMOND_DOWN). A tile's center
## is at iso(tile - origin).

signal origin_changed(old_origin: Vector2i, new_origin: Vector2i)

const HALF_TILE_W := 64.0
const HALF_TILE_H := 32.0

var origin_tile := Vector2i.ZERO


static func iso(tile: Vector2) -> Vector2:
	return Vector2((tile.x - tile.y) * HALF_TILE_W, (tile.x + tile.y) * HALF_TILE_H)


static func iso_inverse(px: Vector2) -> Vector2:
	var a := px.x / HALF_TILE_W
	var b := px.y / HALF_TILE_H
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


func tile_to_render(tile: Vector2) -> Vector2:
	return iso(tile - Vector2(origin_tile))


func render_to_tile(px: Vector2) -> Vector2:
	return iso_inverse(px) + Vector2(origin_tile)


## Moves the origin to the focus if it is more than max_distance_tiles away
## along either axis. Returns true if it moved.
func maybe_rebase(focus_tile: Vector2, max_distance_tiles: float) -> bool:
	var d := focus_tile - Vector2(origin_tile)
	if absf(d.x) <= max_distance_tiles and absf(d.y) <= max_distance_tiles:
		return false
	rebase(Vector2i(roundi(focus_tile.x), roundi(focus_tile.y)))
	return true


func rebase(new_origin: Vector2i) -> void:
	if new_origin == origin_tile:
		return
	var old := origin_tile
	origin_tile = new_origin
	origin_changed.emit(old, new_origin)
