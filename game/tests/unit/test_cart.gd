extends TestCase
## The cart route, market days and comforts (GDD §24, §24.1, §33).

const KG := 1000
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary
var cart: Cart


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	cart = w.carts.values()[0]


func _hold(p: Pawn) -> void:
	p.ai_enabled = false
	JobSystem.abort(w, p)


func _run_until_hour(hour: float) -> void:
	var target := w.clock.day_index() * SimClock.TICKS_PER_DAY + SimClock.hours_to_ticks(hour)
	w.run_ticks(maxi(target - w.clock.tick, 0))


func test_the_cart_keeps_its_schedule() -> void:
	_village()
	assert_eq(cart.at, "hale_market", "it spends the night in town")
	assert_eq(cart.next_departure(), ["hamlet", 7.0])
	_run_until_hour(9.5)
	assert_eq(cart.at, "hamlet", "the morning run reached the hamlet")
	_run_until_hour(12.5)
	assert_eq(cart.at, "hale_market", "and came back")
	assert_eq(cart.next_departure(), ["hamlet", 14.0])
	assert_eq(w.ledger_problems.size(), 0)


## Step 15b: the run is driven by whoever of the carter's household is nearest the cart, not by
## the one at the other stop (who'd walk an hour and a half to it while the other waits by it),
## unless the run is half an hour late.
func test_the_one_by_the_cart_drives_it() -> void:
	_village()
	var carters: Array = people["carter"]
	var far: Pawn = carters[0]
	var near: Pawn = carters[1]
	for p: Pawn in [far, near]:
		_hold(p)
	far.tile = cart.stops["hamlet"] + Vector2i(1, 1)
	near.tile = cart.tile + Vector2i(1, 0)
	w.clock.tick = SimClock.hours_to_ticks(6.8)  # 12 minutes before the 07:00 run
	var giver := MarketJobs.Carter.new()
	var near_offer := giver.offer(AIContext.new(w, near, w.clock.tick, {}, {}))
	var far_offer := giver.offer(AIContext.new(w, far, w.clock.tick, {}, {}))
	assert_eq(str(near_offer.get("tag", "")), "drive:%d" % cart.id, "the one by the cart drives")
	assert_ne(str(far_offer.get("tag", "")), "drive:%d" % cart.id, "the one in the hamlet doesn't set out to")
	w.clock.tick = SimClock.hours_to_ticks(7.55)
	far_offer = giver.offer(AIContext.new(w, far, w.clock.tick, {}, {}))
	assert_eq(str(far_offer.get("tag", "")), "drive:%d" % cart.id, "half an hour late, either will do")


func test_one_of_the_carters_stays_by_the_cart() -> void:
	_village()
	var carters: Array = people["carter"]
	var a: Pawn = carters[0]
	var b: Pawn = carters[1]
	var home := (h["carter"] as Household).home_tile
	for p: Pawn in [a, b]:
		_hold(p)
		p.tile = home
	w.clock.tick = SimClock.hours_to_ticks(5.5)  # an hour and a half before the 07:00 run
	var far := [JobScripts.go(cart.stops["hamlet"])]
	var near := [JobScripts.go(cart.tile + Vector2i(5, 0))]
	var ctx_a := AIContext.new(w, a, w.clock.tick, {}, {})
	var ctx_b := AIContext.new(w, b, w.clock.tick, {}, {})
	assert_false(MarketJobs.Carter.keeps_away(ctx_a, far), "one may go while the other is by the cart")
	a.actions = far.duplicate(true)
	check(MarketJobs.Carter.keeps_away(ctx_b, far), "not both")
	assert_false(MarketJobs.Carter.keeps_away(ctx_b, near), "a job within reach is fine")
	assert_true(AISystem.keeps_from_cart(ctx_b, "deadwood", {"actions": far}), "the AI won't take it")
	assert_false(AISystem.keeps_from_cart(ctx_b, "sleep", {"actions": far}), "needs aren't held back")
	# Early enough to be back in reach before the run's last 2 hours: a walk of 100 tiles each way
	# at 01:00, but not the walk to the hamlet and back from 02:00.
	w.clock.tick = SimClock.hours_to_ticks(1.0)
	ctx_b = AIContext.new(w, b, w.clock.tick, {}, {})
	assert_false(MarketJobs.Carter.keeps_away(ctx_b, [JobScripts.go(cart.tile + Vector2i(100, 0))]), "back in time")
	w.clock.tick = SimClock.hours_to_ticks(2.0)
	ctx_b = AIContext.new(w, b, w.clock.tick, {}, {})
	check(MarketJobs.Carter.keeps_away(ctx_b, far), "a walk to the hamlet and back isn't")


func test_the_carter_eats_by_the_cart_away_from_home() -> void:
	_village()
	_run_until_hour(9.0)
	assert_eq(cart.at, "hamlet")
	var carters: Array = people["carter"]
	var driver: Pawn = carters[0]
	var other: Pawn = carters[1]
	var household: Household = h["carter"]
	for p: Pawn in [driver, other]:
		_hold(p)
		for food_id: String in AIContext.FOOD_PREFERENCE:
			p.inventory.take(food_id, p.inventory.count(food_id), w.ids)
	driver.tile = cart.tile + Vector2i(1, 0)
	other.tile = household.home_tile
	w.create_items(household.stores, "bread", 4, household.owner_key(), "test")
	w.create_items(driver.inventory, "coin", 10, household.owner_key(), "test")
	var baker: Household = h["h_baker"]
	w.create_items(baker.stores, "bread", 10, baker.owner_key(), "test")
	for pawn_id in baker.member_ids:
		var bp: Pawn = w.people[pawn_id]
		_hold(bp)
		bp.tile = baker.home_tile
		bp.asleep = false
	driver.hunger = 40.0
	other.hunger = 40.0
	var giver := NeedsJobs.Eat.new()
	var offer := giver.offer(AIContext.new(w, driver, w.clock.tick, {}, {}))
	var actions: Array = offer.get("actions", [])
	assert_false(actions.is_empty(), "the driver eats")
	check(actions.any(func(x: Dictionary) -> bool: return str(x["type"]) == "buy"), "buying food in the hamlet: %s" % [actions])
	assert_false(actions.any(func(x: Dictionary) -> bool: return x.get("to", Vector2i(-1, -1)) == household.home_tile),
		"not walking home")
	var at_home := giver.offer(AIContext.new(w, other, w.clock.tick, {}, {}))
	assert_eq(((at_home["actions"] as Array)[0] as Dictionary).get("to"), household.home_tile, "the other eats at home")
	driver.actions = actions
	var before := driver.hunger
	var purse := driver.inventory.count("coin", household.owner_key())
	for i in 600:
		w.step()
		if driver.actions.is_empty():
			break
	assert_eq(driver.last_failure, "")
	check(driver.hunger > before + 30.0, "fed")
	check(driver.inventory.count("coin", household.owner_key()) < purse, "paid for it")


func test_a_rider_gets_the_fare_back_if_the_cart_doesnt_leave() -> void:
	_village()
	for p: Pawn in people["carter"]:
		_hold(p)  # nobody comes to drive
	var rider: Pawn = people["hunter"][0]
	_hold(rider)
	rider.tile = cart.tile + Vector2i(1, 0)
	w.create_items(rider.inventory, "coin", 1, rider.owner_key(), "test")
	var cart_coin := cart.inventory.count("coin", cart.owner_key())
	rider.actions = [{"type": "ride", "cart": cart.id, "to": "hamlet"}]
	w.step()
	assert_eq(rider.inventory.count("coin", rider.owner_key()), 0, "paid on boarding")
	for i in 3000:
		w.step()
		if rider.actions.is_empty():
			break
	assert_eq(rider.last_failure, "the cart didn't leave")
	assert_eq(rider.inventory.count("coin", rider.owner_key()), 1, "the fare back")
	assert_eq(cart.inventory.count("coin", cart.owner_key()), cart_coin)
	assert_false(cart.riders().has(rider.id))


func test_the_run_due_calls_the_one_by_the_cart_from_a_chore() -> void:
	_village()
	var carters: Array = people["carter"]
	var busy: Pawn = carters[0]
	var away: Pawn = carters[1]
	_hold(away)
	away.tile = cart.stops["hamlet"]
	busy.tile = cart.tile + Vector2i(2, 0)
	busy.actions = [{"type": "wait", "ticks": 5000}]
	busy.job = "water:%d" % busy.household_id
	busy.job_kind = "water"
	w.clock.tick = SimClock.hours_to_ticks(6.5)
	assert_false(MarketJobs.Carter.drive_due(w, busy), "not yet")
	_run_until_hour(6.75)
	assert_eq(busy.job, "drive:%d" % cart.id, "dropped the chore to drive")
	_run_until_hour(7.1)
	assert_eq(cart.at, "", "the run left on time")


func test_nobody_gets_off_a_moving_cart() -> void:
	_village()
	var driver: Pawn = people["carter"][0]
	_run_until_hour(6.6)
	_hold(driver)
	driver.tile = cart.tile
	driver.actions = [{"type": "ride", "cart": cart.id, "driver": true}]
	_run_until_hour(7.2)
	assert_eq(cart.at, "", "on the road")
	assert_eq(cart.driver_id, driver.id)
	driver.hunger = 5.0
	assert_false(AISystem._should_interrupt(w, driver), "the driver stays aboard")


func test_a_passenger_pays_and_rides() -> void:
	_village()
	_run_until_hour(9.4)
	assert_eq(cart.at, "hamlet")
	var rider: Pawn = people["hunter"][0]
	_hold(rider)
	rider.tile = cart.tile + Vector2i(1, 0)
	w.create_items(rider.inventory, "coin", 1, rider.owner_key(), "test")
	var carter_coin := Market.coin_held(w, (h["carter"] as Household).owner_key())
	rider.actions = [{"type": "ride", "cart": cart.id, "to": "hale_market"}]
	for i in 4000:
		w.step()
		if rider.actions.is_empty():
			break
	assert_eq(rider.last_failure, "")
	assert_eq(rider.tile, cart.stops["hale_market"], "got off in the square")
	assert_eq(rider.inventory.count("coin", rider.owner_key()), 0, "paid the fare")
	check(Market.coin_held(w, (h["carter"] as Household).owner_key()) >= carter_coin + 1, "to the carter")
	assert_false(cart.riders().has(rider.id))


func test_the_carter_buys_where_its_cheap() -> void:
	_village()
	var carter: Household = h["carter"]
	var ralph: Pawn = people["carter"][0]
	_hold(ralph)
	_run_until_hour(9.0)
	assert_eq(cart.at, "hamlet")
	# Grain is dear in town and wanted there; the hamlet farmer offers it cheap.
	w.market.boards["hale_market"]["reference"]["grain"] = 0.0024
	w.market.post(w, "hale_market", "bid", (h["smith"] as Household).owner_key(), "grain", 20 * KG, 0.0001)
	ralph.tile = w.market.board_tile(w, "hamlet") + Vector2i(1, 0)
	w.create_items(ralph.inventory, "coin", 60, carter.owner_key(), "test")
	var barn := HouseholdPlanner.settlement_barn(w, "hamlet")
	w.market.post(w, "hamlet", "ask", (h["h_farmer"] as Household).owner_key(), "grain", 30 * KG, 0.0011, "station:%d" % barn.id)
	assert_true(CarterTrade.best_ask(w.market, "hamlet", "grain", carter.owner_key()) < 0.0024 * 0.9 - 0.001 / 20.0,
		"worth carrying after freight (1f per 20 kg) and his margin")
	var follow := CarterTrade.buy_here(w, ralph, carter, cart)
	var bought := 0
	for deal in w.market.deals_for(carter.owner_key()):
		if deal["item"] == "grain":
			bought += int(deal["qty"])
	check(bought >= 10 * KG, "bought grain to take to town (%d g)" % bought)
	var steps := PackedStringArray()
	for a in follow:
		steps.append(str(a["type"]))
	check(steps.has("pay") and steps.has("collect") and steps.has("drop"), "pays, collects and loads it: %s" % ", ".join(steps))


func test_the_carter_brings_news_of_the_other_board() -> void:
	_village()
	var carter: Household = h["carter"]
	var ralph: Pawn = people["carter"][0]
	_hold(ralph)
	_run_until_hour(9.0)
	assert_eq(cart.at, "hamlet")
	w.market.post(w, "hamlet", "ask", (h["hunter"] as Household).owner_key(), "venison_smoked", 5000, 0.0023,
		"home:%d" % (h["hunter"] as Household).id)
	ralph.tile = w.market.board_tile(w, "hamlet") + Vector2i(1, 0)
	ralph.actions = [{"type": "carter_buy", "cart": cart.id}]
	w.step()
	assert_eq(ralph.last_failure, "")
	var smith: Household = h["smith"]
	var seen: Dictionary = smith.known_boards["hamlet"]
	assert_eq(int(seen["day"]), w.clock.day_index(), "the town knows the hamlet's board as of today")
	assert_true((seen["offered"] as Dictionary).has("venison_smoked"), "and that venison is offered there")
	assert_eq(int((h["h_farmer"] as Household).known_boards["hamlet"]["day"]), 0, "hamlet folk learn nothing new")


func test_a_stall_on_market_day() -> void:
	_village()
	assert_true(Shops.is_market_day(w), "day 1 is a market day")
	assert_true(Shops.has_stalls(w, "hale_market"))
	assert_false(Shops.has_stalls(w, "hamlet"), "the hamlet has only a cross")
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR
	var baker: Household = h["h_baker"]
	var keeper: Pawn = people["h_baker"][0]
	_hold(keeper)
	keeper.tile = w.market.board_tile(w, "hale_market") + Vector2i(1, 1)
	w.create_items(keeper.inventory, "bread", 10, baker.owner_key(), "test")
	assert_eq(Shops.open_stall(w, keeper, "hale_market"), "")
	assert_true(Shops.is_open(w, baker, "hale_market"))
	assert_true(Shops.sellers(w, "hale_market", "bread").has(baker), "a seller in town today")
	assert_eq(Shops.for_sale(w, baker, "bread", "hale_market"), 10)
	var buyer: Pawn = people["smith"][1]
	_hold(buyer)
	buyer.tile = keeper.tile + Vector2i(1, 0)
	w.create_items(buyer.inventory, "coin", 10, buyer.owner_key(), "test")
	assert_eq(Shops.buy(w, buyer, baker, "bread", 3, 3.0), "")
	assert_eq(keeper.inventory.count("bread", baker.owner_key()), 7)
	check(keeper.inventory.count("coin", baker.owner_key()) > 0, "the coin goes to the stallholder")
	Shops.close_stall(w, keeper)
	assert_false(Shops.is_open(w, baker, "hale_market"))


func test_clothes_wear_out_and_are_replaced() -> void:
	_village()
	var smith: Household = h["smith"]
	var avice: Pawn = people["smith"][1]
	_hold(avice)
	var shoes: ItemStack = null
	for c in avice.worn_clothing():
		if c.item_id == "shoes":
			shoes = c
	var before := shoes.durability
	WearSystem.new().run(w, w.clock.tick)
	assert_eq(shoes.durability, before - 1, "a day's wear")
	shoes.durability = 0
	w.create_items(smith.stores, "coin", 2000, smith.owner_key(), "test")
	var baker: Household = h["t_baker"]
	w.create_items(baker.stores, "bread", 40, baker.owner_key(), "test")  # bread in the town baker's shop
	HouseholdPlanner.plan_all(w)
	var wants_shoes := false
	for entry in smith.plan["shopping"]:
		wants_shoes = wants_shoes or (entry["item"] == "shoes" and entry.get("comfort", false))
	assert_true(wants_shoes, "worn-out shoes are a comfort to replace on market day")
	check(int(smith.plan["comforts"]["inn_meals"]) > 0, "and meals at the inn")
	var table: Dictionary = smith.plan["comforts"]["table"]
	assert_eq(str(table.get("item", "")), "bread", "the rest on a better table: bread, with no venison sold in town")
	assert_eq(int(table.get("qty", 0)), 3 * 2 * HouseholdPlanner.TABLE_DAYS, "two days of meals for three")
	var new_shoes := w.create_items(smith.stores, "shoes", 1, smith.owner_key(), "test")[0]
	avice.tile = smith.home_tile
	avice.actions = [{"type": "dress"}]
	w.step()
	assert_true(avice.worn_clothing().has(new_shoes), "wearing the new shoes")
	assert_true(avice.inventory.find(shoes.id) == null, "the old ones thrown away")
	assert_eq(w.ledger_problems.size(), 0)


## D60, D63: a hamlet household's market-day meal at the inn is eaten at Hale Market's inn (the
## hamlet has none), after the day's work: the coin from home, the walk there, the meal, home
## again; not during the work day, nor setting out after 18:30.
func test_a_wants_trip_to_the_inn_in_town() -> void:
	_village()
	var fowlers: Household = h["hunter"]
	var hunter: Pawn = people["hunter"][0]
	var inn: Household = h["inn"]
	for pawn_id in w.people_ids():
		_hold(w.people[pawn_id])  # only the hunter acts, so the inn's coin moves by the meal alone
	assert_true(Shops.is_market_day(w), "day 1 is a market day")
	w.clock.tick = SimClock.hours_to_ticks(9.0)
	w.create_items(fowlers.stores, "coin", 10, fowlers.owner_key(), "test")
	fowlers.plan["comforts"] = {"inn_meals": 1}
	hunter.hunger = 60.0
	hunter.tile = fowlers.home_tile
	var eat := NeedsJobs.Eat.new()
	var offer := eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {}))
	var to_inn := false
	for a: Dictionary in offer.get("actions", []):
		to_inn = to_inn or a["type"] == "meal"
	assert_false(to_inn, "not in the work day")
	var after_work := AIContext.new(w, hunter, w.clock.tick, {}, {}).work_end()
	w.clock.tick = SimClock.hours_to_ticks(after_work + 0.1)
	offer = eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "after work: a meal at the town's inn")
	var meal_at := -1
	for i in (offer["actions"] as Array).size():
		if offer["actions"][i]["type"] == "meal":
			meal_at = i
	check(meal_at >= 0 and int(offer["actions"][meal_at]["inn"]) == inn.id, "at Hale Market's inn")
	var inn_coin := Market.coin_held(w, inn.owner_key())
	var home_coin := Market.coin_held(w, fowlers.owner_key())
	hunter.actions = offer["actions"]
	for i in 30000:
		w.step()
		if hunter.actions.is_empty():
			break
	assert_eq(hunter.last_failure, "")
	assert_eq(Market.coin_held(w, inn.owner_key()), inn_coin + Shops.MEAL_PRICE_F, "the inn is paid")
	assert_eq(Market.coin_held(w, fowlers.owner_key()), home_coin - Shops.MEAL_PRICE_F)
	assert_eq(int(fowlers.plan["comforts"]["inn_meals"]), 0)
	check(hunter.hunger > 60.0, "fed: %.0f" % hunter.hunger)
	check(w.near(hunter.tile, fowlers.home_tile), "and home again")
	w.clock.tick = SimClock.TICKS_PER_DAY * 2 + SimClock.hours_to_ticks(19.0)  # the next market day, 19:00
	fowlers.plan["comforts"] = {"inn_meals": 1}
	hunter.hunger = 60.0
	hunter.tile = fowlers.home_tile
	offer = eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {}))
	to_inn = false
	for a: Dictionary in offer.get("actions", []):
		to_inn = to_inn or a["type"] == "meal"
	assert_false(to_inn, "too late to set out for town")
	assert_eq(w.ledger_problems.size(), 0)


## The review of PR 10 (#2): the inn meals a household's budget allows are shared out: once one
## member sets out for the one meal allowed, the others don't follow.
func test_one_inn_meal_allowed_one_goes() -> void:
	_village()
	var croft: Household = h["h_farmer"]
	var first: Pawn = people["h_farmer"][0]
	var second: Pawn = people["h_farmer"][1]
	for pawn_id in w.people_ids():
		_hold(w.people[pawn_id])
	w.create_items(croft.stores, "coin", 10, croft.owner_key(), "test")
	croft.plan["comforts"] = {"inn_meals": 1}
	var after_work := AIContext.new(w, first, w.clock.tick, {}, {}).work_end()
	w.clock.tick = SimClock.hours_to_ticks(after_work + 0.1)
	for p: Pawn in [first, second]:
		p.hunger = 60.0
		p.tile = croft.home_tile
		p.actions = []
	var eat := NeedsJobs.Eat.new()
	var offer := eat.offer(AIContext.new(w, first, w.clock.tick, {}, {}))
	assert_true(_has_meal(offer), "the first sets out for the town's inn")
	first.actions = offer["actions"]
	assert_false(_has_meal(eat.offer(AIContext.new(w, second, w.clock.tick, {}, {}))), "one meal allowed: the second stays")
	croft.plan["comforts"] = {"inn_meals": 2}
	assert_true(_has_meal(eat.offer(AIContext.new(w, second, w.clock.tick, {}, {}))), "two allowed: the second goes too")
	assert_eq(w.ledger_problems.size(), 0)


static func _has_meal(offer: Dictionary) -> bool:
	for a: Dictionary in offer.get("actions", []):
		if a["type"] == "meal":
			return true
	return false


func test_winter_fuel_is_bought_up_in_autumn() -> void:
	_village()
	var smith: Household = h["smith"]
	w.clock.tick = 9 * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR  # autumn, its 2nd day
	var plan := HouseholdPlanner.plan_household(w, smith)
	var daily := float(plan["fuel"]["daily"])
	var want := daily * HouseholdPlanner.FUEL_BUY_DAYS + daily * 2.0 * 2 - float(plan["fuel"]["have"])
	var bid := 0
	for o in plan["orders"]["buy"]:
		if o["item"] == "firewood":
			bid += int(o["qty"])
	check(bid >= want, "bids for %d firewood: 4 days and half the winter's (%.0f)" % [bid, want])


func test_the_mule_eats_straw_in_winter() -> void:
	_village()
	var carter: Household = h["carter"]
	w.clock.tick = 12 * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR  # winter
	var straw := carter.stores.count("straw", carter.owner_key())
	CartSystem._feed_mule(w, cart)
	assert_true(cart.mule_fed)
	assert_eq(carter.stores.count("straw", carter.owner_key()), straw - 3)
	for s in carter.stores.take("straw", 100, w.ids):
		w.ledger.consumed("straw", s.quantity, "test")
	CartSystem._feed_mule(w, cart)
	assert_false(cart.mule_fed, "no straw, no runs today")
