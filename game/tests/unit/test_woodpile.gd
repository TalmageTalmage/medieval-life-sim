extends TestCase
## The woodward's woodpiles (GDD §24.1, D45; step 14d): firewood stacked by the hamlet's stop
## rides the cart to his woodpile in Hale Market, on a freight tab, and is sold on the town's
## board from there; the takings ride back, less the freight.

const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
const TOWN := "hale_market"

var w: WorldState
var h: Dictionary
var people: Dictionary
var ww: Household
var cart: Cart


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)
	ww = h["woodward"]
	cart = w.carts.values()[0]


func _pile(settlement: String) -> Inventory:
	return Woodpiles.pile_in(w, ww, settlement).pile


## The cart standing at a settlement's stop.
func _cart_at(settlement: String) -> void:
	cart.at = settlement
	cart.tile = cart.stops[settlement]
	cart.path = []
	cart.heading = ""


## A board's firewood price, as it stands and as the woodward last heard it.
func _town_price(price: float) -> void:
	var board: Dictionary = w.market.boards[TOWN]
	(board["reference"] as Dictionary)["firewood"] = price
	for entry: Dictionary in board["history"]:
		entry["reference"]["firewood"] = price


## A finished day on a board on which `qty` of firewood was bid for.
func _demand(settlement: String, qty: int) -> void:
	var history: Array = w.market.boards[settlement]["history"]
	var today: Dictionary = history.back()
	history.insert(history.size() - 1, {"day": int(today["day"]) - 1, "reference": today["reference"].duplicate(),
		"traded": {}, "value": {}, "demand": {"firewood": qty}})


func _run(p: Pawn, actions: Array, limit: int = 8000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func test_a_woodpile_by_each_stop() -> void:
	_village()
	for settlement in ["hamlet", TOWN]:
		var s := Woodpiles.pile_in(w, ww, settlement)
		assert_true(s != null, "a woodpile in %s" % settlement)
		assert_eq(s.household_id, ww.id)
		check(Vector2(s.tile).distance_to(Vector2(cart.stops[settlement])) <= Market.CART_REACH_TILES, "by the stop")
		assert_eq(w.settlement_of_inventory(s.pile), settlement, "counted where it stands")
	assert_eq(Woodpiles.away(w, ww), TOWN)
	assert_eq(Woodpiles.away(w, h["smith"]), "", "only the woodward has woodpiles")


## Sent only when the town's price beats the hamlet's by more than the freight (0.25f a bundle),
## for 2 days of the town's bids, at most a cartload, out of what he has to spare.
func test_firewood_is_sent_when_the_town_pays() -> void:
	_village()
	_demand(TOWN, 20)
	w.create_items(ww.stores, "firewood", 100, ww.owner_key(), "test")
	_town_price(w.price_of("firewood", "hamlet") + 0.2)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["ship"]), 0, "0.2f over the hamlet's price doesn't cover the freight")
	_town_price(w.price_of("firewood", "hamlet") + 0.5)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["ship"]), 40, "2 days of the town's bids")
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.3
	_town_price(0.9)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["ship"]), 0, "firewood dear in the hamlet: its buyers first")
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.25
	_demand(TOWN, 200)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	check(int(ww.plan["ship"]) <= Woodpiles.CARTLOAD, "at most a cartload: %d" % ww.plan["ship"])
	var spare := HouseholdPlanner.trade_stock(w, ww, "firewood") - HouseholdPlanner.own_use(ww.plan, "firewood") - 10
	check(int(ww.plan["ship"]) <= spare, "no more than it can spare (%d)" % spare)
	var offered := 0
	for o: Dictionary in ww.plan["orders"]["sell"]:
		if o["item"] == "firewood":
			offered += int(o["qty"])
	check(offered + int(ww.plan["ship"]) <= HouseholdPlanner.trade_stock(w, ww, "firewood"), "what's sent isn't offered at home")


## D62: when the town pays more than twice the hamlet's price, the woodward hires a carrier on the
## labour board, who takes firewood from his stock at home to his town woodpile, load by load, for
## 2 days of the town's bids beyond what the cart takes (it keeps its freight), and is paid at 17:00.
func test_a_carrier_takes_firewood_to_town() -> void:
	_village()
	_demand(TOWN, 60)
	var key := ww.owner_key()
	w.create_items(ww.stores, "firewood", 200, key, "test")
	w.create_items(ww.stores, "coin", 200, key, "test")
	var here := w.price_of("firewood", "hamlet")
	_town_price(here * 2.0)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 0, "twice the hamlet's price isn't enough")
	_town_price(here * 3.0)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["ship"]), Woodpiles.CARTLOAD, "a cartload for the cart")
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 60, "2 days of the town's bids, less the cartload")
	var carry := {}
	for req: Dictionary in Labour.requests(w, ww):
		if req["task"] == "carry":
			carry = req
	assert_false(carry.is_empty(), "the woodward asks for a carrier")
	check(int(carry["max_wage_f"]) >= 1, "bidding a wage: %df" % int(carry.get("max_wage_f", 0)))
	# The woodward stacks the cart's load by the stop first (a carrier walks to town and back).
	assert_eq(w.move_items(ww.stores, _pile("hamlet"), "firewood", Woodpiles.CARTLOAD, key), Woodpiles.CARTLOAD)
	var worker: Pawn = people["shop"][1]
	Labour._hire(w, ww, worker, "carry", 3)
	var hire := Labour.hire_of(w, worker)
	var offer := MarketJobs.HiredWork.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "a load to carry")
	assert_eq(_run(worker, offer["actions"], 30000), "")
	assert_eq(_pile("hamlet").count("firewood", key), Woodpiles.CARTLOAD, "nothing taken from the cart's woodpile")
	var load := _pile(TOWN).count("firewood", key)
	check(load > 0 and load <= floori(worker.carry_capacity_kg(w.content) / 5.0), "a load on the town's woodpile: %d" % load)
	assert_eq(worker.inventory.count("firewood"), 0)
	assert_true(bool(hire["worked"]), "a load set down is the day's work")
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 60 - load, "the rest still to carry")
	var shop_coin := Market.coin_held(w, (h["shop"] as Household).owner_key())
	w.clock.tick = 17 * SimClock.TICKS_PER_HOUR + 10
	var pay := MarketJobs.Wages.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(pay.is_empty(), "paid after 17:00")
	assert_eq(_run(worker, pay["actions"], 30000), "")
	assert_eq(Market.coin_held(w, (h["shop"] as Household).owner_key()), shop_coin + 3)
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.3
	_town_price(0.9)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 0, "firewood dear in the hamlet: its buyers first")
	assert_eq(w.ledger_problems.size(), 0)


## The review of PR 10 (#1): once the cart's load is stacked on the hamlet's woodpile it counts as
## under way, not again as a load still to stack, so the carriers keep their work.
func test_the_carriers_load_once_the_cart_load_is_stacked() -> void:
	_village()
	_demand(TOWN, 60)
	var key := ww.owner_key()
	w.create_items(ww.stores, "firewood", 200, key, "test")
	w.create_items(ww.stores, "coin", 200, key, "test")
	_town_price(w.price_of("firewood", "hamlet") * 3.0)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["ship"]), Woodpiles.CARTLOAD, "a cartload for the cart")
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 60, "2 days of the town's bids, less the cartload")
	assert_eq(w.move_items(ww.stores, _pile("hamlet"), "firewood", Woodpiles.CARTLOAD, key), Woodpiles.CARTLOAD)
	assert_eq(Woodpiles.to_ship(w, ww, ww.plan), 0, "the cart's load is stacked")
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 60, "still 2 days of bids less the cartload to carry")
	assert_eq(w.move_items(ww.stores, _pile("hamlet"), "firewood", 20, key), 20)
	assert_eq(Woodpiles.to_carry(w, ww, ww.plan), 40, "less what's stacked beyond the cartload")
	assert_eq(w.ledger_problems.size(), 0)


func test_the_woodward_stacks_it_by_the_stop() -> void:
	_village()
	_demand(TOWN, 20)
	_town_price(0.9)
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	var cutter: Pawn = people["woodward"][0]
	var ctx := AIContext.new(w, cutter, w.clock.tick, {}, {})
	var offer := TradeJobs.Woodward.new().offer(ctx)
	assert_eq(str(offer.get("tag", "")), "ww:%d:ship" % ww.id)
	assert_eq(_run(cutter, offer["actions"]), "")
	check(_pile("hamlet").count("firewood", ww.owner_key()) > 0, "firewood on the hamlet's woodpile")
	assert_eq(w.ledger_problems.size(), 0)


## The carter loads it as the cart leaves for town (a tab of 1f per 20 kg), and sets it down on
## the town's woodpile when he gets there; nothing more past a tab of 20f.
func test_the_cart_carries_it_on_a_tab() -> void:
	_village()
	var key := ww.owner_key()
	w.create_items(_pile("hamlet"), "firewood", 24, key, "test")
	_cart_at("hamlet")
	CartSystem.depart(w, cart, TOWN, 10.0)
	assert_eq(cart.inventory.count("firewood", key), 20, "aboard, in whole lots")
	assert_eq(_pile("hamlet").count("firewood", key), 4, "the odd bundles wait")
	assert_eq(int(cart.freight_owed[key]), 5, "100 kg: 5f on the tab")
	_cart_at(TOWN)
	Woodpiles.unload_cart(w, cart)
	assert_eq(_pile(TOWN).count("firewood", key), 20, "set down on the town's woodpile")
	assert_eq(cart.inventory.count("firewood", key), 0)
	cart.freight_owed[key] = Woodpiles.MAX_TAB_F + 1
	w.create_items(_pile("hamlet"), "firewood", 10, key, "test")
	_cart_at("hamlet")
	CartSystem.depart(w, cart, TOWN, 16.5)
	assert_eq(cart.inventory.count("firewood", key), 0, "owes too much: not loaded")
	assert_eq(w.ledger_problems.size(), 0)


## Offered on the town's board from the woodpile; the buyer pays there and collects there.
func test_sold_in_town_from_the_woodpile() -> void:
	_village()
	var key := ww.owner_key()
	var town_pile := Woodpiles.pile_in(w, ww, TOWN)
	w.create_items(town_pile.pile, "firewood", 20, key, "test")
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	var away: Array = ww.plan["orders"]["sell_away"]
	assert_eq(away.size(), 1)
	assert_eq(str(away[0]["settlement"]), TOWN)
	assert_eq(str(away[0]["place"]), "station:%d" % town_pile.id)
	var least := (HouseholdPlanner.unit_cost(w, ww, "firewood") + Woodpiles.freight_per_unit(w)) * HouseholdPlanner.COST_MARKUP
	check(float(away[0]["price"]) >= least - 0.0001, "never below its cost and the freight: %.3f" % float(away[0]["price"]))
	HouseholdPlanner.post_orders(w, ww)
	assert_eq(w.market.open_qty(TOWN, key, "firewood", "ask"), 20, "on the town's board")
	var smith: Household = h["smith"]
	var bid_id := w.market.post(w, TOWN, "bid", smith.owner_key(), "firewood", 10, 2.0)
	w.market.match_item(w, TOWN, "firewood", bid_id)
	var deal: Dictionary = w.market.deals_for(smith.owner_key())[0]
	assert_eq(str(deal["pay_place"]), "station:%d" % town_pile.id, "paid at the woodpile, not in the hamlet")
	var buyer: Pawn = people["smith"][0]
	w.create_items(buyer.inventory, "coin", int(deal["total_f"]), smith.owner_key(), "test")
	buyer.tile = town_pile.tile
	assert_eq(w.market.pay(w, buyer, int(deal["id"])), "")
	assert_eq(town_pile.pile.count("coin", key), int(deal["total_f"]), "the takings on the woodpile")
	assert_eq(w.ledger_problems.size(), 0)


## Leaving town, the carter takes his freight out of the takings and the rest rides home; the
## household brings them in from the hamlet's woodpile, with the news of the town's board.
func test_the_takings_come_home_less_the_freight() -> void:
	_village()
	var key := ww.owner_key()
	var carter_key := cart.owner_key()
	w.create_items(_pile(TOWN), "coin", 12, key, "test")
	cart.freight_owed[key] = 5
	var carter_coin := cart.inventory.count("coin", carter_key)
	_cart_at(TOWN)
	CartSystem.depart(w, cart, "hamlet", 7.0)
	assert_eq(cart.inventory.count("coin", carter_key), carter_coin + 5, "the carter's freight")
	assert_false(cart.freight_owed.has(key), "the tab is paid")
	assert_eq(cart.inventory.count("coin", key), 7, "the rest aboard")
	ww.known_boards[TOWN] = {"day": -5, "offered": null}
	_cart_at("hamlet")
	Woodpiles.unload_cart(w, cart, TOWN)  # a run from town
	assert_eq(_pile("hamlet").count("coin", key), 7, "set down on the hamlet's woodpile")
	assert_eq(int(ww.known_boards[TOWN]["day"]), w.clock.day_index(), "and the news of the town's board")
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	var cutter: Pawn = people["woodward"][0]
	var before := ww.stores.count("coin", key)
	var offer := TradeJobs.Woodward.new().offer(AIContext.new(w, cutter, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "ww:%d:takings" % ww.id)
	assert_eq(_run(cutter, offer["actions"]), "")
	assert_eq(ww.stores.count("coin", key), before + 7, "home")
	assert_eq(w.ledger_problems.size(), 0)


func test_the_tab_survives_a_save() -> void:
	_village()
	cart.freight_owed[ww.owner_key()] = 9
	var loaded := WorldState.from_save_state(w.get_save_state())
	var again: Cart = loaded.carts.values()[0]
	assert_eq(int(again.freight_owed[ww.owner_key()]), 9)


## The arrival hook: the cart driven along the road sets the firewood down on the town's woodpile
## when it gets there (CartSystem._advance), and loads even when it leaves from a seller's door.
func test_the_cart_on_the_road_loads_and_sets_down() -> void:
	_village()
	var key := ww.owner_key()
	w.create_items(_pile("hamlet"), "firewood", 20, key, "test")
	_cart_at("hamlet")
	cart.tile = h["h_farmer"].home_tile + Vector2i(0, 3)  # left from a seller's door, away from the stop
	CartSystem.depart(w, cart, TOWN, 10.0)
	assert_eq(cart.inventory.count("firewood", key), 20, "loaded as he left")
	assert_eq(cart.came_from, "hamlet")
	for i in 40000:
		w.step()
		if cart.at != "":
			break
	assert_eq(cart.at, TOWN, "arrived")
	assert_eq(_pile(TOWN).count("firewood", key), 20, "set down on the town's woodpile")
	assert_eq(cart.came_from, "", "the run is over")
	assert_eq(w.ledger_problems.size(), 0)


## Takings short of the tab: the carter keeps them all, and the rest stays owed.
func test_takings_short_of_the_tab() -> void:
	_village()
	var key := ww.owner_key()
	w.create_items(_pile(TOWN), "coin", 4, key, "test")
	cart.freight_owed[key] = 10
	_cart_at(TOWN)
	CartSystem.depart(w, cart, "hamlet", 7.0)
	assert_eq(int(cart.freight_owed[key]), 6, "6f still owed")
	assert_eq(cart.inventory.count("coin", key), 0, "nothing left to bring home")
	assert_eq(_pile(TOWN).count("coin", key), 0)


## News of the town's board comes only with a run from town, not after a drive within the hamlet.
func test_news_only_from_the_other_stop() -> void:
	_village()
	ww.known_boards[TOWN] = {"day": -5, "offered": null}
	_cart_at("hamlet")
	Woodpiles.unload_cart(w, cart, "")
	assert_eq(int(ww.known_boards[TOWN]["day"]), -5, "a drive within the hamlet brings no news")
	Woodpiles.unload_cart(w, cart, TOWN)
	assert_eq(int(ww.known_boards[TOWN]["day"]), w.clock.day_index(), "a run from town does")


## What waits on the hamlet's woodpile is still offered on the hamlet's board (its buyers first).
func test_the_hamlet_woodpile_is_offered_at_home() -> void:
	_village()
	var key := ww.owner_key()
	var stack := Woodpiles.pile_in(w, ww, "hamlet")
	w.create_items(stack.pile, "firewood", 30, key, "test")
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	var there := 0
	for o: Dictionary in ww.plan["orders"]["sell"]:
		if o["item"] == "firewood" and str(o["place"]) == "station:%d" % stack.id:
			there += int(o["qty"])
	check(there > 0, "asked for on the hamlet's board from the woodpile: %d" % there)
	for o: Dictionary in ww.plan["orders"]["sell"]:
		check(str(o["place"]) != "station:%d" % Woodpiles.pile_in(w, ww, TOWN).id, "not the town's woodpile")

