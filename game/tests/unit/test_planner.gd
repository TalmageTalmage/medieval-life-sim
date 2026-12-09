extends TestCase
## The household planner (GDD §10, §33).

const KG := 1000
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")


func _village(seed_value: int = 1) -> Array:
	var w := WorldState.new(seed_value)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	return [w, h, people]


func test_the_farmers_first_plan() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var farm: Household = built[1]["h_farmer"]
	var plan := farm.plan
	assert_eq(int(plan["seed"]["reserve_g"]), 300 * 250, "seed for 300 tiles")
	assert_eq(int(plan["food"]["horizon_days"]), 8, "food until the harvest of wheat sown now")
	assert_eq(plan["food"]["ration"], "normal")
	assert_near(float(plan["food"]["have_meals"]), 180.0, 0.5, "90 kg of food grain as pottage")
	assert_near(float(plan["fuel"]["days"]), (20.0 + 0.5) / 2.5, 0.01, "20 firewood and a lit hearth, 2.5 a day with the fire banked at night")
	assert_eq(float(plan["fuel"]["urgency"]), 0.0)
	var dues: Array = plan["coin"]["dues"]
	assert_eq(dues.size(), 1)
	assert_eq(int(dues[0]["amount_f"]), 24, "farmers' rent is 6d")
	var baker: Household = built[1]["h_baker"]
	var lease := 0
	for due: Dictionary in baker.dues:
		if str(due["what"]).contains("lease"):
			lease = int(due["amount_f"])
	assert_eq(lease, 8, "the bakers' oven and mill lease is 2d (D44)")
	var rents := {}
	for key in ["h_baker", "t_baker"]:
		for due: Dictionary in (built[1][key] as Household).dues:
			if str(due["what"]) == "Rent":
				rents[key] = int(due["amount_f"])
	assert_false(rents.has("h_baker"), "the hamlet baker pays no rent: its cottage goes with the lease (D49)")
	assert_eq(int(rents.get("t_baker", 0)), 16, "the town baker still pays 4d")
	assert_eq(int(dues[0]["in_days"]), 11, "due at the end of autumn")
	var sell: Array = plan["orders"]["sell"]
	assert_eq(sell.size(), 1)
	assert_eq(sell[0]["item"], "grain")
	assert_eq(int(sell[0]["qty"]) % (10 * KG), 0, "in whole 10 kg lots")
	check(int(sell[0]["qty"]) >= 40 * KG, "offers its spare grain: %d g" % sell[0]["qty"])
	var sow_priority := 0.0
	for entry in plan["agenda"]:
		if entry["task"] == "sow":
			sow_priority = entry["priority"]
	assert_near(sow_priority, 1.0, 0.001, "sowing is the job of the spring")


func test_a_specialists_first_plan() -> void:
	var built := _village()
	var smith: Household = built[1]["smith"]
	var plan := smith.plan
	assert_eq(int(plan["food"]["horizon_days"]), 2, "households that buy food plan 2 days ahead")
	assert_eq(int(plan["seed"]["reserve_g"]), 0)
	assert_near(float(plan["fuel"]["days"]), 10.5 / 2.5, 0.01, "10 firewood and a banked hearth, 2.5 a day")
	var w: WorldState = built[0]
	for s in smith.stores.take("firewood", 5, w.ids):
		w.ledger.consumed("firewood", s.quantity, "test")
	plan = HouseholdPlanner.plan_household(w, smith)
	check(float(plan["fuel"]["urgency"]) > 0.0, "fuel for under 4 days is urgent")
	var buys_firewood := false
	for o in plan["orders"]["buy"]:
		if o["item"] == "firewood":
			buys_firewood = true
			check(float(o["bid_mult"]) > 1.0 and float(o["bid_mult"]) <= 2.5, "bid rises with urgency")
	assert_true(buys_firewood)
	var woodward: Household = built[1]["woodward"]
	# Before the boards have history: its own 4 days of fuel plus half its stock space; a flail, sold
	# only at the counter, keeps the shelf full.
	assert_eq(woodward.plan["targets"], {"firewood": 10 + 200, "plank": 10, "charcoal": 15, "arrow": 8, "bark": 10000, "flail": 1})
	assert_eq(float(woodward.plan["fuel"]["urgency"]), 0.0, "the woodward has wood")


func test_rationing_follows_the_stores() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var smith: Household = built[1]["smith"]
	var grain := smith.stores.take("grain", 15 * KG, w.ids)
	w.ledger.consumed("grain", 15 * KG, "test")
	w.create_items(smith.stores, "grain", 5 * KG, smith.owner_key(), "test")  # 10 meals for 3 people, 2 days need 12
	assert_eq(HouseholdPlanner.plan_household(w, smith)["food"]["ration"], "reduced")
	var left := smith.stores.take("grain", 2 * KG, w.ids)
	w.ledger.consumed("grain", 2 * KG, "test")
	assert_eq(HouseholdPlanner.plan_household(w, smith)["food"]["ration"], "minimal", "6 meals: under 0.6 of the need")
	check(grain.size() > 0 and left.size() > 0, "took the grain")


func test_seed_is_kept_until_sown_and_again_after_harvest() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var farm: Household = built[1]["h_farmer"]
	assert_eq(HouseholdPlanner.seed_reserve(w, farm), 300 * 250)
	for i in 100:
		w.crops[farm.field_tiles[i]] = {"plant": "wheat", "sown_day": 0, "owner": farm.owner_key()}
	assert_eq(HouseholdPlanner.seed_reserve(w, farm), 200 * 250, "only the unsown tiles' seed in spring")
	w.clock.tick = 5 * SimClock.TICKS_PER_DAY  # summer, the seed is in the ground
	assert_eq(HouseholdPlanner.seed_reserve(w, farm), 0)
	for tile in farm.field_tiles:
		w.crops.erase(tile)
	assert_eq(HouseholdPlanner.seed_reserve(w, farm), 300 * 250, "after the harvest: next year's seed")
	assert_eq(HouseholdPlanner.next_harvest_day(w, farm), 16 + 8, "next year's harvest")


func test_eating_follows_the_ration() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var hunter: Pawn = built[2]["hunter"][0]
	var household: Household = built[1]["hunter"]
	var eat := NeedsJobs.Eat.new()
	hunter.hunger = 45.0
	household.plan["food"]["ration"] = "normal"
	assert_false(eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {})).is_empty(), "normal: eats below 50")
	household.plan["food"]["ration"] = "minimal"
	assert_true(eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {})).is_empty(), "minimal: waits until below 25")
	hunter.hunger = 22.0
	assert_false(eat.offer(AIContext.new(w, hunter, w.clock.tick, {}, {})).is_empty())


func test_seed_corn_is_eaten_only_when_starving() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var farm: Household = built[1]["h_farmer"]
	var farmer: Pawn = built[2]["h_farmer"][0]
	var barn: Station = w.stations_of("barn")[0]
	var food := barn.pile.take("grain", 90 * KG, w.ids, farm.owner_key())  # leave only the 65 kg of seed
	for s in food:
		w.ledger.consumed("grain", s.quantity, "test")
	var giver := HouseholdJobs.BarnGrain.new()
	farmer.hunger = 60.0
	assert_true(giver.offer(AIContext.new(w, farmer, w.clock.tick, {}, {})).is_empty(), "the seed corn stays")
	farmer.hunger = 15.0
	assert_false(giver.offer(AIContext.new(w, farmer, w.clock.tick, {}, {})).is_empty(), "unless they're starving")


func test_fuel_rationing_lights_the_hearth_only_to_cook() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var smith: Household = built[1]["smith"]
	var cook: Pawn = built[2]["smith"][1]
	var hearth := JobScripts.household_station(w, smith.id, "hearth")
	var wood := smith.stores.take("firewood", 9, w.ids)
	w.ledger.consumed("firewood", 9, "test")
	hearth.fuel_hours = 0.0
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	assert_true(smith.plan["fuel"]["ration"], "1 bundle left: under 2 days")
	var giver := HouseholdJobs.Fuel.new()
	cook.hunger = 90.0
	w.clock.tick = 11 * SimClock.TICKS_PER_HOUR  # not a mealtime, nobody hungry
	assert_true(giver.offer(AIContext.new(w, cook, w.clock.tick, {}, {})).is_empty(), "no fire just to keep warm")
	w.create_items(smith.stores, "water", 1, smith.owner_key(), "test")
	cook.hunger = 40.0
	var offer := giver.offer(AIContext.new(w, cook, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "light it to cook")
	check(wood.size() > 0, "took the firewood")


func test_the_agenda_boosts_matching_work() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var farmer: Pawn = built[2]["h_farmer"][0]
	var ctx := AIContext.new(w, farmer, w.clock.tick, {}, {})
	assert_near(ctx.boosted(40.0, "sow"), 60.0, 0.001, "+50% at full priority")
	assert_near(ctx.boosted(55.0, "sow"), HouseholdPlanner.WORK_CEILING, 0.001, "but never above the chores")
	assert_near(ctx.boosted(55.0, "make", "bread"), 55.0, 0.001, "nothing on the agenda")
	farmer.hunger = 40.0
	var eat := NeedsJobs.Eat.new().offer(ctx)
	var cook := HouseholdJobs.Cook.new().offer(ctx)
	var work := preload("res://scripts/ai/job_givers/trade_jobs.gd").Farmer.new().offer(ctx)
	check(not work.is_empty(), "the farmer has sowing to do")
	if not work.is_empty():
		for other in [eat, cook]:
			if not other.is_empty():
				check(float(other["score"]) > float(work["score"]), "%s beats sowing" % other["tag"])


func test_making_must_pay() -> void:
	var w := WorldState.new(1)
	assert_true(HouseholdPlanner.profitable(w, w.content.recipe("bake_bread")))
	var losing := RecipeDef.new()
	losing.inputs = {"iron_bar": 1}
	losing.outputs = {"bread": 1}
	assert_false(HouseholdPlanner.profitable(w, losing))


func test_households_replan_every_dawn() -> void:
	var built := _village()
	var w: WorldState = built[0]
	w.run_ticks(w.ticks_until_next_day() + 6 * SimClock.TICKS_PER_HOUR)  # day 2, 06:00
	for key in built[1]:
		var h: Household = built[1][key]
		assert_eq(int(h.plan["day"]), 1, "%s planned this morning" % key)
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


func test_bread_too_dear_is_cooked_from_grain_instead() -> void:
	var cheap := _smith_buys(1.1)
	assert_true(cheap.has("bread") and cheap.has("grain"), "bread at 1.1f a loaf: half bread, half grain (%s)" % [cheap])
	var dear := _smith_buys(4.4)
	assert_false(dear.has("bread"), "bread at 4.4f, over 3x a pottage meal: grain only (%s)" % [dear])
	assert_true(dear.has("grain"))


## What the smith's household, with no food in store, bids for with bread at this price a loaf.
func _smith_buys(bread_f: float) -> Array:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var smith: Household = village["smith"]
	for stack in smith.stores.stacks.duplicate():
		if stack.item_id in ["grain", "bread"]:
			w.destroy_items(smith.stores, stack, stack.quantity, "test")
	assert_near(HouseholdPlanner.pottage_meal_cost(w, smith.settlement), 1.2 / 2.0 + 0.5 / 8.0 / 2.0 * 0.25, 0.0001,
		"half a kg of grain and the firewood of half an hour's cooking")
	w.market.boards[smith.settlement]["reference"]["bread"] = bread_f
	var plan := HouseholdPlanner.plan_household(w, smith)
	var out := []
	for o in plan["orders"]["buy"]:
		out.append(o["item"])
	return out


func test_a_good_that_does_not_sell_is_marked_down() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var baker: Household = village["t_baker"]
	var key := baker.owner_key()
	w.create_items(baker.stores, "bread", 30, key, "test")
	w.clock.tick = 3 * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR
	var before := w.price_of("bread", baker.settlement)
	baker.note_sold("bread", 8, 1, 0)
	HouseholdPlanner.mark_down_unsold(w, baker)
	assert_eq(w.price_of("bread", baker.settlement), before, "sold some in the last 2 days: no markdown")
	baker.sold = {}
	HouseholdPlanner.mark_down_unsold(w, baker)
	assert_near(w.price_of("bread", baker.settlement), before * 0.75, 0.000001, "none sold for 2 days: a quarter off (bread spoils)")
	for i in 20:
		HouseholdPlanner.mark_down_unsold(w, baker)
	assert_near(w.price_of("bread", baker.settlement), maxf(HouseholdPlanner.cost_floor(w, baker, "bread"), 1.1 * Market.MIN_MULT),
		0.000001, "never below cost")


func test_a_household_with_nobody_left_alive_marks_nothing_down() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var baker: Household = village["t_baker"]
	w.create_items(baker.stores, "bread", 30, baker.owner_key(), "test")
	w.clock.tick = 3 * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR
	baker.sold = {}
	for pawn_id in baker.member_ids:
		w.kill(w.people[pawn_id], "test")
	var before := w.price_of("bread", baker.settlement)
	for i in 5:
		HouseholdPlanner.mark_down_unsold(w, baker)
	assert_eq(w.price_of("bread", baker.settlement), before, "a dead baker's bread doesn't drag the board down")


func test_flour_is_not_food_for_alms() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var baker: Household = village["t_baker"]
	for stack in baker.stores.stacks.duplicate():
		if stack.item_id in ["grain", "coin", "bread", "flour"]:
			w.destroy_items(baker.stores, stack, stack.quantity, "test")
	for pawn_id in baker.member_ids:
		for stack in (w.people[pawn_id] as Pawn).inventory.stacks.duplicate():
			if stack.item_id == "coin":
				w.destroy_items((w.people[pawn_id] as Pawn).inventory, stack, stack.quantity, "test")
	w.create_items(baker.stores, "flour", 2000, baker.owner_key(), "test")
	w.create_items(HouseholdPlanner.settlement_barn(w, baker.settlement).pile, "grain", 20 * KG,
		Ownership.faction(StartingVillage.BARONY), "test")
	assert_eq(HouseholdPlanner.eatable_meals(w, baker), 0.0, "flour needs the oven and its firewood")
	var bakers_head := Market.head(w, baker.owner_key())
	for other_id in w.households:  # nobody thinks well enough of them to lend: credit comes before alms
		var head := Market.head(w, (w.households[other_id] as Household).owner_key())
		if head != null and head != bakers_head:
			OpinionSystem.change(w, head, bakers_head, -20)
	HouseholdPlanner.plan_all(w)
	assert_eq(int(baker.plan["alms"]), 2000, "2 kg of flour and no coin: alms")


func _clear(w: WorldState, inv: Inventory, owner: String, items: Array) -> void:
	for stack: ItemStack in inv.stacks.duplicate():
		if stack.owner == owner and items.has(stack.item_id):
			w.destroy_items(inv, stack, stack.quantity, "test")


## A household starving with coin, whose town has no bread or grain for sale, buys at the
## other settlement's baker when its board there isn't known to have any (D36).
func test_food_from_the_other_settlements_shop_when_none_at_home() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var people: Dictionary = built[2]
	var inn: Household = h["inn"]
	var hamlet_baker: Household = h["h_baker"]
	var food := ["grain", "bread", "pottage", "venison_smoked", "venison_roast", "flour"]
	_clear(w, inn.stores, inn.owner_key(), food)
	for key in h:
		var other: Household = h[key]
		if other.settlement == inn.settlement and other != inn:
			_clear(w, other.stores, other.owner_key(), ["bread", "grain"])  # nothing for sale in town
	w.create_items(hamlet_baker.stores, "bread", 30, hamlet_baker.owner_key(), "test")
	inn.known_boards[hamlet_baker.settlement] = {"day": 0, "offered": {}}  # none seen on its board
	HouseholdPlanner.plan_all(w)
	check(float(inn.plan["food"]["urgency"]) >= HouseholdPlanner.TRIP_URGENCY, "starving: %.2f" % inn.plan["food"]["urgency"])
	var bread: Dictionary = {}
	for entry: Dictionary in inn.plan["shopping"]:
		if entry["item"] == "bread" and not entry.get("comfort", false):
			bread = entry
	assert_false(bread.is_empty(), "bread to buy at a shop")
	assert_true(inn.plan.get("trip", {}).is_empty(), "no trip to a board with none")
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	var keeper: Pawn = people["inn"][0]
	var offer := MarketJobs.Shopping.new().offer(AIContext.new(w, keeper, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "someone goes")
	var buy: Dictionary = {}
	for a: Dictionary in offer["actions"]:
		if a["type"] == "buy":
			buy = a
	assert_eq(int(buy.get("shop", 0)), hamlet_baker.id, "to the hamlet's baker")


## With no bread at either settlement's shops, the starving buy the hunter's venison instead,
## as many meals at the same price a meal (D36).
func test_venison_from_the_hunter_when_no_bread_anywhere() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var inn: Household = h["inn"]
	var hunter: Household = h["hunter"]
	_clear(w, inn.stores, inn.owner_key(), ["grain", "bread", "pottage", "venison_smoked", "venison_roast", "flour"])
	for key in h:
		var other: Household = h[key]
		if other != inn and other != hunter:
			_clear(w, other.stores, other.owner_key(), ["bread", "grain", "venison_smoked"])
	_clear(w, hunter.stores, hunter.owner_key(), ["venison_smoked"])
	w.create_items(hunter.stores, "venison_smoked", 20 * KG, hunter.owner_key(), "test")
	inn.known_boards[hunter.settlement] = {"day": 0, "offered": {}}
	HouseholdPlanner.plan_all(w)
	var bread_bid: Dictionary = {}
	for o: Dictionary in inn.plan["orders"]["buy"]:
		if o["item"] == "bread":
			bread_bid = o
	assert_false(bread_bid.is_empty(), "it bids for bread")
	var venison: Dictionary = {}
	for entry: Dictionary in inn.plan["shopping"]:
		if entry["item"] == "venison_smoked":
			venison = entry
	assert_false(venison.is_empty(), "venison to buy at the hunter's")
	var open := w.market.open_qty(inn.settlement, inn.owner_key(), "bread", "bid")
	var food: Dictionary = inn.plan["food"]
	var meals := float(food["need_meals"]) - float(food["have_meals"])
	assert_true(int(venison["qty"]) >= open * 500, "a meal is 500 g")
	assert_eq(int(venison["qty"]), open * 500 + ceili((meals - open) / 0.002),
		"its grain's meals too, none of that for sale either (step 15b)")
	assert_near(float(venison["max"]), float(bread_bid["price"]) * Shops.RETAIL_MARKUP / 500.0, 0.000001, "the bread's price a meal")


## A dearth: no food anywhere, at home, in the barns or for sale, but the hunter's 20 kg of
## smoked venison.
func _no_food_but_the_hunters(w: WorldState, h: Dictionary) -> void:
	var hunter: Household = h["hunter"]
	for key in h:
		var other: Household = h[key]
		_clear(w, other.stores, other.owner_key(), ["grain", "bread", "pottage", "venison_smoked", "venison_roast", "flour", "dough"])
	for s in w.stations_of("barn"):
		for stack: ItemStack in s.pile.stacks.duplicate():
			if stack.item_id == "grain":
				w.destroy_items(s.pile, stack, stack.quantity, "test")
	w.create_items(hunter.stores, "venison_smoked", 20 * KG, hunter.owner_key(), "test")


## A household that buys grain (a baker's) in a year when nobody sells any buys the hunter's
## venison in its own settlement rather than starve with coin, for the meals it's short of, at
## up to a loaf's counter price a meal at its bid (the hamlet's bakers on seed 15, step 15b).
func test_a_baker_with_no_grain_to_buy_buys_venison_at_home() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var people: Dictionary = built[2]
	var baker: Household = h["h_baker"]
	var hunter: Household = h["hunter"]
	assert_eq(baker.settlement, hunter.settlement, "the hunter lives in the hamlet")
	_no_food_but_the_hunters(w, h)
	for s in w.market.settlements():
		baker.known_boards[str(s)] = {"day": 0, "offered": {}}  # no board known to sell grain
	HouseholdPlanner.plan_all(w)
	var grain_bid: Dictionary = {}
	for o: Dictionary in baker.plan["orders"]["buy"]:
		if o["item"] == "grain" and grain_bid.is_empty():
			grain_bid = o  # its first, at the urgent bid
	assert_false(grain_bid.is_empty(), "it bids for grain")
	var venison: Dictionary = {}
	for entry: Dictionary in baker.plan["shopping"]:
		if entry["item"] == "venison_smoked":
			venison = entry
	assert_false(venison.is_empty(), "venison to buy at the hunter's")
	var food: Dictionary = baker.plan["food"]
	var meals := float(food["need_meals"]) - float(food["have_meals"])
	assert_eq(int(venison["qty"]), ceili(meals / 0.002), "the meals it's short of, 500 g a meal")
	var per_meal := w.price_of("bread", baker.settlement) * float(grain_bid["bid_mult"]) * Shops.RETAIL_MARKUP
	assert_near(float(venison["max"]), per_meal * 0.002, 0.000001, "a loaf's price a meal at the bid")
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.Shopping.new().offer(AIContext.new(w, people["h_baker"][0], w.clock.tick, {}, {}))
	var buy: Dictionary = {}
	for a: Dictionary in offer.get("actions", []):
		if a["type"] == "buy":
			buy = a
	assert_eq(int(buy.get("shop", 0)), hunter.id, "to the hunter's, in its own settlement")


## A household too short of coin to bid for a whole lot of food on the board buys ready food at
## a counter, as far as its coin goes (step 15b: the inn on seed 15, 12f against a lot of grain
## in the dearth).
func test_too_little_coin_for_a_lot_buys_food_at_a_counter() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var people: Dictionary = built[2]
	var inn: Household = h["inn"]
	_no_food_but_the_hunters(w, h)
	_clear(w, inn.stores, inn.owner_key(), ["coin"])
	for pawn: Pawn in people["inn"]:
		_clear(w, pawn.inventory, inn.owner_key(), ["coin"])
	w.create_items(inn.stores, "coin", 2, inn.owner_key(), "test")
	for s in w.market.settlements():
		inn.known_boards[str(s)] = {"day": 0, "offered": {}}
	HouseholdPlanner.plan_all(w)
	check(float(inn.plan["food"]["urgency"]) >= HouseholdPlanner.TRIP_URGENCY, "starving: %.2f" % inn.plan["food"]["urgency"])
	assert_false(HouseholdPlanner._bids_for_food(inn.plan), "2f is short of any lot of food")
	var venison: Dictionary = {}
	for entry: Dictionary in inn.plan["shopping"]:
		if entry["item"] == "venison_smoked":
			venison = entry
	assert_false(venison.is_empty(), "venison to buy at the hunter's counter")
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.Shopping.new().offer(AIContext.new(w, people["inn"][0], w.clock.tick, {}, {}))
	var take: Dictionary = {}
	for a: Dictionary in offer.get("actions", []):
		if a["type"] == "take" and a.get("item", "") == "coin":
			take = a
	assert_eq(int(take.get("qty", 0)), 2, "with the 2f it has")


## A household that buys half its food as bread, in a dearth with no ready food anywhere, bids
## for grain with all of it the next day: its bread bid, never filled, took its whole purse, and
## the grain the lord's barn sold went to others (the town's smith on seed 15, step 15c).
func test_no_bread_anywhere_means_grain_for_all_of_it_the_next_day() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var smith: Household = h["smith"]
	var hunter: Household = h["hunter"]
	_no_food_but_the_hunters(w, h)
	_clear(w, hunter.stores, hunter.owner_key(), ["venison_smoked"])
	for s in w.market.settlements():
		smith.known_boards[str(s)] = {"day": 0, "offered": {}}  # no board known to sell food
	HouseholdPlanner.plan_all(w)
	check(float(smith.plan["food"]["urgency"]) >= HouseholdPlanner.TRIP_URGENCY, "starving: %.2f" % smith.plan["food"]["urgency"])
	var items: Array = (smith.plan["orders"]["buy"] as Array).map(func(o: Dictionary) -> String: return str(o["item"]))
	assert_true(items.has("bread"), "half its food as bread at first: %s" % [items])
	assert_true(bool(smith.plan.get("no_ready_food", false)), "no ready food to be had anywhere")
	w.clock.tick += SimClock.TICKS_PER_DAY
	HouseholdPlanner.plan_all(w)
	items = (smith.plan["orders"]["buy"] as Array).map(func(o: Dictionary) -> String: return str(o["item"]))
	assert_false(items.has("bread"), "no bread bid the next day: %s" % [items])
	assert_true(items.has("grain"), "grain for all of it: %s" % [items])


## The lord's feast grain (Feasts.plan_eve) isn't the manor's own food: no ready food is bought
## in its place, and the manor short of food still buys its own (the survey's seed 5-8 lane
## broke on the feast's bid, which has no bid multiple).
func test_the_feast_grain_isnt_made_up_with_ready_food() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var manor: Household = h["manor"]
	_no_food_but_the_hunters(w, h)
	HouseholdPlanner.plan_all(w)
	manor.plan["orders"]["buy"] = [{"item": "grain", "qty": 50 * KG, "price": 0.002, "feast": true}]
	w.market.cancel(manor.settlement, manor.owner_key())
	w.market.post(w, manor.settlement, "bid", manor.owner_key(), "grain", 50 * KG, 0.002)
	manor.plan["orders"]["left_f"] = 0.0
	HouseholdPlanner.plan_shopping(w, manor)
	for entry: Dictionary in manor.plan["shopping"]:
		assert_false(HouseholdPlanner.READY_FOOD.has(str(entry["item"])) and not entry.get("comfort", false),
			"no %s for the feast's grain" % entry["item"])
	check(float(manor.plan["food"]["urgency"]) >= HouseholdPlanner.TRIP_URGENCY, "the manor short of food: %.2f" % manor.plan["food"]["urgency"])
	manor.plan["orders"]["left_f"] = 20.0
	HouseholdPlanner.plan_shopping(w, manor)
	var venison := false
	for entry: Dictionary in manor.plan["shopping"]:
		venison = venison or entry["item"] == "venison_smoked"
	assert_true(venison, "its own meals, with its own coin")


## The woodward counts its fuel like everyone else (D36), its chopping block's firewood and
## logs too; with none anywhere it rations, bids for firewood and gathers deadwood.
func test_the_woodward_plans_its_own_fuel() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var ww: Household = built[1]["woodward"]
	var people: Dictionary = built[2]
	var key := ww.owner_key()
	var block := JobScripts.household_station(w, ww.id, "chopping_block")
	assert_near(float(ww.plan["fuel"]["urgency"]), 0.0, 0.001, "40 firewood and 6 logs")
	_clear(w, ww.stores, key, ["firewood"])
	_clear(w, block.pile, key, ["firewood", "log"])
	w.create_items(block.pile, "log", 2, key, "test")
	var plan := HouseholdPlanner.plan_household(w, ww)
	assert_near(HouseholdPlanner.woodward_wood(w, ww), 10.0, 0.001, "two logs split into 10 bundles, with the head's axe")
	assert_near(float(plan["fuel"]["have"]), 10.0 + _hearth_units(w, ww), 0.01)
	assert_near(float(plan["fuel"]["urgency"]), 0.0, 0.001, "two logs to split: 10 bundles, 4 days")
	_clear(w, block.pile, key, ["log"])
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	check(float(ww.plan["fuel"]["urgency"]) >= 0.5, "no wood at all: %.2f" % ww.plan["fuel"]["urgency"])
	assert_true(bool(ww.plan["fuel"]["ration"]), "it lets the hearth go out between meals")
	var bid := 0
	for o: Dictionary in ww.plan["orders"]["buy"]:
		if o["item"] == "firewood":
			bid += int(o["qty"])
	check(bid > 0, "it bids for firewood")
	w.clock.tick = 9 * SimClock.TICKS_PER_HOUR
	w.deadwood[ww.home_tile + Vector2i(6, -4)] = 4  # none has fallen yet on the first day
	var offer := HouseholdJobs.Deadwood.new().offer(AIContext.new(w, people["woodward"][0], w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "it gathers deadwood")


func _hearth_units(w: WorldState, h: Household) -> float:
	var units := 0.0
	for s in w.stations_of("hearth"):
		if s.household_id == h.id:
			units += s.fuel_hours / w.content.workstation("hearth").fuel_hours_per_unit
	return units


## Winter's fuel is laid in over summer and autumn (D46): on the nth of those 8 days, n eighths of
## what winter's hearths burn (twice the daily need, 4 days), all of it by winter's start.
func test_winter_fuel_is_laid_in_over_summer_and_autumn() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var day := SimClock.TICKS_PER_DAY
	var season := SimClock.DAYS_PER_SEASON * day
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR  # spring
	assert_near(HouseholdPlanner.winter_stock(w, 2.5), 0.0, 0.0001, "not in spring")
	w.clock.tick = season + 8 * SimClock.TICKS_PER_HOUR  # the first day of summer
	assert_near(HouseholdPlanner.winter_stock(w, 2.5), 20.0 / 8.0, 0.0001, "an eighth on summer's first day")
	w.clock.tick = 2 * season + 3 * day + 8 * SimClock.TICKS_PER_HOUR  # autumn's last day
	assert_near(HouseholdPlanner.winter_stock(w, 2.5), 20.0, 0.0001, "all of winter's 20 bundles by its start")
	w.clock.tick = 3 * season + 8 * SimClock.TICKS_PER_HOUR
	assert_near(HouseholdPlanner.winter_stock(w, 2.5), 0.0, 0.0001, "none to buy in winter")
	var smith: Household = built[1]["smith"]
	var bid_in := func(at: int) -> int:
		w.clock.tick = at
		smith.plan = HouseholdPlanner.plan_household(w, smith)
		var qty := 0
		for o: Dictionary in smith.plan["orders"]["buy"]:
			if o["item"] == "firewood":
				qty += int(o["qty"])
		return qty
	var spring: int = bid_in.call(3 * day + 8 * SimClock.TICKS_PER_HOUR)
	var summer: int = bid_in.call(season + 3 * day + 8 * SimClock.TICKS_PER_HOUR)
	check(summer > spring, "buys toward winter in summer: %d bundles bid, %d in spring" % [summer, spring])


## The woodward's long days (D47): from summer to the end of autumn, while firewood is dear on a
## board and his stock is below his stock space, his household works 2 hours longer.
func test_the_woodward_works_long_days_while_firewood_is_dear() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var ww: Household = built[1]["woodward"]
	var cutter: Pawn = built[2]["woodward"][0]
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.4
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR
	assert_false(HouseholdPlanner.long_days(w, ww), "not in spring")
	w.clock.tick = SimClock.DAYS_PER_SEASON * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	assert_true(HouseholdPlanner.long_days(w, ww), "summer, firewood dear, his stock low")
	assert_false(HouseholdPlanner.long_days(w, built[1]["smith"]), "only the woodward's household")
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_true(bool(ww.plan["long_days"]))
	var normal := AIContext.WORK_START + AIContext.WORK_HOURS * cutter.trait_multiplier(w.content, "work_day_mult")
	assert_near(AIContext.new(w, cutter, w.clock.tick, {}, {}).work_end(), normal + 2.0, 0.0001, "two hours longer")
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.25
	assert_false(HouseholdPlanner.long_days(w, ww), "at its base price on both boards")
	(w.market.boards["hamlet"]["reference"] as Dictionary)["firewood"] = 0.4
	w.create_items(ww.stores, "firewood", 400, ww.owner_key(), "test")
	assert_false(HouseholdPlanner.long_days(w, ww), "his stock space full")
