class_name Cart
extends RefCounted
## The carter's mule cart (GDD §24.1): 300 kg of goods and 2 passengers besides the
## driver, on a daily schedule between the town square and the hamlet's cross.
## It moves only with its driver aboard, at about 2.5 tiles a second, along the road.
## Whoever rides it moves with it. See CartSystem.

const CAPACITY_KG := 300.0
const SEATS := 2
const TILES_PER_SECOND := 2.5
const FARE_F := 1
## Freight: 1f for every 20 kg or part of it.
const FREIGHT_KG_PER_F := 20.0
## Departures each day (GDD §24.1): [stop, hour]. The cart spends the night in town.
const SCHEDULE := [["hale_market", 7.0], ["hamlet", 10.0], ["hale_market", 14.0], ["hamlet", 16.5]]

var id: int = 0
## The carter's household.
var household_id: int = 0
var tile := Vector2i.ZERO
var move_next := Vector2i.ZERO
var move_progress: float = 0.0
var inventory := Inventory.new()
## Stop tiles by settlement.
var stops: Dictionary = {}
## The settlement it stands at, or "" while on the road.
var at: String = ""
## Where it's going while on the road.
var heading: String = ""
var path: Array[Vector2i] = []
var path_index: int = 0
var driver_id: int = 0
var passenger_ids: Array[int] = []
## The hour of the last departure today (-1 before the first); reset at midnight.
var last_departure_hour: float = -1.0
## False on a winter day the mule had no straw: no runs that day.
var mule_fed: bool = true
## Freight owed for goods carried to a woodpile (D45, Woodpiles): owner key -> farthings.
var freight_owed: Dictionary = {}
## The settlement it left on its run, while it's on the road between the stops ("" otherwise,
## and on a drive within a settlement): who hears the news of that board when it arrives.
var came_from: String = ""


func _init() -> void:
	inventory.capacity_kg = CAPACITY_KG


func owner_key() -> String:
	return Ownership.household(household_id)


func riders() -> Array[int]:
	var out: Array[int] = []
	if driver_id != 0:
		out.append(driver_id)
	out.append_array(passenger_ids)
	return out


## The next departure from where it stands, as [destination, hour], or [] if none is left today.
func next_departure() -> Array:
	if at == "":
		return []
	for i in SCHEDULE.size():
		var entry: Array = SCHEDULE[i]
		if entry[0] == at and float(entry[1]) > last_departure_hour:
			var to: String = SCHEDULE[(i + 1) % SCHEDULE.size()][0]
			return [to, float(entry[1])]
	return []


static func freight_fee(kg: float) -> int:
	return ceili(kg / FREIGHT_KG_PER_F) if kg > 0.0 else 0


func get_state() -> Dictionary:
	return {"id": id, "household": household_id, "tile": tile, "next": move_next, "progress": move_progress,
		"inventory": inventory.get_state(), "stops": stops, "at": at, "heading": heading, "path": path,
		"path_index": path_index, "driver": driver_id, "passengers": passenger_ids, "last_departure": last_departure_hour,
		"mule_fed": mule_fed, "freight_owed": freight_owed, "came_from": came_from}


static func from_state(s: Dictionary) -> Cart:
	var c := Cart.new()
	c.id = int(s["id"])
	c.household_id = int(s["household"])
	c.tile = s["tile"]
	c.move_next = s["next"]
	c.move_progress = float(s["progress"])
	c.inventory = Inventory.from_state(s["inventory"])
	c.stops = s["stops"]
	c.at = str(s["at"])
	c.heading = str(s["heading"])
	c.path.assign(s["path"])
	c.path_index = int(s["path_index"])
	c.driver_id = int(s["driver"])
	c.passenger_ids.assign(s["passengers"])
	c.last_departure_hour = float(s["last_departure"])
	c.mule_fed = bool(s["mule_fed"])
	for k: String in (s.get("freight_owed", {}) as Dictionary):
		c.freight_owed[k] = int(s["freight_owed"][k])
	c.came_from = str(s.get("came_from", ""))
	return c
