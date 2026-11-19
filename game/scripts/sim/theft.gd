class_name Theft
extends RefCounted
## The NPC food theft rule (GDD §17, §37), the last step of a household's rationing (§10:
## eat less, buy, eat the seed corn, ask for alms, steal).
##
## Who steals: someone whose Hunger is at or below their theft_threshold (15), when
##   - their household has no food it can eat now: under a meal of ready food, or, if it
##     can cook (a hearth that is lit or has fuel to hand), of ready food, grain and raw
##     meat altogether. Food bought and not yet carried home counts: it's coming.
##   - it has no alms to ask for today (given already, or none to be had: §33),
##   - it can't buy any: its free coin is below the cheapest meal for sale in its settlement
##     (a meal at the inn, a meal of ready food at a shop counter or stall, or a lot of ready
##     food, or of grain if it can cook, on the board),
##   - and they believe no one sees them: nobody awake outside their household that they
##     can see where they steal. At Hunger 5 or below they steal even when watched.
## What: a day's food for the household (2 meals a member), ready food first, then grain if it
##   can cook, from the home or station pile in its settlement where it gets the most of that
##   (the nearest of equals). They carry it home. What's stolen becomes the household's:
##   Phase 1 doesn't follow stolen goods (taking them back comes with confrontation, Phase 2).
## The crime is recorded with who really saw it (Sight.witnesses), one record per owner robbed.
## Each witness outside the thief's household thinks 15 worse of the thief, one of the
## household robbed 40 worse (OpinionSystem). Reports to the reeve or the steward come in 9b.

const THRESHOLD := 15.0
const DESPERATE_AT := 5.0
const CRIME := "theft"


## Whether the rule says this person steals now (everything but who's watching, which they
## judge where they steal).
static func wants_to_steal(world: WorldState, p: Pawn) -> bool:
	if not p.alive or p.hunger > p.theft_threshold:
		return false
	var h: Household = world.households.get(p.household_id)
	if h == null:
		return false
	return why_not(world, p, h) == ""


## Why the rule doesn't send this hungry person stealing ("" if it does). For the inspector too.
static func why_not(world: WorldState, p: Pawn, h: Household) -> String:
	if meals_at_hand(world, h) >= 1.0:
		return "has food"
	if HouseholdPlanner.alms_due(world, h) > 0:
		return "alms to ask for"
	if float(world.market.free_coin(world, h.owner_key())) >= cheapest_meal_f(world, h, p):
		return "can buy food"
	return ""


## Meals the household can eat now: ready food, and, if it can cook, its grain and raw meat
## (HouseholdPlanner.eatable_meals); food bought but not yet home counts too.
static func meals_at_hand(world: WorldState, h: Household) -> float:
	var key := h.owner_key()
	var cook := can_cook(world, h)
	var meals := 0.0
	if cook:
		meals = HouseholdPlanner.eatable_meals(world, h)
	else:
		for inv in HouseholdPlanner._household_inventories(world, h):
			for item_id in HouseholdPlanner.READY_FOOD:
				meals += world.content.item(item_id).meals_in(inv.count(item_id, key))
	var coming := world.market.incoming(key)
	for item_id in coming:
		if HouseholdPlanner.READY_FOOD.has(item_id) or (cook and item_id == "grain"):
			meals += world.content.item(str(item_id)).meals_in(int(coming[item_id])) if item_id != "grain" \
				else int(coming[item_id]) / 1000.0 * HouseholdPlanner.GRAIN_MEALS_PER_KG
	return meals


## Whether the household can cook: its hearth is lit, or it has fuel for it at home.
static func can_cook(world: WorldState, h: Household) -> bool:
	var hearth := JobScripts.household_station(world, h.id, "hearth")
	if hearth == null:
		return false
	if hearth.fuel_hours > 0.0:
		return true
	var fuel := world.content.workstation(hearth.def_id).fuel_item
	var key := h.owner_key()
	return h.stores.count(fuel, key) + hearth.pile.count(fuel, key) > 0


## The cheapest meal for sale in the household's settlement, in farthings (INF if none):
## a meal at an inn, a meal of ready food at a counter or stall, or the smallest lot of food
## on the board (grain only if the household can cook).
static func cheapest_meal_f(world: WorldState, h: Household, p: Pawn) -> float:
	var best := INF
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var inn: Household = world.households[household_id]
		if inn != h and inn.role == "inn" and inn.settlement == h.settlement \
				and Shops.meals_for_sale(world, inn) >= 1.0 and Shops.will_serve(world, inn, p):
			best = minf(best, Shops.MEAL_PRICE_F)
	for item_id: String in HouseholdPlanner.READY_FOOD:
		var d := world.content.item(item_id)
		var portion := ceili(d.units_per_display_unit() / d.meals)
		for seller in Shops.sellers(world, h.settlement, item_id):
			if seller != h and Shops.will_serve(world, seller, p) \
					and Shops.for_sale(world, seller, item_id, h.settlement) >= portion:
				best = minf(best, Shops.unit_price(world, seller, p, item_id) * portion)
	var offered := world.market.offered_items(h.settlement)
	var foods: Array = HouseholdPlanner.READY_FOOD.duplicate()
	if can_cook(world, h):
		foods.append("grain")
	for item_id: String in foods:
		if offered.has(item_id):
			best = minf(best, world.price_of(item_id, h.settlement) * world.content.item(item_id).bulk_lot)
	return best


## The food the thief means to take for its household: a day's meals, ready food first (in the
## order people like it), then grain if the household can cook. {item: qty} for one place.
static func wanted_from(world: WorldState, p: Pawn, h: Household, inv: Inventory) -> Dictionary:
	var day := world.clock.day_index()
	var meals_left := h.member_ids.size() * HouseholdPlanner.MEALS_PER_DAY
	var out := {}
	for item_id: String in AIContext.FOOD_PREFERENCE:
		if meals_left <= 0.0:
			break
		var d := world.content.item(item_id)
		var there := _others(world, p, inv, item_id, day)
		var portion := ceili(d.units_per_display_unit() / d.meals)
		var take := mini(there, ceili(meals_left / d.meals * d.units_per_display_unit()))
		take = take / portion * portion  # whole meals
		if take > 0:
			out[item_id] = take
			meals_left -= d.meals_in(take)
	if meals_left > 0.0 and can_cook(world, h):
		var grain := mini(_others(world, p, inv, "grain", day),
			ceili(meals_left / HouseholdPlanner.GRAIN_MEALS_PER_KG * 1000.0))
		if grain >= ceili(1000.0 / HouseholdPlanner.GRAIN_MEALS_PER_KG):  # a meal or more
			out["grain"] = grain
	return out


## Units of an item in an inventory that the person may not take: someone else's.
static func _others(world: WorldState, p: Pawn, inv: Inventory, item_id: String, day: int) -> int:
	var n := 0
	for stack in inv.stacks:
		if stack.item_id == item_id and not world.ownership.check_take(world, p, stack, day)["allowed"]:
			n += stack.quantity
	return n


## Where to steal: the place in the household's settlement (another household's home, or a
## station's pile) with the most of the food it would take, up to a day's, and the nearest of
## those that give as much. Starving neighbours have a meal or two at most, so thieves go to the
## bigger stores (the inn, the manor, the shops, the barns) rather than rob each other. {} if
## nowhere has a meal to take, else {"place": ref, "tile": where to stand, "items": {item: qty}}.
static func target(world: WorldState, p: Pawn, h: Household) -> Dictionary:
	var places: Array[Dictionary] = []  # {"place", "tile", "inv"}
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var other: Household = world.households[household_id]
		if other != h and other.settlement == h.settlement and other.home_tile.x >= 0:
			places.append({"place": "home:%d" % other.id, "tile": other.home_tile, "inv": other.stores})
	var station_ids := world.stations.keys()
	station_ids.sort()
	for station_id in station_ids:
		var s: Station = world.stations[station_id]
		if s.pile.stacks.is_empty() or s.household_id == h.id:
			continue
		var owner: Household = world.households.get(s.household_id)
		if (owner.settlement if owner != null else world.settlement_at(s.tile)) == h.settlement:
			places.append({"place": "station:%d" % s.id, "tile": s.tile, "inv": s.pile})
	var best := {}
	var best_meals := 0.0
	var best_d := INF
	for place in places:
		var items := wanted_from(world, p, h, place["inv"])
		if items.is_empty():
			continue
		var meals := meals_in(world, items)
		var d := Vector2(p.tile).distance_squared_to(Vector2(place["tile"]))
		if meals > best_meals + 0.001 or (absf(meals - best_meals) <= 0.001 and d < best_d):
			best_meals = meals
			best_d = d
			best = {"place": place["place"], "tile": place["tile"], "items": items}
	return best


## Meals in some food ({item: qty}), grain as pottage.
static func meals_in(world: WorldState, items: Dictionary) -> float:
	var meals := 0.0
	for item_id: String in items:
		if item_id == "grain":
			meals += int(items[item_id]) / 1000.0 * HouseholdPlanner.GRAIN_MEALS_PER_KG
		else:
			meals += world.content.item(item_id).meals_in(int(items[item_id]))
	return meals


## Whether the person thinks nobody sees them: nobody awake outside their household that they
## can see from where they stand.
static func believes_unseen(world: WorldState, p: Pawn) -> bool:
	for other_id in world.people_ids():
		var other: Pawn = world.people[other_id]
		if other == p or not other.alive or other.asleep:
			continue
		if p.household_id != 0 and other.household_id == p.household_id:
			continue
		if Sight.sees_pawn(world, p, other):
			return false
	return true


## The "steal" action, at the place: takes up to the wanted food that isn't the thief's, which
## becomes their household's, records the crime and its witnesses, and turns the witnesses
## against the thief. "" or why not ("watched": they think someone sees them and aren't desperate).
static func steal(world: WorldState, p: Pawn, place: String, items: Dictionary) -> String:
	var from := world.place_inventory(place)
	if from == null or not world.near(p.tile, world.place_tile(place)):
		return "not at " + place
	var h: Household = world.households.get(p.household_id)
	if h == null:
		return "has no household"
	if p.hunger > DESPERATE_AT and not believes_unseen(world, p):
		return "watched"
	var day := world.clock.day_index()
	var key := h.owner_key()
	var room := p.carry_capacity_kg(world.content) - p.carried_kg(world.content)
	var taken := {}  # owner key -> {item: qty}
	for item_id: String in items:
		var unit := world.content.item(item_id).weight_kg(1)
		var want := mini(int(items[item_id]), floori(room / unit + 0.000001) if unit > 0.0 else int(items[item_id]))
		for stack: ItemStack in from.stacks.duplicate():
			if want <= 0:
				break
			if stack.item_id != item_id or world.ownership.check_take(world, p, stack, day)["allowed"]:
				continue
			var owner := stack.owner
			var n := mini(want, stack.quantity)
			Shops._hand_over(world, from, p.inventory, item_id, n, owner, key)
			want -= n
			room -= n * unit
			var goods: Dictionary = taken.get(owner, {})
			goods[item_id] = int(goods.get(item_id, 0)) + n
			taken[owner] = goods
	if taken.is_empty():
		return "nothing to steal"
	var owners := taken.keys()
	owners.sort()
	var seen := false
	for owner: String in owners:
		var event := world.record_crime(p, CRIME, owner, {"place": place, "goods": taken[owner]})
		seen = _witnessed(world, p, owner, event["witnesses"]) or seen
	world.stats["thefts"] = int(world.stats.get("thefts", 0)) + 1
	if seen:
		world.stats["thefts_seen"] = int(world.stats.get("thefts_seen", 0)) + 1
	return ""


## Opinions after a theft (GDD §35, §37): each witness outside the thief's household thinks 15
## worse of them; one of those robbed, 40 worse. Whether anyone outside the household saw it.
static func _witnessed(world: WorldState, p: Pawn, owner: String, witnesses: Array) -> bool:
	var robbed := victims(world, owner)
	var seen := false
	for witness_id: int in witnesses:
		var w: Pawn = world.people.get(witness_id)
		if w == null or (p.household_id != 0 and w.household_id == p.household_id):
			continue
		seen = true
		OpinionSystem.change(world, w, p, OpinionSystem.THEFT_VICTIM if robbed.has(witness_id) else OpinionSystem.THEFT_WITNESS)
	return seen


## The people robbed when goods of this owner are stolen: the person, the household's members,
## or a faction's leader (the lord, for his grain).
static func victims(world: WorldState, owner: String) -> Array[int]:
	var out: Array[int] = []
	match Ownership.kind_of(owner):
		"person":
			out.append(Ownership.id_of(owner).to_int())
		"household":
			var h: Household = world.households.get(Ownership.id_of(owner).to_int())
			if h != null:
				for member_id in h.member_ids:
					out.append(member_id)
		"faction":
			var f: Faction = world.factions.get(Ownership.id_of(owner))
			if f != null and f.leader_id != 0:
				out.append(f.leader_id)
	return out
