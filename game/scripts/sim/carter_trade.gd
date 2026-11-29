class_name CarterTrade
extends RefCounted
## The carter's trading on his own account (GDD §24.1). He knows both boards. At the
## stop away from home he buys lots that will fetch more on his home board, after his
## freight (1f per 20 kg) and a 10% margin, up to what his home board wants (its open
## bids, or its recent daily demand) less what he already holds there. He pays at each
## seller's and ferries the goods to the cart, as many loads as there's time for before
## it leaves. At home he unloads them to his yard and offers them on the board (see
## TradeJobs.Carter). Orders from others come with the player's trade panel (1b).

const GOODS := ["grain", "firewood", "charcoal", "plank", "flour", "bread", "venison_smoked", "straw", "leather", "flax_fibre"]
const MARGIN := 0.1
## Coin he leaves at home for his household.
const KEEP_COIN_F := 20
const LEAVE_MARGIN_HOURS := 0.25
const ROUND_OVERHEAD_TICKS := 40


## The carter brings news (a stand-in for the rumors of Phase 2): what he sees on the other
## settlement's board, the households of his own settlement know as he saw it.
static func bring_news(world: WorldState, carter: Household, settlement: String) -> void:
	if settlement == carter.settlement:
		return
	var seen: Dictionary = carter.known_boards.get(settlement, {})
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if h != carter and h.settlement == carter.settlement:
			h.known_boards[settlement] = seen.duplicate(true)


## How much of a good the carter's household has to sell: its stores less its own use.
static func for_sale(world: WorldState, h: Household, item_id: String, plan: Dictionary = {}) -> int:
	if plan.is_empty():
		plan = h.plan
	var keep := 0
	if plan.has("fuel"):
		keep = HouseholdPlanner.own_use(plan, item_id)
		if item_id == "grain":
			keep = ceili(float(plan["food"]["need_meals"]) / HouseholdPlanner.GRAIN_MEALS_PER_KG) * 1000
		elif item_id == "straw":
			keep = MULE_STRAW_KEPT
	return maxi(h.stores.count(item_id, h.owner_key()) - keep, 0)


## Straw he keeps for the mule's winter (4 days at 3 a day, and a little over).
const MULE_STRAW_KEPT := 15


## The actions that follow the carter's bidding at a board where his cart stands: paying
## for and ferrying what he buys (and anything he bought here before and hasn't fetched).
static func buy_here(world: WorldState, p: Pawn, h: Household, cart: Cart) -> Array:
	var market := world.market
	var settlement := cart.at
	var home := h.settlement
	var follow := []
	if settlement == "" or settlement == home or not market.has_board(home):
		return follow
	var departure := cart.next_departure()
	if departure.is_empty():
		return follow
	var key := h.owner_key()
	var room_kg := Cart.CAPACITY_KG - cart.inventory.weight_kg(world.content)
	for deal in market.deals_for(key):
		if deal["settlement"] == settlement:
			room_kg -= world.content.item(str(deal["item"])).weight_kg(int(deal["qty"]) - int(deal["collected"]))
	var purse := p.inventory.count("coin", key) - market.committed_coin(key)
	# What's worth carrying, most profit per kg first (the cart's room and the time are what run short).
	var candidates := []
	for item_id in GOODS:
		var d := world.content.item(item_id)
		var unit_kg := d.weight_kg(1)
		var max_price := market.ref_price(home, item_id) * (1.0 - MARGIN) - unit_kg / Cart.FREIGHT_KG_PER_F
		var ask := best_ask(market, settlement, item_id, key)
		if max_price > 0.0 and ask <= max_price:
			candidates.append([(max_price - ask) / maxf(unit_kg, 0.001), item_id, max_price])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for candidate in candidates:
		if purse <= 0 or room_kg <= 0.0:
			break
		var item_id: String = candidate[1]
		var max_price: float = candidate[2]
		var d := world.content.item(item_id)
		var unit_kg := d.weight_kg(1)
		var wanted := maxi(open_bids(market, home, item_id), ceili(maxf(market.demand_per_day(home, item_id, 2), 0.0)))
		wanted -= for_sale(world, h, item_id) + cart.inventory.count(item_id, key)
		var qty := mini(wanted, mini(floori(room_kg / unit_kg), floori(purse / max_price)))
		qty = qty / d.bulk_lot * d.bulk_lot
		if qty <= 0:
			continue
		var before := {}
		for deal in market.deals_for(key):
			before[deal["id"]] = true
		var order_id := market.post(world, settlement, "bid", key, item_id, qty, max_price)
		market.match_item(world, settlement, item_id, order_id)
		market.cancel(settlement, key, item_id, "bid")
		for deal in market.deals_for(key):
			if before.has(deal["id"]):
				continue
			purse -= int(deal["total_f"])
			room_kg -= d.weight_kg(int(deal["qty"]))
	return _fetch_all(world, p, cart, h, settlement, float(departure[1]))


## Pays for and loads everything the carter has bought here, nearest place first: he
## drives the cart to each seller's door (or the barn), pays, and loads it there (6 minutes
## per 100 kg), then drives back to the stop if there's time (otherwise the cart leaves
## from where it stands). As much as there's time for; the rest waits for the next visit.
const NEAR_TILES := Market.CART_REACH_TILES
const CART_TICKS_PER_TILE := 1.0 / (Cart.TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS)


static func _fetch_all(world: WorldState, p: Pawn, cart: Cart, h: Household, settlement: String, leaves_at: float) -> Array:
	var follow := []
	var ticks_left := SimClock.hours_to_ticks(leaves_at - world.clock.hour_of_day() - LEAVE_MARGIN_HOURS)
	var stop: Vector2i = cart.stops[settlement]
	var by_place := {}
	for deal in world.market.deals_for(h.owner_key()):
		if deal["settlement"] == settlement and int(deal["qty"]) > int(deal["collected"]):
			if not by_place.has(deal["place"]):
				by_place[deal["place"]] = []
			by_place[deal["place"]].append(deal)
	# The most valuable load first: what the goods fetch at home less what they cost.
	var worth := {}
	for place in by_place:
		var total := 0.0
		for deal in by_place[place]:
			var left := int(deal["qty"]) - int(deal["collected"])
			total += world.market.ref_price(h.settlement, str(deal["item"])) * left - int(deal["total_f"]) * float(left) / int(deal["qty"])
		worth[place] = total
	var places := by_place.keys()
	places.sort_custom(func(a: String, b: String) -> bool:
		return float(worth[a]) > float(worth[b]) or (float(worth[a]) == float(worth[b]) and a < b))
	var spot := cart.tile
	for place in places:
		var place_tile := world.place_tile(str(place))
		var park := spot
		if Vector2(spot).distance_to(Vector2(place_tile)) > NEAR_TILES:
			park = CartSystem.parking(world, str(place))
			var drive_ticks := roundi(Vector2(spot).distance_to(Vector2(park)) * 1.3 * CART_TICKS_PER_TILE)
			if ticks_left < drive_ticks + ROUND_OVERHEAD_TICKS * 3:
				continue
			follow.append(JobScripts.go(spot))
			follow.append({"type": "drive", "cart": cart.id, "to": park, "optional": true})
			ticks_left -= drive_ticks
			spot = park
		for deal in by_place[place]:
			ticks_left = _queue(world, p, cart, deal, follow, ticks_left, spot)
	var back_ticks := roundi(Vector2(spot).distance_to(Vector2(stop)) * 1.3 * CART_TICKS_PER_TILE)
	if spot != cart.tile and ticks_left >= back_ticks:
		follow.append(JobScripts.go(spot))
		follow.append({"type": "drive", "cart": cart.id, "to": stop, "optional": true})
	return follow


## The lowest ask for an item on a board from anyone but `not_owner` (INF if none).
static func best_ask(market: Market, settlement: String, item_id: String, not_owner: String) -> float:
	var best := INF
	for order in market.orders(settlement):
		if order["item"] == item_id and order["side"] == "ask" and order["owner"] != not_owner:
			best = minf(best, float(order["price"]))
	return best


static func open_bids(market: Market, settlement: String, item_id: String) -> int:
	var total := 0
	for order in market.orders(settlement):
		if order["item"] == item_id and order["side"] == "bid":
			total += int(order["qty"])
	return total


## Queues paying for a deal (if not yet paid) and carrying it to the cart, standing at
## `spot`, in loads, as time allows. Returns the ticks left.
static func _queue(world: WorldState, p: Pawn, cart: Cart, deal: Dictionary, follow: Array, ticks_left: int,
		spot: Vector2i) -> int:
	var d := world.content.item(str(deal["item"]))
	var ticks_per_tile := 1.0 / (JobSystem.WALK_TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS)
	var place_tile := world.place_tile(str(deal["place"]))
	if not deal["paid"]:
		var pay_tile := world.place_tile(str(deal["pay_place"]))
		ticks_left -= roundi(Vector2(spot).distance_to(Vector2(pay_tile)) * 2.2 * ticks_per_tile) + ROUND_OVERHEAD_TICKS
		follow.append(JobScripts.go(pay_tile))
		follow.append({"type": "pay", "deal": deal["id"], "optional": true})
	var kg := d.weight_kg(int(deal["qty"]) - int(deal["collected"]))
	if Vector2(spot).distance_to(Vector2(place_tile)) <= Market.CART_REACH_TILES:
		# The cart stands by the goods: load it in one go.
		var load_ticks := maxi(roundi(kg * JobSystem.LOAD_TICKS_PER_KG), 33) + ROUND_OVERHEAD_TICKS
		if ticks_left >= load_ticks:
			follow.append(JobScripts.go(place_tile))
			follow.append({"type": "load", "cart": cart.id, "deal": deal["id"], "optional": true})
			ticks_left -= load_ticks
		return ticks_left
	var round_ticks := roundi(Vector2(spot).distance_to(Vector2(place_tile)) * 2.2 * ticks_per_tile) + ROUND_OVERHEAD_TICKS
	var carry_kg := maxf(p.carry_capacity_kg(world.content) - p.carried_kg(world.content) - 1.0, d.weight_kg(1))
	var loads := ceili(d.weight_kg(int(deal["qty"]) - int(deal["collected"])) / carry_kg)
	for i in loads:
		if ticks_left < round_ticks:
			break
		var into_cart := JobScripts.drop("cart:%d" % cart.id, str(deal["item"]), 0)
		into_cart["owner"] = deal["buyer"]
		into_cart["optional"] = true
		follow.append(JobScripts.go(place_tile))
		follow.append({"type": "collect", "deal": deal["id"], "optional": true})
		follow.append(JobScripts.go(spot))
		follow.append(into_cart)
		ticks_left -= round_ticks
	return ticks_left
