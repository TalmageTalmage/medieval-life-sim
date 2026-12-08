extends TestCase
## Hired labour (GDD §34, D33; step 11a): the labour board at dawn, who asks for hands and who
## offers them, the one wage, a hired day's work done for the employer, and the pay.

const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


## The hamlet farm's wheat is ripe today, all of it.
func _ripe(farm: Household) -> void:
	var grow := int(w.content.plant("wheat").grow_days)
	for tile in farm.field_tiles:
		w.crops[tile] = {"plant": "wheat", "sown_day": w.clock.day_index() - grow, "owner": farm.owner_key()}


func _strip_coin(household: Household) -> void:
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for inv in inventories:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "coin" and stack.owner == household.owner_key():
				w.destroy_items(inv, stack, stack.quantity, "test")


func _run(p: Pawn, actions: Array, limit: int = 4000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func _bid(household: int, price: int) -> Dictionary:
	return {"household": household, "price": price}


func _ask(pawn: int, price: int) -> Dictionary:
	return {"pawn": pawn, "price": price}


func test_one_wage_for_the_day() -> void:
	# Workers left over: the lowest wage that clears, the last hired worker's ask (they compete).
	assert_eq(Labour.wage_for([_bid(1, 20), _bid(2, 12)], [_ask(1, 2), _ask(2, 3), _ask(3, 5)], 2), 3)
	# Employers left wanting: the highest (they compete for the hands).
	assert_eq(Labour.wage_for([_bid(1, 20), _bid(2, 12), _bid(3, 9)], [_ask(1, 2), _ask(2, 3)], 2), 12)
	# Neither: halfway between the last pair matched.
	assert_eq(Labour.wage_for([_bid(1, 20)], [_ask(1, 4)], 1), 12)


func test_a_farm_short_of_hands_asks_for_them() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	assert_true(Labour.request(w, farm).is_empty(), "nothing ripe on day 1: no hands wanted")
	_ripe(farm)
	HouseholdPlanner.plan_all(w)
	var req := Labour.request(w, farm)
	assert_false(req.is_empty(), "300 tiles ripe for its adults to reap")
	check(int(req["hands"]) >= 1 and int(req["hands"]) <= Labour.MAX_HANDS, "1 or 2 hands: %d" % int(req["hands"]))
	var spare := float(w.market.free_coin(w, farm.owner_key())) - float(farm.plan["coin"]["savings_target"])
	check(int(req["max_wage_f"]) >= 1 and int(req["max_wage_f"]) * int(req["hands"]) <= spare + 0.001,
		"within the coin it can spare: %d each" % int(req["max_wage_f"]))
	assert_eq(Labour.offers(w, farm).size(), 0, "a farm wanting hands has none to spare")


func test_who_offers_their_work() -> void:
	_village()
	var smith: Household = h["smith"]
	_strip_coin(smith)
	HouseholdPlanner.plan_all(w)
	var offers := Labour.offers(w, smith)
	assert_eq(offers.size(), 2, "short of coin: all but one of the three")
	assert_false((offers.map(func(o: Dictionary) -> int: return int(o["pawn"])) as Array).has(int(smith.member_ids[0])),
		"the first stays to keep the household going")
	check(int(offers[0]["ask_f"]) >= 1, "at least a day's food")
	_strip_coin(h["inn"])
	_strip_coin(h["reeve"])
	HouseholdPlanner.plan_all(w)
	assert_eq(Labour.offers(w, h["inn"]).size(), 0, "the inn has its own to run")
	assert_eq(Labour.offers(w, h["reeve"]).size(), 0, "nor the lord's officers")
	var single: Household = h["hunter"]
	_strip_coin(single)
	HouseholdPlanner.plan_all(w)
	assert_eq(Labour.offers(w, single).size(), 1, "a household of one sends its one")


## The hamlet: the farm's wheat is ripe, the bakers have no coin. A hand is hired (a baker, or
## someone with little work of their own), reaps the farm's wheat for it (the sheaves are the
## farm's, no theft), and is paid after the day.
func test_a_hired_hand_reaps_for_the_farm_and_is_paid() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var bakers: Household = h["h_baker"]
	_ripe(farm)
	_strip_coin(bakers)
	for key in ["woodward", "hunter"]:  # only the bakers are short of coin and idle enough
		w.create_items((h[key] as Household).stores, "coin", 500, (h[key] as Household).owner_key(), "test")
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	var hires := w.hires.values()
	check(hires.size() >= 1 and hires.size() <= Labour.MAX_HANDS, "a hand or two: %d" % hires.size())
	var hire: Dictionary = hires[0]
	assert_eq(int(hire["employer"]), farm.id)
	var worker: Pawn = w.people[int(hire["worker"])]
	var theirs: Household = w.households[worker.household_id]
	assert_ne(theirs, farm)
	var their_coin := Market.coin_held(w, theirs.owner_key())
	var wage := int(hire["wage_f"])
	check(wage >= 1, "a wage: %df" % wage)
	assert_true(w.ownership.holds_right(w, worker, Ownership.RIGHT_HANDLE, Ownership.goods_of(farm.owner_key()), w.clock.day_index()),
		"the farm's rights for the day")
	w.clock.tick = 7 * SimClock.TICKS_PER_HOUR
	assert_true(Labour.at_work(w, worker))
	var offer := MarketJobs.HiredWork.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the farm's work")
	assert_eq(_run(worker, offer["actions"]), "")
	var floor_sheaves := 0
	for s in w.stations_of("threshing_floor"):
		floor_sheaves += s.pile.count("wheat_sheaf", farm.owner_key())
		assert_eq(s.pile.count("wheat_sheaf", theirs.owner_key()), 0, "none of the sheaves are the hand's")
	check(floor_sheaves > 0, "the sheaves on the floor are the farm's: %d" % floor_sheaves)
	var crimes := 0
	for e in w.events:
		if e["type"] == "crime":
			crimes += 1
	assert_eq(crimes, 0, "reaping for the farm isn't theft")
	assert_true(bool(hire["worked"]))
	var farm_coin := Market.coin_held(w, farm.owner_key())
	w.clock.tick = 17 * SimClock.TICKS_PER_HOUR + 10
	var pay := MarketJobs.Wages.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(pay.is_empty(), "after 17:00: paid")
	assert_eq(_run(worker, pay["actions"]), "")
	assert_true(bool(hire["paid"]))
	assert_eq(Market.coin_held(w, theirs.owner_key()), their_coin + wage, "the wage, the hand's household's now")
	assert_eq(Market.coin_held(w, farm.owner_key()), farm_coin - wage)
	assert_false(w.ownership.holds_right(w, worker, Ownership.RIGHT_HANDLE, Ownership.goods_of(farm.owner_key()), w.clock.day_index()),
		"the day's rights end")
	for stack in worker.inventory.stacks:
		assert_ne(stack.owner, farm.owner_key(), "the farm's sickle went back")
	assert_eq(w.ledger_problems.size(), 0)


func test_a_wage_the_employer_cant_pay_is_owed() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var bakers: Household = h["h_baker"]
	_ripe(farm)
	_strip_coin(bakers)
	for key in ["woodward", "hunter"]:
		w.create_items((h[key] as Household).stores, "coin", 500, (h[key] as Household).owner_key(), "test")
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	var hire: Dictionary = w.hires.values()[0]
	var worker: Pawn = w.people[int(hire["worker"])]
	hire["worked"] = true
	_strip_coin(farm)  # spent since dawn
	var owed_before := Credit.owed_f(w, farm)
	worker.tile = farm.home_tile
	assert_eq(Labour.pay(w, worker, int(hire["id"])), "")
	var debts := Credit.open_loans(w, farm.id)
	assert_eq(Credit.owed_f(w, farm) - owed_before, int(hire["wage_f"]), "the farm owes the wage")
	assert_eq(int(debts[debts.size() - 1]["lender"]), worker.household_id, "to the hand's household")
	assert_eq(int(debts[0]["amount_f"]), int(hire["wage_f"]))


func test_a_hand_doesnt_work_their_own_trade_that_day() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var bakers: Household = h["h_baker"]
	_ripe(farm)
	_strip_coin(bakers)
	for key in ["woodward", "hunter"]:
		w.create_items((h[key] as Household).stores, "coin", 500, (h[key] as Household).owner_key(), "test")
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	var worker: Pawn = w.people[int((w.hires.values()[0] as Dictionary)["worker"])]
	w.clock.tick = 9 * SimClock.TICKS_PER_HOUR
	for entry in w.ai.offers(w, worker, w.clock.tick):
		if AISystem.TRADE_KINDS.has(entry["kind"]):
			assert_eq(str(entry["why"]), "hired out today", str(entry["kind"]))
	var best := w.ai.choose(w, worker, w.clock.tick, {}, {})
	assert_false(AISystem.TRADE_KINDS.has(str(best.get("kind", ""))), "not their own trade")


func test_yesterdays_hires_are_settled_at_dawn() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var bakers: Household = h["h_baker"]
	_ripe(farm)
	_strip_coin(bakers)
	for key in ["woodward", "hunter"]:
		w.create_items((h[key] as Household).stores, "coin", 500, (h[key] as Household).owner_key(), "test")
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	var hire: Dictionary = w.hires.values()[0]
	hire["worked"] = true  # worked, never came for the pay
	var owed_before := Credit.owed_f(w, farm)
	var loaded := SaveManager.from_bytes(SaveManager.to_bytes(w))
	assert_eq((loaded["world"] as WorldState).compute_hash(), w.compute_hash(), "hires survive a save")
	w.clock.tick += SimClock.TICKS_PER_DAY
	for tile in farm.field_tiles:
		w.crops.erase(tile)  # all reaped
	HouseholdPlanner.plan_all(w)
	assert_false(w.hires.has(int(hire["id"])), "yesterday's hire is done with")
	check(Credit.owed_f(w, farm) - owed_before >= int(hire["wage_f"]), "and the wage owed")


## 11b: the woodward, short of firewood with a second axe, hires a hand, who fells and splits
## under the woodward's licence: the logs are the woodward's, and it isn't timber theft.
func test_the_woodwards_hand_fells_under_its_licence() -> void:
	_village()
	var wood: Household = h["woodward"]
	var key := wood.owner_key()
	for inv: Inventory in HouseholdPlanner._household_inventories(w, wood):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id in ["firewood", "log"]:
				w.destroy_items(inv, stack, stack.quantity, "test")
	for s in w.stations_of("chopping_block"):
		for stack: ItemStack in s.pile.stacks.duplicate():
			if stack.owner == key:
				w.destroy_items(s.pile, stack, stack.quantity, "test")
	w.create_items(wood.stores, "axe", 1, key, "test")  # an axe to spare
	w.create_items(wood.stores, "coin", 200, key, "test")
	_strip_coin(h["h_baker"])
	for k in ["hunter"]:
		w.create_items((h[k] as Household).stores, "coin", 500, (h[k] as Household).owner_key(), "test")
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	var hire: Dictionary = {}
	for x: Dictionary in w.hires.values():
		if int(x["employer"]) == wood.id:
			hire = x
	assert_false(hire.is_empty(), "the woodward takes on a hand")
	assert_eq(str(hire["task"]), "fell")
	var worker: Pawn = w.people[int(hire["worker"])]
	assert_true(w.ownership.holds_right(w, worker, "cutting_licence", "lords_forest", w.clock.day_index()),
		"the woodward's licence, for the day")
	w.clock.tick = 7 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.HiredWork.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the woodward's work")
	_run(worker, offer["actions"], 6000)  # an optional step (bark with no bark to drop) may note a failure
	assert_true(worker.actions.is_empty(), "the job done")
	var logs := 0
	for s in w.stations_of("chopping_block"):
		logs += s.pile.count("log", key)
	logs += worker.inventory.count("log", key)
	check(logs > 0 or wood.stores.count("firewood", key) > 0, "logs or firewood, the woodward's: %d logs" % logs)
	for e in w.events:
		assert_ne(str(e.get("type", "")), "crime", "felling for the woodward isn't timber theft")
	assert_eq(w.ledger_problems.size(), 0)


## 11b: a town household that planned a trip to the hamlet's board takes on a hand to make it.
## The hand buys there with the household's coin, and what they bring home is the household's.
func test_a_hand_makes_the_trip_for_the_household() -> void:
	_village()
	var smith: Household = h["smith"]
	var wood: Household = h["woodward"]
	var key := smith.owner_key()
	w.create_items(smith.stores, "coin", 300, key, "test")
	_strip_coin(h["shop"])  # the hand comes from the shop
	w.clock.tick = 5 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	for hire_id in w.hires.keys():
		w.hires.erase(hire_id)
	var day := w.clock.day_index()
	smith.known_boards["hamlet"] = {"day": day, "offered": {"firewood": true}}
	var there := w.market.ref_price("hamlet", "firewood")
	w.market.post(w, "hamlet", "ask", wood.owner_key(), "firewood", 10, there, "home:%d" % wood.id)
	smith.plan["trip"] = {"to": "hamlet", "buy": [{"item": "firewood", "qty": 10, "price": there * 3.0, "urgency": 0.8}], "done": false}
	Labour.clear(w)
	var hire: Dictionary = {}
	for x: Dictionary in w.hires.values():
		if int(x["employer"]) == smith.id:
			hire = x
	assert_false(hire.is_empty(), "the smith takes on a hand for the trip")
	assert_eq(str(hire["task"]), "haul")
	var worker: Pawn = w.people[int(hire["worker"])]
	assert_eq(worker.household_id, (h["shop"] as Household).id)
	var smiths: Pawn = people["smith"][0]
	var MarketJobsTrip := MarketJobs.Trip.new()
	assert_true(MarketJobsTrip.offer(AIContext.new(w, smiths, w.clock.tick, {}, {})).is_empty(), "none of the smith's own goes")
	w.clock.tick = 7 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.HiredWork.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the trip, for the smith")
	var before := smith.stores.count("firewood", key)
	assert_eq(_run(worker, offer["actions"], 12000), "")
	var brought := smith.stores.count("firewood", key) - before
	check(brought > 0, "firewood at the smith's, the smith's: %d" % brought)
	assert_eq(brought + int(w.market.incoming(key).get("firewood", 0)), 10, "what didn't fit waits for the smith to fetch")
	assert_eq(worker.inventory.count("firewood"), 0)
	assert_true(bool(smith.plan["trip"]["done"]))
	assert_true(bool(hire["worked"]), "the trip counts as the day's work")
	var shop: Household = h["shop"]
	var shop_coin := Market.coin_held(w, shop.owner_key())
	var smith_coin := Market.coin_held(w, key)
	var wage := int(hire["wage_f"])
	w.clock.tick = 17 * SimClock.TICKS_PER_HOUR + 10
	var pay := MarketJobs.Wages.new().offer(AIContext.new(w, worker, w.clock.tick, {}, {}))
	assert_false(pay.is_empty(), "after 17:00: paid for the trip")
	assert_eq(_run(worker, pay["actions"], 12000), "")
	assert_true(bool(hire["paid"]))
	check(wage >= 1, "a wage: %df" % wage)
	assert_eq(Market.coin_held(w, shop.owner_key()), shop_coin + wage, "the wage, the hand's household's")
	assert_eq(Market.coin_held(w, key), smith_coin - wage)
	assert_eq(w.ledger_problems.size(), 0)
