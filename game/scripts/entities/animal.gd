class_name Animal
extends RefCounted
## One wild animal on the map (GDD §31): in Phase 1, a deer in the lord's forest.
## FaunaSystem moves it: it grazes, wanders a few tiles now and then, and runs from
## people who come too close or shoot at it. Its game belongs to whoever owns the
## forest it lives in (the lord's forest: the lord).

var id: int = 0
var def_id: String = ""
var tile := Vector2i.ZERO
## Walking or running: the next tile, and how far toward it (0-1). For drawing.
var move_next := Vector2i.ZERO
var move_progress: float = 0.0
var hp: float = 0.0
## "graze" (standing), "walk" (wandering) or "flee" (running).
var state: String = "graze"
## The tiles it's moving along (a straight line), and the index of the next one.
var path: Array[Vector2i] = []
var path_index: int = 0
## After a fright it stays alert, and doesn't wander off grazing, until this tick.
var alert_until: int = 0
## Arrows lodged in it (they come out with the carcass).
var inventory := Inventory.new()


func is_moving() -> bool:
	return state != "graze"


func get_state() -> Dictionary:
	return {"id": id, "def": def_id, "tile": tile, "next": move_next, "progress": move_progress, "hp": hp,
		"state": state, "path": path, "path_index": path_index, "alert_until": alert_until,
		"inventory": inventory.get_state()}


static func from_state(s: Dictionary) -> Animal:
	var a := Animal.new()
	a.id = int(s["id"])
	a.def_id = str(s["def"])
	a.tile = s["tile"]
	a.move_next = s["next"]
	a.move_progress = float(s["progress"])
	a.hp = float(s["hp"])
	a.state = str(s["state"])
	a.path.assign(s["path"])
	a.path_index = int(s["path_index"])
	a.alert_until = int(s["alert_until"])
	a.inventory = Inventory.from_state(s["inventory"])
	return a
