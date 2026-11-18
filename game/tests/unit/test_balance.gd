extends TestCase
## The balance rules: one clearing price at dawn, standing-order prices later in the
## day, never selling below cost, sellers undercutting what didn't sell, forest regrowth,
## banked hearths, half bread for households that don't farm, loading a cart at the door.

const Village := preload("res://tests/support/village.gd")
const KG := 1000


func _board() -> WorldState:
	var w := Village.build()
	var cross := w.add_station("market_cross", Vector2i(10, 10), Ownership.commons("hamlet"))
	w.market.add_board(w, "hamlet", cross.id)
	for household_id in [1, 3]:
		var h: Household = w.households[household_id]
		w.create_items(h.stores, "coin", 200, h.owner_key(), "test")
	w.create_items((w.households[2] as Household).stores, "firewood", 100, Ownership.household(2), "test")
	return w


func _deal_price(w: WorldState, buyer: String) -> float:
	var deal: Dictionary = w.market.deals_for(buyer)[0]
	return float(deal["total_f"]) / int(deal["qty"])


func test_plenty_on_offer_clears_at_the_sellers_price() -> void:
	var w := _board()
	var m := w.market
	# An urgent buyer bids 0.60 for 40; there are 100 on offer at 0.27: sellers compete.
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 100, 0.27, "home:2")
	m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 40, 0.60)
	m.match_board(w, "hamlet")
	check(_deal_price(w, Ownership.household(1)) < 0.3, "paid about the ask, not the urgent bid: %.3f" % _deal_price(w, Ownership.household(1)))


func test_too_little_on_offer_clears_at_the_buyers_price() -> void:
	var w := _board()
	var m := w.market
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 10, 0.27, "home:2")
	m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 0.60)
	m.post(w, "hamlet", "bid", Ownership.household(3), "firewood", 10, 0.50)
	m.match_board(w, "hamlet")
	assert_eq(m.deals_for(Ownership.household(3)).size(), 0, "the lower bid goes without")
	check(_deal_price(w, Ownership.household(1)) >= 0.5, "scarcity: the price rises to the bids")


func test_a_late_order_trades_at_the_standing_price() -> void:
	var w := _board()
	var m := w.market
	m.post(w, "hamlet", "ask", Ownership.household(2), "firewood", 20, 0.30, "home:2")
	var late := m.post(w, "hamlet", "bid", Ownership.household(1), "firewood", 10, 0.90)
	m.match_item(w, "hamlet", "firewood", late)
	var factor := OpinionSystem.price_factor(w, Market.head(w, Ownership.household(2)), Market.head(w, Ownership.household(1)))
	assert_near(_deal_price(w, Ownership.household(1)), 0.30 * factor, 0.01, "the standing ask's price")


func test_bread_is_never_sold_below_its_cost() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var baker: Household = h["t_baker"]
	w.market.boards["hale_market"]["reference"]["grain"] = 0.004  # grain at 4f a kilo
	var cost := HouseholdPlanner.unit_cost(w, baker, "bread")
	check(cost > 1.1, "a loaf now costs more than bread's price: %.2f" % cost)
	assert_near(HouseholdPlanner.cost_floor(w, baker, "bread"), cost * 1.1, 0.0001)
	check(Shops.unit_price(w, baker, null, "bread") >= cost * 1.1 * 1.25 * 0.95, "the counter price covers it")
	var asks := []
	w.create_items(baker.stores, "bread", 40, baker.owner_key(), "test")
	HouseholdPlanner._ask(w, baker, asks, "bread", 32)
	check(not asks.is_empty() and float(asks[0]["price"]) >= cost * 1.1 - 0.0001, "and so is the ask")
	assert_false(HouseholdPlanner.profitable(w, w.content.recipe("bake_bread"), "hale_market", baker),
		"at bread's old price, baking doesn't pay")


func test_unsold_goods_are_offered_for_less() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var woodward: Household = h["woodward"]
	var first := []
	HouseholdPlanner._ask(w, woodward, first, "plank", 10)
	var price := float(first[0]["price"])
	w.market.boards["hamlet"]["unsold"] = {"%s|plank" % woodward.owner_key(): price}
	var next := []
	HouseholdPlanner._ask(w, woodward, next, "plank", 10)
	assert_near(float(next[0]["price"]), maxf(price * 0.9, HouseholdPlanner.cost_floor(w, woodward, "plank")), 0.0001)


func test_the_forest_grows_back() -> void:
	var w := WorldState.new(1)
	StartingVillage.build(w)
	var flora := FloraSystem.new()
	var mature := w.trees.size()
	for day in 20:
		w.clock.tick = day * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR
		flora.run(w, w.clock.tick)
	var saplings := 0
	for tile in w.trees:
		if w.trees[tile]["stage"] == "sapling":
			saplings += 1
	check(saplings > 50, "about 3%% of %d trees a day spread a sapling: %d in 20 days" % [mature, saplings])
	w.clock.tick = 40 * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR
	flora.run(w, w.clock.tick)
	var grown := 0
	for tile in w.trees:
		if w.trees[tile]["stage"] == "mature":
			grown += 1
	check(grown > mature, "saplings mature after 32 days")


func test_hearths_burn_half_as_fast_at_night() -> void:
	var w := Village.build()
	var hearth := w.add_station("hearth", Vector2i(5, 5), Ownership.household(1), 1)
	hearth.fuel_hours = 10.0
	var stations := StationSystem.new()
	w.clock.tick = 12 * SimClock.TICKS_PER_HOUR
	stations.run(w, w.clock.tick)
	var by_day := 10.0 - hearth.fuel_hours
	hearth.fuel_hours = 10.0
	w.clock.tick = 23 * SimClock.TICKS_PER_HOUR
	stations.run(w, w.clock.tick)
	assert_near(10.0 - hearth.fuel_hours, by_day * 0.5, 0.0001, "banked at night")
	assert_near(StationSystem.HEARTH_HOURS_PER_DAY, 20.0, 0.0001, "16 hours by day and 8 at half")


func test_households_that_dont_farm_buy_half_their_food_as_bread() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var smith: Household = h["smith"]
	for s in smith.stores.take("grain", 100 * KG, w.ids):
		w.ledger.consumed("grain", s.quantity, "test")
	var plan := HouseholdPlanner.plan_household(w, smith)
	var bread := 0
	var grain := 0
	for o in plan["orders"]["buy"]:
		if o["item"] == "bread":
			bread += int(o["qty"])
		elif o["item"] == "grain":
			grain += int(o["qty"])
	check(bread > 0 and grain > 0, "both bread (%d loaves) and grain (%d g)" % [bread, grain])
	var farm_plan := HouseholdPlanner.plan_household(w, h["t_farm_a"])
	for o in farm_plan["orders"]["buy"]:
		assert_ne(o["item"], "bread", "farmers cook their own grain")


func test_loading_a_cart_at_the_door() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	var carter: Household = h["carter"]
	var woodward: Household = h["woodward"]
	var cart: Cart = w.carts.values()[0]
	w.market.cancel("hamlet", woodward.owner_key())
	w.market.post(w, "hamlet", "ask", woodward.owner_key(), "firewood", 30, 0.2, "home:%d" % woodward.id)
	w.create_items(carter.stores, "coin", 50, carter.owner_key(), "test")
	w.market.post(w, "hamlet", "bid", carter.owner_key(), "firewood", 30, 0.3)
	w.market.match_board(w, "hamlet")
	var deal: Dictionary = w.market.deals_for(carter.owner_key())[0]
	deal["paid"] = true
	cart.at = "hamlet"
	cart.tile = CartSystem.parking(w, "home:%d" % woodward.id)
	var ralph: Pawn = people["carter"][0]
	ralph.tile = woodward.home_tile
	assert_eq(w.market.load_cart(w, ralph, int(deal["id"]), cart), "")
	assert_eq(cart.inventory.count("firewood", carter.owner_key()), 30, "150 kg in one go")
	assert_false(w.market.deals.has(deal["id"]), "done")
