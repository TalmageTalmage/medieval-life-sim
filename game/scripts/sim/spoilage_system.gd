class_name SpoilageSystem
extends SimSystem
## Food and other perishables go off (GDD §28), hourly.
##   Each item that spoils has a life in hours at normal temperature (bread 3 days, grain
##   32 days). Every hour each stack of it uses up 1 / life of its spoilage, 0 to 1.
##   Winter halves the rate, and so does a granary (the lord's barns); together a quarter.
##   A stack whose spoilage reaches 1 has spoiled and is thrown away (the ledger records it
##   as destroyed, cause "spoiled").
##   Batches of different ages stay apart (ItemStack.MERGE_SPAN) and are kept oldest first,
##   so people eat, cook, sell and hand over their oldest first.
##   A household notes what of its own spoiled; a trade keeps less of that good for sale.
## Everything that holds items ages: what people carry, household stores, station piles
## (the barn's at the granary rate), the ground and the cart.

const WINTER_RATE := 0.5
const CAUSE := "spoiled"
## Starting stores (GDD §26) are last year's: days since each was made, all of them in
## the winter just past (at the winter rate, and the granary's).
const STARTING_AGE_DAYS := {"grain": 4.0, "venison_smoked": 4.0, "flour": 1.0, "bread": 1.0}


func get_id() -> StringName:
	return &"spoilage"


func run(world: WorldState, _tick: int) -> void:
	age_world(world, 1.0 * season_rate(world.clock.season()))


static func season_rate(season: int) -> float:
	return WINTER_RATE if season == SimClock.Season.WINTER else 1.0


## Every inventory in the world with the rate things spoil there, in a fixed order:
## people, households, stations, the ground (by tile), carts. [[Inventory, rate], ...]
static func holders(world: WorldState) -> Array:
	var out := []
	for pawn_id in world.people_ids():
		out.append([(world.people[pawn_id] as Pawn).inventory, 1.0])
	var household_ids := world.households.keys()
	household_ids.sort()
	for household_id in household_ids:
		out.append([(world.households[household_id] as Household).stores, 1.0])
	var station_ids := world.stations.keys()
	station_ids.sort()
	for station_id in station_ids:
		var s: Station = world.stations[station_id]
		out.append([s.pile, world.content.workstation(s.def_id).spoil_rate])
	var tiles := world.ground.keys()
	tiles.sort()
	for tile in tiles:
		out.append([world.ground[tile], 1.0])
	var cart_ids := world.carts.keys()
	cart_ids.sort()
	for cart_id in cart_ids:
		out.append([(world.carts[cart_id] as Cart).inventory, 1.0])
	return out


## Ages everything by `hours` of normal-temperature time (already scaled by the season).
## Returns the base units thrown away, by item.
static func age_world(world: WorldState, hours: float) -> Dictionary:
	var spoiled := {}
	for entry in holders(world):
		var inv: Inventory = entry[0]
		age(world, inv, hours * float(entry[1]), spoiled)
	_tidy_ground(world)
	return spoiled


## Ages each perishable stack in one inventory, throwing away the ones that spoil.
static func age(world: WorldState, inv: Inventory, hours: float, spoiled: Dictionary = {}) -> void:
	for stack in inv.stacks.duplicate():
		var life := world.content.item(stack.item_id).spoil_hours
		if life <= 0.0:
			continue
		stack.spoilage += hours / life
		if is_spoiled(stack):
			spoiled[stack.item_id] = int(spoiled.get(stack.item_id, 0)) + stack.quantity
			_tell_owner(world, stack)
			world.destroy_items(inv, stack, stack.quantity, CAUSE)


## A household notes what of its own spoiled, for its planner (see HouseholdPlanner._sale_target).
static func _tell_owner(world: WorldState, stack: ItemStack) -> void:
	if not stack.owner.begins_with("household:"):
		return
	var h: Household = world.households.get(stack.owner.get_slice(":", 1).to_int())
	if h != null:
		var day := world.clock.day_index()
		h.note_spoiled(stack.item_id, stack.quantity, day, day - HouseholdPlanner.DEMAND_DAYS)


static func is_spoiled(stack: ItemStack) -> bool:
	return stack.spoilage >= 1.0 - 0.000001


## Hours a stack has left where it is now (at `rate`: 0.5 in winter or a granary).
static func hours_left(world: WorldState, stack: ItemStack, rate: float = 1.0) -> float:
	var life := world.content.item(stack.item_id).spoil_hours
	if life <= 0.0:
		return INF
	return maxf(0.0, 1.0 - stack.spoilage) * life / rate


## Gives the starting stores their age (STARTING_AGE_DAYS, at the winter rate).
static func age_starting_stores(world: WorldState) -> void:
	for entry in holders(world):
		var inv: Inventory = entry[0]
		var rate := float(entry[1]) * WINTER_RATE
		for stack in inv.stacks:
			var life := world.content.item(stack.item_id).spoil_hours
			if life > 0.0:
				stack.spoilage = float(STARTING_AGE_DAYS.get(stack.item_id, 0.0)) * SimClock.HOURS_PER_DAY * rate / life


static func _tidy_ground(world: WorldState) -> void:
	var tiles := world.ground.keys()
	tiles.sort()
	for tile in tiles:
		if (world.ground[tile] as Inventory).stacks.is_empty():
			world.ground.erase(tile)
