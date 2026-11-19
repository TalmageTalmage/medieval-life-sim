class_name Station
extends RefCounted
## A workstation placed on the map (an instance of a WorkstationDef): a hearth,
## an oven, the woodward's chopping block, a well, a bed...
## Each has a pile: the goods lying at it (logs by the chopping block, grain
## stacks in the barn, sawn planks by the sawpit), each stack with its own owner.
## Its owner is in the ownership records under subject().

var id: int = 0
var def_id: String = ""
var tile := Vector2i.ZERO
## Household it belongs to, for display (0 = the lord's or the commons').
var household_id: int = 0
var pile := Inventory.new()
## Hours of fuel left (hearths).
var fuel_hours: float = 0.0
## Pawn using it right now (0 = free).
var user_id: int = 0
## Work left to finish on its own (charcoal clamp, smokehouse):
## {"recipe": id, "done_tick": int, "owner": String, "quality": int}
var batch: Dictionary = {}


func subject() -> String:
	return "station:%d" % id


func is_lit(def: WorkstationDef) -> bool:
	match def.lit_mode:
		WorkstationDef.LitMode.WHILE_FUELED:
			return fuel_hours > 0.0
		WorkstationDef.LitMode.WHILE_WORKING:
			return user_id != 0 or not batch.is_empty()
	return false


func get_state() -> Dictionary:
	return {"id": id, "def": def_id, "tile": tile, "household": household_id, "pile": pile.get_state(),
		"fuel_hours": fuel_hours, "user": user_id, "batch": batch}


static func from_state(s: Dictionary) -> Station:
	var st := Station.new()
	st.id = int(s["id"])
	st.def_id = str(s["def"])
	st.tile = s["tile"]
	st.household_id = int(s["household"])
	st.pile = Inventory.from_state(s["pile"])
	st.fuel_hours = float(s["fuel_hours"])
	st.user_id = int(s["user"])
	st.batch = s["batch"]
	return st
