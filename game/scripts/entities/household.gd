class_name Household
extends RefCounted
## A household (GDD §9): it owns coin, stock and property together and plans
## with the household planner (step 4). Its stores stand in for the containers
## in its buildings until those are placed at world creation (step 7).

var id: int = 0
var name: String = ""
## Settlement id ("hamlet", "hale_market").
var settlement: String = ""
var faction_id: String = ""
var member_ids := PackedInt64Array()
var stores := Inventory.new()
## Where the household's stores are; its hearth, beds and table stand next to it.
var home_tile := Vector2i(-1, -1)
## Its field strip's tiles, column by column (the same as the world's field records; cached).
var field_tiles: Array[Vector2i] = []
## Its flax plot's tiles (D38): field tiles too, kept for flax (the world's field_plants; cached).
var flax_tiles: Array[Vector2i] = []
## What the household does: "farmer", "baker", "woodward", "hunter", "reeve", "manor",
## "smith", "shop", "inn", "carter", "lodger".
var role: String = ""
## What it owes each year (GDD §25): [{"what": "Rent", "amount_f": 16, "due_day_of_year": 12, "to": "reeve",
## "paid_through": the last year paid, -1 for none}]. See Obligations.
## The lord's share of the harvest is paid in kind at threshing and isn't listed here.
var dues: Array = []
## The reeve's wage taken so far this year (Obligations): {"year", "coin_f", "grain_g"}.
var wage_taken: Dictionary = {}
## Coin put by on market days toward a better tool (a comfort; HouseholdPlanner.plan_comforts).
var tool_fund: float = 0.0
## Today's plan from the household planner (see HouseholdPlanner). Empty until it first runs.
var plan: Dictionary = {}
## What the household knows of each settlement's board (GDD §11): {settlement: {"day": the
## day someone last saw it, "offered": {item: true} for sale then, or null if not noted}}.
## Its own board it sees every day.
var known_boards: Dictionary = {}
## What of its own went off lately (SpoilageSystem): {item id: {day: units thrown away}},
## the last few days only. A trade keeps less of a good for sale when it spoils on it.
var spoiled: Dictionary = {}
## What of its own it sold lately, on the boards and at its counter or stall (Market, Shops):
## {item id: {day: units}}, the last few days only. Bakers bake to it.
var sold: Dictionary = {}


func owner_key() -> String:
	return Ownership.household(id)


## Notes units of an item of its own thrown away today, forgetting days before `keep_from`.
func note_spoiled(item_id: String, qty: int, day: int, keep_from: int) -> void:
	_note(spoiled, item_id, qty, day, keep_from)


## Units of an item of its own thrown away since `from_day`.
func spoiled_since(item_id: String, from_day: int) -> int:
	return _since(spoiled, item_id, from_day)


## Notes units of an item of its own sold today, forgetting days before `keep_from`.
func note_sold(item_id: String, qty: int, day: int, keep_from: int) -> void:
	_note(sold, item_id, qty, day, keep_from)


## Units of an item of its own sold since `from_day`.
func sold_since(item_id: String, from_day: int) -> int:
	return _since(sold, item_id, from_day)


static func _note(record: Dictionary, item_id: String, qty: int, day: int, keep_from: int) -> void:
	var days: Dictionary = record.get(item_id, {})
	for d in days.keys():
		if int(d) < keep_from:
			days.erase(d)
	days[day] = int(days.get(day, 0)) + qty
	record[item_id] = days


static func _since(record: Dictionary, item_id: String, from_day: int) -> int:
	var total := 0
	var days: Dictionary = record.get(item_id, {})
	for d in days:
		if int(d) >= from_day:
			total += int(days[d])
	return total


## The footprint of the household's home building (empty if it has none).
var home_rect := Rect2i()


## Within reach of the stores: anywhere in the home building, or (with no building)
## the home tile and the 8 around it.
func is_at_home(tile: Vector2i) -> bool:
	if home_rect.has_area():
		return home_rect.has_point(tile)
	return home_tile.x >= 0 and absi(tile.x - home_tile.x) <= 1 and absi(tile.y - home_tile.y) <= 1


func has_member(pawn_id: int) -> bool:
	return member_ids.has(pawn_id)


func get_state() -> Dictionary:
	return {"id": id, "name": name, "settlement": settlement, "faction": faction_id,
		"members": member_ids, "stores": stores.get_state(), "home": home_tile, "home_rect": home_rect, "role": role,
		"dues": dues, "wage_taken": wage_taken, "tool_fund": tool_fund, "plan": plan, "known_boards": known_boards,
		"spoiled": spoiled, "sold": sold}


## A household rebuilt from get_state() (loading a save). Its field tiles come from the
## world's field records (WorldState.load_state).
static func from_state(s: Dictionary) -> Household:
	var h := Household.new()
	h.id = int(s["id"])
	h.name = str(s["name"])
	h.settlement = str(s["settlement"])
	h.faction_id = str(s["faction"])
	h.member_ids = PackedInt64Array(s["members"])
	h.stores = Inventory.from_state(s["stores"])
	h.home_tile = s["home"]
	h.home_rect = s["home_rect"]
	h.role = str(s["role"])
	h.dues = s["dues"]
	h.wage_taken = s["wage_taken"]
	h.tool_fund = float(s["tool_fund"])
	h.plan = s["plan"]
	h.known_boards = s["known_boards"]
	h.spoiled = s["spoiled"]
	h.sold = s["sold"]
	return h
