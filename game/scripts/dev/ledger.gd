class_name Ledger
extends RefCounted
## The conservation ledger (GDD dev tools, §42 "zero unexplained item or coin changes").
## Every item or coin that enters or leaves the world is recorded with a cause:
##   created   - grown, born, made by a recipe, minted, generated at world creation, dev-spawned
##   consumed  - eaten, burned as fuel, used up as a recipe input
##   destroyed - fire, spoilage, lost
## Moving things between people, stores or places is not recorded.
## verify() compares what the ledger expects to exist against what the world's
## holders actually report, item by item.

const CREATED := "created"
const CONSUMED := "consumed"
const DESTROYED := "destroyed"
const HISTORY_DAYS := 120

## item_id -> {"created": int, "consumed": int, "destroyed": int}
var totals: Dictionary = {}
## Today's flows: "item_id|kind|cause" -> quantity
var today: Dictionary = {}
## One summary per closed day, oldest first: {"day": int, "flows": Dictionary, "places": Dictionary}
var history: Array[Dictionary] = []
## Today's flows by where they happened (for the economy dashboard; not hashed, but saved):
## "settlement|item_id|kind" -> quantity. Every event lands in exactly one settlement.
var places_today: Dictionary = {}

var _counters: Array[Callable] = []


func record(kind: String, item_id: String, qty: int, cause: String) -> void:
	if qty < 0:
		push_error("Ledger: negative quantity %d for %s (%s)" % [qty, item_id, cause])
		return
	if qty == 0:
		return
	if not totals.has(item_id):
		totals[item_id] = {CREATED: 0, CONSUMED: 0, DESTROYED: 0}
	var t: Dictionary = totals[item_id]
	t[kind] = int(t[kind]) + qty
	var key := "%s|%s|%s" % [item_id, kind, cause]
	today[key] = int(today.get(key, 0)) + qty


## Notes where an event the ledger recorded happened (WorldState does this beside each record).
func note_place(settlement: String, kind: String, item_id: String, qty: int) -> void:
	if qty <= 0:
		return
	var key := "%s|%s|%s" % [settlement, item_id, kind]
	places_today[key] = int(places_today.get(key, 0)) + qty


func created(item_id: String, qty: int, cause: String) -> void:
	record(CREATED, item_id, qty, cause)


func consumed(item_id: String, qty: int, cause: String) -> void:
	record(CONSUMED, item_id, qty, cause)


func destroyed(item_id: String, qty: int, cause: String) -> void:
	record(DESTROYED, item_id, qty, cause)


## How much of an item should exist in the world right now.
func expected(item_id: String) -> int:
	if not totals.has(item_id):
		return 0
	var t: Dictionary = totals[item_id]
	return int(t[CREATED]) - int(t[CONSUMED]) - int(t[DESTROYED])


## A counter is a Callable returning {item_id: quantity} for everything one kind
## of holder has (inventories, stores, the ground...). Their results are summed.
func add_counter(counter: Callable) -> void:
	_counters.append(counter)


func count_world() -> Dictionary:
	var out := {}
	for counter in _counters:
		var counted: Dictionary = counter.call()
		for item_id in counted:
			out[item_id] = int(out.get(item_id, 0)) + int(counted[item_id])
	return out


## Empty when every item balances; otherwise one line per item that doesn't.
func verify() -> PackedStringArray:
	var actual := count_world()
	var ids := {}
	for item_id in totals:
		ids[item_id] = true
	for item_id in actual:
		ids[item_id] = true
	var sorted_ids := ids.keys()
	sorted_ids.sort()
	var problems := PackedStringArray()
	for item_id in sorted_ids:
		var want := expected(item_id)
		var have := int(actual.get(item_id, 0))
		if want != have:
			problems.append("%s: ledger expects %d, world holds %d (%+d unexplained)" % [item_id, want, have, have - want])
	return problems


func close_day(day: int) -> Dictionary:
	var summary := {"day": day, "flows": today, "places": places_today}
	history.append(summary)
	while history.size() > HISTORY_DAYS:
		history.pop_front()
	today = {}
	places_today = {}
	return summary


func get_state() -> Dictionary:
	return {"totals": totals, "today": today}


func set_state(state: Dictionary) -> void:
	totals = state["totals"]
	today = state["today"]


## The closed days' flows, for the dev tools (saved, but not part of the hash).
func set_history(days: Array) -> void:
	history.assign(days)
