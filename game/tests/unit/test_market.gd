extends TestCase
## The bulk boards (GDD §11, §34): matching, deals, paying and collecting,
## reference prices, and the planner's orders and trips.

const Village := preload("res://tests/support/village.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
const KG := 1000


## The small test world with a board at the hamlet. Tiller (household 1) has 100f,
## Wood (household 2) 40 firewood and 30 kg of grain.
func _world() -> WorldState:
	var w := Village.build()
	var cross := w.add_station("market_cross", Vector2i(10, 10), Ownership.commons("hamlet"))
	w.market.add_board(w, "hamlet", cross.id)
	var tiller: Household = w.households[1]
	var wood: Household = w.households[2]
	w.create_items(tiller.stores, "coin", 100, tiller.owner_key(), "test")
	w.create_items(wood.stores, "firewood", 40, wood.owner_key(), "test")
	w.create_items(wood.stores, "grain", 30 * KG, wood.owner_key(), "test")
	return w


func _factor(w: WorldState, seller: int, buyer: int) -> float:
	return OpinionSystem.price_factor(w, Market.head(w, Ownership.household(seller)), Market.head(w, Ownership.household(buyer)))


func test_a_bid_meets_an_ask_at_the_midpoint() -> void:
	var w := _world()
	var m := w.market
	var tiller := Ownership.household(1)
	var wood := Ownership.household(2)
	m.post(w, "hamlet", "ask", wood, "firewood", 20, 0.30, "home:2")
	m.post(w, "hamlet", "bid", tiller, "firewood", 10, 0.40)
	assert_eq(m.match_board(w, "hamlet"), 1)
	var deal: Dictionary = m.deals_for(tiller)[0]
	assert_eq(int(deal["qty"]), 10)
	assert_eq(int(deal["total_f"]), roundi(10 * (0.40 + 0.30 * _factor(w, 2, 1)) / 2.0), "the midpoint, after the neighbour's discount")
	var stores: Inventory = w.households[2].stores
	assert_eq(stores.count("firewood", tiller), 10, "the goods are the buyer's...")
	assert_eq(stores.count("firewood", wood), 30, "...but still at the seller's")
	assert_eq(m.open_qty("hamlet", wood, "firewood", "ask"), 10, "the rest of the ask stands")
	assert_eq(m.open_qty("hamlet", tiller, "firewood", "bid"), 0)
	assert_eq(m.committed_coin(tiller), int(deal["total_f"]), "the coin is promised until paid")
	assert_eq((w.households[2] as Household).sold_since("firewood", 0), 10, "the seller notes what it sold")


func test_best_prices_then_earliest_orders_go_first() -> void:
	var w := _world()
	var m := w.market
	var tiller := Ownership.household(1)
	var smith := Ownership.household(3)
	w.create_items(w.households[3].stores, "coin", 100, smith, "test")
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.30, "home:2")
	m.post(w, "hamlet", "bid", tiller, "firewood", 10, 0.35)
	m.post(w, "hamlet", "bid", smith, "firewood", 10, 0.50)
	m.match_board(w, "hamlet")
	assert_eq(m.deals_for(smith).size(), 1, "the higher bid buys")
	assert_eq(m.deals_for(tiller).size(), 0)


func test_whole_lots_only_and_never_with_yourself() -> void:
	var w := _world()
	var m := w.market
	var wood := Ownership.household(2)
	m.post(w, "hamlet", "ask", wood, "firewood", 10, 0.30, "home:2")
	m.post(w, "hamlet", "bid", wood, "firewood", 10, 0.50)
	assert_eq(m.match_board(w, "hamlet"), 0, "no trading with yourself")
	var w2 := _world()
	w2.market.post(w2, "hamlet", "ask", wood, "grain", 25 * KG, 0.001, "home:2")
	w2.market.post(w2, "hamlet", "bid", Ownership.household(1), "grain", 30 * KG, 0.002)
	w2.market.match_board(w2, "hamlet")
	assert_eq(int(w2.market.deals_for(Ownership.household(1))[0]["qty"]), 20 * KG, "two whole 10 kg lots")


func test_buyers_spend_only_coin_they_have() -> void:
	var w := _world()
	var m := w.market
	var tiller := Ownership.household(1)
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 40, 4.0, "home:2")
	m.post(w, "hamlet", "bid", tiller, "firewood", 40, 5.0)
	m.match_board(w, "hamlet")
	var deal: Dictionary = m.deals_for(tiller)[0]
	assert_eq(int(deal["qty"]), 20, "at about 4.5f a bundle, 100f buys two lots of 10")
	assert_true(m.free_coin(w, tiller) < 45, "and the rest is not enough for another")


func test_a_seller_wont_trade_with_someone_they_despise() -> void:
	var w := _world()
	var dena: Pawn = w.people[5]
	var alice: Pawn = w.people[1]
	OpinionSystem.change(w, dena, alice, -60)
	w.market.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.30, "home:2")
	w.market.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 1.0)
	assert_eq(w.market.match_board(w, "hamlet"), 0)


func test_reference_prices_follow_trades_bids_and_asks() -> void:
	var w := _world()
	var m := w.market
	var base := 0.25
	# A trade at 0.35: 70% of 0.25 + 30% of 0.35 = 0.28.
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.30, "home:2")
	m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 0.40)
	m.match_board(w, "hamlet")
	var traded_at := float(m.boards["hamlet"]["history"].back()["value"]["firewood"]) / 10.0
	_next_dawn(w)
	assert_near(m.ref_price("hamlet", "firewood"), 0.7 * base + 0.3 * traded_at, 0.0001)
	# Only buyers, bidding far above: up by at most 25% a day.
	var before := m.ref_price("hamlet", "firewood")
	m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 2.0)
	_next_dawn(w)
	assert_near(m.ref_price("hamlet", "firewood"), before * 1.25, 0.0001)
	assert_eq(m.orders("hamlet").size(), 0, "orders come down at dawn")
	for i in 20:
		m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 50.0)
		_next_dawn(w)
	assert_near(m.ref_price("hamlet", "firewood"), base * 4.0, 0.0001, "never above 4x base")
	# Only sellers, below: down. Nothing posted: it holds.
	before = m.ref_price("hamlet", "firewood")
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.5, "home:2")
	_next_dawn(w)
	assert_true(m.ref_price("hamlet", "firewood") < before)
	before = m.ref_price("hamlet", "firewood")
	_next_dawn(w)
	assert_near(m.ref_price("hamlet", "firewood"), before, 0.0001, "holds with nothing posted")
	assert_near(m.ref_price("hamlet", "grain"), 0.0012, 0.000001, "untraded goods stay at base")



## The lord's assize (D44): grain never sells below 0.6x base (0.72f a kg), not even to a friend.
func test_the_assize_keeps_grain_above_its_floor() -> void:
	var w := _world()
	var m := w.market
	var tiller := Ownership.household(1)
	var wood := Ownership.household(2)
	assert_near(m.price_floor("grain") * KG, 0.72, 0.0001, "0.6x base")
	assert_near(m.price_floor("firewood"), 0.25 * 0.25, 0.0001, "others 0.25x base")
	OpinionSystem.change(w, w.people[5], w.people[1], 60)  # a friend's discount
	m.post(w, "hamlet", "ask", wood, "grain", 20 * KG, 0.0003, "home:2")
	assert_near(float(m.orders("hamlet")[0]["price"]) * KG, 0.72, 0.0001, "the ask is raised to the floor")
	m.post(w, "hamlet", "bid", tiller, "grain", 10 * KG, 0.0005)
	assert_eq(m.match_board(w, "hamlet"), 0, "a bid below the floor isn't filled")
	m.cancel("hamlet", tiller)
	m.post(w, "hamlet", "bid", tiller, "grain", 10 * KG, 0.00072)
	assert_eq(m.match_board(w, "hamlet"), 1, "at the floor it is, friend or not")
	assert_eq(int(m.deals_for(tiller)[0]["total_f"]), roundi(10 * 0.72))
	# Asks at the floor and bids far below: the midpoint pulls the reference down to the floor, no further.
	for i in 20:
		m.post(w, "hamlet", "ask", wood, "grain", 10 * KG, 0.0001, "home:2")
		m.post(w, "hamlet", "bid", tiller, "grain", 10 * KG, 0.0001)
		m.post(w, "hamlet", "ask", wood, "firewood", 10, 0.01, "home:2")
		m.post(w, "hamlet", "bid", tiller, "firewood", 10, 0.01)
		_next_dawn(w)
	assert_near(m.ref_price("hamlet", "grain") * KG, 0.72, 0.0001, "the reference stays at the floor")
	assert_near(m.ref_price("hamlet", "firewood"), 0.25 * 0.25, 0.0001, "firewood's floor is 0.25x base")


func test_unpaid_deals_lapse_and_the_goods_go_back() -> void:
	var w := _world()
	var m := w.market
	var tiller := Ownership.household(1)
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.30, "home:2")
	m.post(w, "hamlet", "bid", tiller, "firewood", 10, 0.40)
	m.match_board(w, "hamlet")
	for i in Market.DEAL_DAYS - 1:
		_next_dawn(w)
	assert_eq(m.deals.size(), 1, "still open after 3 days")
	_next_dawn(w)
	assert_eq(m.deals.size(), 0, "lapsed on the 4th")
	assert_eq(w.households[2].stores.count("firewood", Ownership.household(2)), 40, "the firewood is the seller's again")
	assert_eq(m.lapsed, 1)


func test_paying_and_collecting_in_the_village() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	var woodward: Household = h["woodward"]
	var farmer: Household = h["h_farmer"]
	w.market.cancel("hamlet", farmer.owner_key())
	w.market.cancel("hamlet", woodward.owner_key())
	var coin_before := woodward.stores.count("coin", woodward.owner_key())
	w.market.post(w, "hamlet", "ask", woodward.owner_key(), "firewood", 10, 0.3, "home:%d" % woodward.id)
	w.market.post(w, "hamlet", "bid", farmer.owner_key(), "firewood", 10, 0.3)
	w.market.match_board(w, "hamlet")
	var deal: Dictionary = w.market.deals_for(farmer.owner_key())[0]
	var robert: Pawn = people["h_farmer"][0]
	robert.ai_enabled = false
	JobSystem.abort(w, robert)
	var offer := MarketJobs.Collect.new().offer(AIContext.new(w, robert, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "someone goes to collect")
	robert.actions = offer["actions"]
	var firewood_before := farmer.stores.count("firewood", farmer.owner_key())
	for i in 4000:
		w.step()
		if robert.actions.is_empty():
			break
	assert_eq(robert.last_failure, "", "no failures")
	assert_true(robert.actions.is_empty(), "done")
	check(woodward.stores.count("coin", woodward.owner_key()) >= coin_before + int(deal["total_f"]), "paid at the woodward's")
	var waiting := woodward.stores.count("firewood", farmer.owner_key())
	check(waiting > 0 and waiting < 10, "carried what fitted (%d left to fetch)" % waiting)
	check(farmer.stores.count("firewood", farmer.owner_key()) >= firewood_before + (10 - waiting) - 3,
		"and put it in the stores (less what the hearth burned)")
	assert_true(w.market.deals.has(deal["id"]) and w.market.deals[deal["id"]]["paid"], "the rest is paid for and waits")
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


func test_the_village_posts_its_orders_on_day_one() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var farmer: Household = h["h_farmer"]
	var grain_offered := w.market.open_qty("hamlet", farmer.owner_key(), "grain", "ask")
	var grain_sold := int(w.market.incoming(Ownership.household((h["h_baker"] as Household).id)).get("grain", 0))
	check(grain_offered + grain_sold >= 40 * KG, "the hamlet farmer offers its spare grain (%d g)" % (grain_offered + grain_sold))
	var woodward: Household = h["woodward"]
	var firewood := w.market.open_qty("hamlet", woodward.owner_key(), "firewood", "ask")
	for deal in w.market.deals.values():
		if deal["seller"] == woodward.owner_key() and deal["item"] == "firewood":
			firewood += int(deal["qty"])
	check(firewood >= 10, "the woodward offers firewood")


func test_an_urgent_need_sends_someone_to_the_other_board() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	var smith: Household = h["smith"]
	for s in smith.stores.take("firewood", 100, w.ids):
		w.ledger.consumed("firewood", s.quantity, "test")
	JobScripts.household_station(w, smith.id, "hearth").fuel_hours = 0.0
	HouseholdPlanner.plan_all(w)
	var trip: Dictionary = smith.plan.get("trip", {})
	assert_false(trip.is_empty(), "the town board has no firewood: go to the hamlet's")
	assert_eq(trip.get("to", ""), "hamlet")
	w.hires.clear()  # one of its own goes (a hand making the trip: test_labour.gd)
	var edmund: Pawn = people["smith"][0]
	edmund.ai_enabled = false
	JobSystem.abort(w, edmund)
	var offer := MarketJobs.Trip.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	edmund.actions = offer["actions"]
	for i in 6000:
		w.step()
		if edmund.actions.is_empty():
			break
	assert_eq(edmund.last_failure, "", "no failures")
	assert_eq(int(smith.known_boards["hamlet"]["day"]), w.clock.day_index(), "saw the hamlet's board today")
	check(smith.stores.count("firewood", smith.owner_key()) > 0, "brought firewood home")
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


## D57: in summer and autumn, firewood toward winter that the household's own board didn't fill
## is sought at the other board when it's cheaper there with the walk, at any urgency; in
## spring, only an urgent need sends anyone.
func test_winter_fuel_is_laid_in_at_the_other_board() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var smith: Household = h["smith"]
	var key := smith.owner_key()
	for s in smith.stores.take("firewood", 1000, w.ids):
		w.ledger.consumed("firewood", s.quantity, "test")
	w.create_items(smith.stores, "firewood", 7, key, "test")  # nearly 3 days: short, not urgent
	JobScripts.household_station(w, smith.id, "hearth").fuel_hours = 0.0
	(w.market.boards["hale_market"]["reference"] as Dictionary)["firewood"] = 0.5  # dear in town
	var spring := w.clock.day_index()
	smith.known_boards["hamlet"] = {"day": spring, "offered": {"firewood": true}}
	HouseholdPlanner.plan_all(w)
	check(float(smith.plan["fuel"]["urgency"]) < HouseholdPlanner.TRIP_URGENCY, "not urgent: %.2f" % float(smith.plan["fuel"]["urgency"]))
	check(w.market.open_qty("hale_market", key, "firewood", "bid") > 0, "a bid left open in town")
	assert_true(smith.plan.get("trip", {}).is_empty(), "spring: no trip for fuel that isn't urgent")
	w.clock.tick = (2 * SimClock.DAYS_PER_SEASON - 1) * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR  # summer's last day
	assert_eq(w.clock.season(), SimClock.Season.SUMMER)
	smith.known_boards["hamlet"] = {"day": w.clock.day_index(), "offered": {"firewood": true}}
	(w.market.boards["hale_market"]["reference"] as Dictionary)["firewood"] = 0.5
	HouseholdPlanner.plan_all(w)
	check(float(smith.plan["fuel"]["urgency"]) < HouseholdPlanner.TRIP_URGENCY, "still not urgent")
	var trip: Dictionary = smith.plan.get("trip", {})
	assert_false(trip.is_empty(), "summer: winter's fuel from the hamlet, cheaper there with the walk")
	assert_eq(trip.get("to", ""), "hamlet")
	assert_eq(str(trip["buy"][0]["item"]), "firewood")
	smith.known_boards["hamlet"] = {"day": w.clock.day_index(), "offered": {}}  # seen with none for sale
	HouseholdPlanner.plan_all(w)
	assert_true(smith.plan.get("trip", {}).is_empty(), "not to a board seen without firewood")


func test_a_household_short_of_coin_bids_what_it_has() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var reeve: Household = h["reeve"]
	var buy := []
	HouseholdPlanner._bid(w, reeve, buy, "grain", 10 * KG, 2.5, 10.0)
	assert_eq(buy.size(), 1, "10f for a 10 kg lot: 1f a kilo")
	assert_near(float(buy[0]["price"]) * KG, 1.0, 0.0001)
	buy.clear()
	HouseholdPlanner._bid(w, reeve, buy, "grain", 10 * KG, 2.5, 5.0)
	assert_eq(buy.size(), 0, "0.5f a kilo is too low to offer")
	HouseholdPlanner._bid(w, reeve, buy, "grain", 10 * KG, 0.5, 100.0)
	assert_near(float(buy[0]["price"]) * KG, 0.72, 0.0001, "never bids below the assize (D44): it wouldn't be filled")


func test_sale_targets_follow_demand() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var woodward: Household = h["woodward"]
	var history: Array = w.market.boards["hamlet"]["history"]
	for day in range(1, 4):
		var entry := Market._history_entry(day, w.market.boards["hamlet"]["reference"])
		entry["demand"] = {"firewood": 10}
		history.append(entry)
	history.append(Market._history_entry(4, w.market.boards["hamlet"]["reference"]))
	woodward.known_boards["hale_market"] = {}
	assert_eq(HouseholdPlanner._sale_target(w, woodward, "firewood", 80), 80, "buyers about: fill the stock space")
	assert_eq(HouseholdPlanner._sale_target(w, woodward, "plank", 20), 5, "nobody wants planks: keep a lot")


func _next_dawn(w: WorldState) -> void:
	w.clock.tick = (w.clock.day_index() + 1) * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR
	w.market.dawn(w)
