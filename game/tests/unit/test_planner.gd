extends TestCase
## The household planner (GDD §10, §33).

const KG := 1000
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")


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
	# Before the boards have history: its own 4 days of fuel plus half its stock space.
	assert_eq(woodward.plan["targets"], {"firewood": 10 + 200, "plank": 10, "charcoal": 15, "arrow": 8})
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


func test_wants_savings_are_4_days_of_food() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var smith: Household = built[1]["smith"]
	var farm: Household = built[1]["h_farmer"]
	var smith_day := HouseholdPlanner.food_spending_per_day(w, smith, 3)
	var bread := w.content.item("bread")
	var expected := 3 * 2 * (0.5 * w.price_of("bread", smith.settlement) * bread.units_per_display_unit() / bread.meals
		+ 0.5 * HouseholdPlanner.pottage_meal_cost(w, smith.settlement))
	assert_near(smith_day, expected, 0.0001, "half bread, half pottage, for those who buy their food")
	assert_near(float(smith.plan["coin"]["savings_target"]), smith_day * 4.0, 0.01, "4 days of it (no Greedy head)")
	assert_near(HouseholdPlanner.food_spending_per_day(w, farm, 2), 2 * 2 * HouseholdPlanner.pottage_meal_cost(w, farm.settlement),
		0.0001, "farmers cook their grain")


func test_tools_below_40_percent_go_once_savings_are_met() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var smith: Household = built[1]["smith"]
	var knife: ItemStack = null
	for pawn_id in smith.member_ids:
		for stack in (w.people[pawn_id] as Pawn).inventory.stacks:
			if stack.item_id == "knife" and knife == null:
				knife = stack
	for stack in smith.stores.stacks:
		if stack.item_id == "knife" and knife == null:
			knife = stack
	assert_true(knife != null, "the smith's household has a knife")
	knife.durability = int(knife.max_durability * 0.3)
	w.create_items(smith.stores, "coin", 500, smith.owner_key(), "test")
	var plan := HouseholdPlanner.plan_household(w, smith)
	var flagged := false
	for tool: Dictionary in plan["tools"]:
		if int(tool["stack"]) == knife.id:
			flagged = bool(tool["replace"])
	assert_true(flagged, "30%, savings met: mended or replaced")
	for stack: ItemStack in smith.stores.stacks.duplicate():
		if stack.item_id == "coin":
			w.destroy_items(smith.stores, stack, stack.quantity, "test")
	for pawn_id in smith.member_ids:
		var inv := (w.people[pawn_id] as Pawn).inventory
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "coin":
				w.destroy_items(inv, stack, stack.quantity, "test")
	plan = HouseholdPlanner.plan_household(w, smith)
	for tool: Dictionary in plan["tools"]:
		if int(tool["stack"]) == knife.id:
			assert_false(bool(tool["replace"]), "no coin: kept until 20%")
