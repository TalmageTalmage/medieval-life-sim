class_name Building
extends RefCounted
## A building standing on the map: a footprint of floor tiles with thin walls
## along its edges and one door. door_inside is the floor tile by the door,
## door_outside the tile just outside it. Its owner is in the ownership records
## under subject(). Stations (hearths, beds, ovens) stand inside it.

const SIDES := ["north", "south", "east", "west"]

var id: int = 0
var def_id: String = ""
var rect := Rect2i()
var door_side: String = "south"
var door_inside := Vector2i.ZERO
var door_outside := Vector2i.ZERO
## Household it belongs to, for display (0 = the lord's).
var household_id: int = 0
## Burned down (FireSystem): it stays so until Phase 3 brings rebuilding.
var burned: bool = false


func subject() -> String:
	return "building:%d" % id


func contains(tile: Vector2i) -> bool:
	return rect.has_point(tile)


## Sets the door in the middle of a side.
func place_door(side: String) -> void:
	door_side = side
	var mid := rect.position + rect.size / 2
	match side:
		"north":
			door_inside = Vector2i(mid.x, rect.position.y)
			door_outside = door_inside + Vector2i(0, -1)
		"south":
			door_inside = Vector2i(mid.x, rect.end.y - 1)
			door_outside = door_inside + Vector2i(0, 1)
		"west":
			door_inside = Vector2i(rect.position.x, mid.y)
			door_outside = door_inside + Vector2i(-1, 0)
		"east":
			door_inside = Vector2i(rect.end.x - 1, mid.y)
			door_outside = door_inside + Vector2i(1, 0)


## A walk between two floor tiles. Nothing inside blocks the way (furniture
## doesn't), so step straight toward the target.
func path_inside(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [from]
	var t := from
	while t != to:
		t += Vector2i(signi(to.x - t.x), signi(to.y - t.y))
		out.append(t)
	return out


## Floor tiles, nearest the middle first (ties by position, so layouts are stable).
func floor_tiles_by_centrality() -> Array[Vector2i]:
	var center := Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) * 0.5
	var tiles: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			tiles.append(Vector2i(x, y))
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Vector2(a).distance_squared_to(center)
		var db := Vector2(b).distance_squared_to(center)
		if absf(da - db) > 0.0001:
			return da < db
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	return tiles


func get_state() -> Dictionary:
	return {"id": id, "def": def_id, "rect": rect, "door": door_side, "household": household_id, "burned": burned}


static func from_state(s: Dictionary) -> Building:
	var b := Building.new()
	b.id = int(s["id"])
	b.def_id = str(s["def"])
	b.rect = s["rect"]
	b.place_door(str(s["door"]))
	b.household_id = int(s["household"])
	b.burned = bool(s["burned"])
	return b
