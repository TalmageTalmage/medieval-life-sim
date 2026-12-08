class_name Woodpiles
extends RefCounted
## The woodward's woodpiles (D45, GDD §24.1): one by each cart stop. His household stacks
## firewood on the hamlet's. When the cart leaves for Hale Market the carter loads it (as much as
## there's room for after his own goods) and keeps a tab of the freight (1f per 20 kg), and sets it
## down on the town's woodpile when he gets there. The woodward offers it on Hale Market's board
## from there; buyers pay and collect at the woodpile. When the cart leaves town the carter takes
## the takings off the town's woodpile, keeps what he's owed, and sets the rest down on the
## hamlet's when he gets there, with the news of the town's board. He loads nothing more for
## someone who owes him more than MAX_TAB_F. The household brings the takings home.
##
## How much to send (to_ship): when the town's price, as the woodward last heard it, beats the
## hamlet's by more than the freight, and while firewood in the hamlet is no dearer than its base
## price (the hamlet's buyers come first), enough for SHIP_DAYS days of the town's bids, less
## what's already at either woodpile or on the cart, at most a cartload, out of what he has beyond
## his own use and HOME_LOTS lots for the hamlet's board. In whole lots, as the board sells them.

const ITEM := "firewood"
const STATION := "woodpile"
const MAX_TAB_F := 20
const SHIP_DAYS := 2.0
const CARTLOAD := 60
const HOME_LOTS := 1
## The woodward's carriers (D62): when the town's price, as he last heard it, is more than
## CARRY_ABOVE times the hamlet's (and hamlet firewood no dearer than its base price: the
## hamlet's buyers first), a hand hired on the labour board carries firewood from his stock at home
## to his town woodpile, back and forth through the day: enough for CARRY_DAYS of the town's bids
## beyond what the cart takes (what's on either woodpile or the cart, and the load being stacked
## for it), out of what he has beyond his own use, that load and a day of the hamlet's bids (at
## least a lot). The cart keeps its freight; the carriers carry what it can't.
const CARRY_ABOVE := 2.0
const CARRY_DAYS := 2.0
## A carrier's day as the woodward reckons it for the wage he'd pay: about this many bundles (a load
## of 8 or so, there and back several times).
const CARRY_DAY_BUNDLES := 40


## A household's woodpile in a settlement, or null.
static func pile_in(world: WorldState, h: Household, settlement: String) -> Station:
	var ids := world.stations.keys()
	ids.sort()
	for station_id in ids:
		var s: Station = world.stations[station_id]
		if s.def_id == STATION and s.household_id == h.id and world.settlement_at(s.tile) == settlement:
			return s
	return null


## The settlement a household sends firewood to: one where it has a woodpile, with another at
## home. "" if none.
static func away(world: WorldState, h: Household) -> String:
	if pile_in(world, h, h.settlement) == null:
		return ""
	for settlement in world.market.settlements():
		if settlement != h.settlement and pile_in(world, h, settlement) != null:
			return settlement
	return ""


## The freight on one base unit of firewood, in farthings.
static func freight_per_unit(world: WorldState) -> float:
	return world.content.item(ITEM).weight_kg(1) / Cart.FREIGHT_KG_PER_F


## Firewood the household has at its woodpiles and on the cart.
static func under_way(world: WorldState, h: Household) -> int:
	var key := h.owner_key()
	var n := 0
	for settlement in world.market.settlements():
		var s := pile_in(world, h, str(settlement))
		if s != null:
			n += s.pile.count(ITEM, key)
	var cart_ids := world.carts.keys()
	cart_ids.sort()
	for cart_id in cart_ids:
		n += (world.carts[cart_id] as Cart).inventory.count(ITEM, key)
	return n


## Firewood to carry to the hamlet's woodpile now (see the header). 0 when it doesn't pay.
static func to_ship(world: WorldState, h: Household, plan: Dictionary) -> int:
	var town := away(world, h)
	if town == "" or not plan.has("fuel"):
		return 0
	var here := world.price_of(ITEM, h.settlement)
	if here > world.content.item(ITEM).base_price_per_unit() + 0.000001:
		return 0  # short at home: the hamlet's buyers first
	var there := world.market.known_price(h, town, ITEM)
	if there <= 0.0 or there - freight_per_unit(world) <= here:
		return 0
	var seen: Dictionary = h.known_boards.get(town, {})
	var demand := maxf(world.market.demand_per_day(town, ITEM, 2, int(seen.get("day", 0))), 0.0)
	var going := under_way(world, h)
	var lot := maxi(world.content.item(ITEM).bulk_lot, 1)
	var spare := HouseholdPlanner.trade_stock(world, h, ITEM) - going + _on_cart(world, h) \
		- HouseholdPlanner.own_use(plan, ITEM) - HOME_LOTS * lot
	var total := mini(mini(ceili(demand * SHIP_DAYS), CARTLOAD), going + maxi(spare, 0)) / lot * lot
	return maxi(total - going, 0)


## Firewood for a carrier to take to the town's woodpile now (see CARRY_ABOVE). 0 when it isn't
## wanted there or doesn't pay.
static func to_carry(world: WorldState, h: Household, plan: Dictionary) -> int:
	var town := away(world, h)
	if town == "" or not plan.has("fuel"):
		return 0
	var here := world.price_of(ITEM, h.settlement)
	if here > world.content.item(ITEM).base_price_per_unit() + 0.000001:
		return 0  # short at home: the hamlet's buyers first
	var there := world.market.known_price(h, town, ITEM)
	if there <= here * CARRY_ABOVE:
		return 0
	var seen: Dictionary = h.known_boards.get(town, {})
	var demand := maxf(world.market.demand_per_day(town, ITEM, 2, int(seen.get("day", 0))), 0.0)
	# The cart's load still to be stacked, as it stands now: what's stacked already is under way.
	var for_cart := to_ship(world, h, plan)
	var wanted := ceili(demand * CARRY_DAYS) - under_way(world, h) - for_cart
	var lot := maxi(world.content.item(ITEM).bulk_lot, 1)
	var hamlet_day := ceili(maxf(world.market.demand_per_day(h.settlement, ITEM, 2), 0.0))
	var at_home := h.stores.count(ITEM, h.owner_key())
	return maxi(mini(wanted, at_home - HouseholdPlanner.own_use(plan, ITEM) - for_cart - maxi(HOME_LOTS * lot, hamlet_day)), 0)


static func _on_cart(world: WorldState, h: Household) -> int:
	var n := 0
	for cart_id in world.carts:
		n += (world.carts[cart_id] as Cart).inventory.count(ITEM, h.owner_key())
	return n


## The households with a woodpile in the settlement a cart stands in, by id: all of them as it
## leaves (the carter takes on what's waiting as he goes, even when he leaves from a seller's
## door), or, `near` set, those whose woodpile is within reach of where it stands (to set down).
static func _at_stop(world: WorldState, cart: Cart, near: bool = true) -> Array[Household]:
	var out: Array[Household] = []
	if cart.at == "":
		return out
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		var s := pile_in(world, h, cart.at)
		if s != null and (not near or Vector2(cart.tile).distance_to(Vector2(s.tile)) <= Market.CART_REACH_TILES):
			out.append(h)
	return out


## Firewood a household has at its woodpiles away from home (not offered on its own board).
static func away_stock(world: WorldState, h: Household) -> int:
	var town := away(world, h)
	return pile_in(world, h, town).pile.count(ITEM, h.owner_key()) if town != "" else 0


## As a cart leaves for `to`: loads the firewood waiting on the woodpiles of households that
## have one at each end (keeping a tab of the freight), or, heading for their home, their takings
## (less what they owe the carter).
static func load_cart(world: WorldState, cart: Cart, to: String) -> void:
	var db := world.content
	for h in _at_stop(world, cart, false):
		var dest := pile_in(world, h, to)
		if dest == null:
			continue
		var key := h.owner_key()
		var pile := pile_in(world, h, cart.at).pile
		var tab := int(cart.freight_owed.get(key, 0))
		if cart.at == h.settlement:
			if tab > MAX_TAB_F:
				continue
			var unit_kg := db.item(ITEM).weight_kg(1)
			var lot := maxi(db.item(ITEM).bulk_lot, 1)
			var room := floori((Cart.CAPACITY_KG - cart.inventory.weight_kg(db)) / unit_kg + 0.000001)
			var n := world.move_items(pile, cart.inventory, ITEM, mini(pile.count(ITEM, key), room) / lot * lot, key)
			if n > 0:
				cart.freight_owed[key] = tab + Cart.freight_fee(n * unit_kg)
		elif to == h.settlement:
			var coin := pile.count("coin", key)
			var paid := mini(coin, tab)
			if paid > 0:
				Shops._hand_over(world, pile, cart.inventory, "coin", paid, key, cart.owner_key())
				if tab - paid > 0:
					cart.freight_owed[key] = tab - paid
				else:
					cart.freight_owed.erase(key)
			world.move_items(pile, cart.inventory, "coin", coin - paid, key)


## As a cart comes to a stand: sets down what it carries for households with a woodpile within
## reach (firewood, takings), and, when it has come from the other stop (`from`), those living
## here hear the news of their woodpile's board there.
static func unload_cart(world: WorldState, cart: Cart, from: String = "") -> void:
	for h in _at_stop(world, cart):
		var key := h.owner_key()
		var pile := pile_in(world, h, cart.at).pile
		for item_id in [ITEM, "coin"]:
			world.move_items(cart.inventory, pile, item_id, cart.inventory.count(item_id, key), key)
		if cart.at == h.settlement and from != "" and from == away(world, h):
			h.known_boards[from] = {"day": world.clock.day_index(), "offered": world.market.offered_items(from)}


## Asks on the woodpile's board for the firewood waiting there, priced as any seller's on that
## board, and never below what it cost: the household's cost at home plus the freight, plus 10%.
static func asks_away(world: WorldState, h: Household) -> Array:
	var out := []
	var town := away(world, h)
	if town == "":
		return out
	var s := pile_in(world, h, town)
	var d := world.content.item(ITEM)
	var lot := maxi(d.bulk_lot, 1)
	var lots := s.pile.count(ITEM, h.owner_key()) / lot
	if lots <= 0:
		return out
	var cost := (HouseholdPlanner.cost_floor(world, h, ITEM) / HouseholdPlanner.COST_MARKUP + freight_per_unit(world)) \
		* HouseholdPlanner.COST_MARKUP
	var price := HouseholdPlanner.ask_price(world, h, ITEM, lots, town, cost)
	out.append({"item": ITEM, "qty": lots * lot, "price": price, "place": "station:%d" % s.id, "settlement": town})
	return out
