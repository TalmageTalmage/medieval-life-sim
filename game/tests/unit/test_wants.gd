extends TestCase
## Wants (GDD §C3, D30; step 14e2): a savings target of 4 days of food spending (x2 if Greedy)
## with the dues due in 8 days and loans owed on top, tools mended or replaced at 40% once it's
## met (a mend when a smith could do it now, D53), and spending on wants beyond twice its food
## part. With wants off, Phase 1's comforts.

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


## Leaves the household exactly `coin` farthings, at home.
func _set_coin(household: Household, coin: int) -> void:
	var key := household.owner_key()
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for inv in inventories:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.owner == key and stack.item_id == "coin":
				w.destroy_items(inv, stack, stack.quantity, "test")
	if coin > 0:
		w.create_items(household.stores, "coin", coin, key, "test")


func _food_part(household: Household, plan: Dictionary) -> float:
	return HouseholdPlanner.SAVINGS_FOOD_DAYS * int(plan["members"]) * Labour.day_food_f(w, household) \
		* HouseholdPlanner._head_multiplier(w, household, "savings_mult")


## Leaves the smith exactly `n` charcoal of its own, on its forge (none at home).
func _smith_charcoal(n: int) -> void:
	var smith: Household = h["smith"]
	var key := smith.owner_key()
	var forge := JobScripts.household_station(w, smith.id, "forge")
	for inv: Inventory in [smith.stores, forge.pile]:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.owner == key and stack.item_id == "charcoal":
				w.destroy_items(inv, stack, stack.quantity, "test")
	if n > 0:
		w.create_items(forge.pile, "charcoal", n, key, "test")


## The household's own stacks of a tool, at home and on its people.
func _tools(household: Household, item_id: String) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for inv in inventories:
		for stack: ItemStack in inv.stacks:
			if stack.item_id == item_id and stack.owner == household.owner_key():
				out.append(stack)
	return out


## Destroys one of the household's stacks, wherever it's kept (at home or on its people).
func _destroy(household: Household, stack: ItemStack) -> void:
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for inv in inventories:
		if inv.find(stack.id) != null:
			w.destroy_items(inv, stack, stack.quantity, "test")
			return


func _tool_entry(plan: Dictionary, stack: ItemStack) -> Dictionary:
	for tool: Dictionary in plan["tools"]:
		if int(tool["stack"]) == stack.id:
			return tool
	return {}


func test_the_savings_target_is_four_days_of_food() -> void:
	assert_true(WorldState.new(2).wants, "on in a new world (D50)")
	_village()
	var smith: Household = h["smith"]
	var plan := HouseholdPlanner.plan_household(w, smith)
	var aside := 0.0
	for due: Dictionary in plan["coin"]["dues"]:
		if int(due["in_days"]) <= HouseholdPlanner.DUES_AHEAD_DAYS:
			aside += int(due["amount_f"])
	var food := _food_part(smith, plan)
	assert_near(food, 4.0 * 3 * Labour.day_food_f(w, smith), 0.001, "4 days of food for three")
	check(food > 0.0, "the smith buys its food")
	assert_near(float(plan["coin"]["savings_target"]), food + aside, 0.001)
	assert_near(float(plan["coin"]["wants_above"]), 2.0 * food + aside, 0.001, "wants beyond twice the food part")
	w.wants = false
	var comforts := HouseholdPlanner.plan_household(w, smith)
	check(float(comforts["coin"]["savings_target"]) > 2.0 * float(plan["coin"]["savings_target"]),
		"well below the comforts' half year of coin costs (%.0f against %.0f)" % [float(plan["coin"]["savings_target"]),
		float(comforts["coin"]["savings_target"])])
	assert_near(float(comforts["coin"]["wants_above"]), float(comforts["coin"]["savings_target"]), 0.001,
		"the comforts spend beyond the target itself")


func test_greedy_saves_twice_the_food_and_dues_and_loans_go_on_top() -> void:
	_village()
	var smith: Household = h["smith"]
	var head: Pawn = w.people[smith.member_ids[0]]
	head.traits = PackedStringArray()
	smith.dues = []
	var plain := HouseholdPlanner.plan_household(w, smith)
	var food := float(plain["coin"]["savings_target"])
	assert_near(food, 4.0 * 3 * Labour.day_food_f(w, smith), 0.001, "no dues, no loans: food alone")
	head.traits = PackedStringArray(["greedy"])
	assert_near(float(HouseholdPlanner.plan_household(w, smith)["coin"]["savings_target"]), 2.0 * food, 0.001, "Greedy: x2")
	head.traits = PackedStringArray()
	var day := w.clock.day_index()
	smith.dues = [{"what": "Rent", "amount_f": 16, "due_day_of_year": day % SimClock.DAYS_PER_YEAR + 1 + 5},
		{"what": "Lease", "amount_f": 30, "due_day_of_year": day % SimClock.DAYS_PER_YEAR + 1 + 12}]
	w.loans[999] = {"id": 999, "lender": (h["shop"] as Household).id, "borrower": smith.id, "amount_f": 20, "day": day,
		"due_day": day + Credit.DUE_DAYS, "repaid_f": 5}
	var plan := HouseholdPlanner.plan_household(w, smith)
	assert_near(float(plan["coin"]["savings_target"]), food + 16 + 15, 0.001,
		"the rent due in 5 days and the 15f still owed on a loan; not the lease due in 12")
	assert_near(float(plan["coin"]["wants_above"]), 2.0 * food + 16 + 15, 0.001)


func test_wants_are_spent_beyond_twice_the_food_part() -> void:
	_village()
	var smith: Household = h["smith"]
	assert_true(Shops.is_market_day(w), "day 0 is a market day")
	var key := smith.owner_key()
	w.market.cancel(smith.settlement, key)  # the bids of the world's first plan
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	smith.plan["orders"]["buy"] = []
	var above := float(smith.plan["coin"]["wants_above"]) + float(smith.plan["coin"].get("tools_f", 0.0))
	var mult := HouseholdPlanner._head_multiplier(w, smith, "comfort_spend_mult")
	_set_coin(smith, floori(above))
	HouseholdPlanner.plan_comforts(w, smith)
	assert_near(float(smith.plan["comforts"]["budget"]), 0.0, 0.001, "nothing to spend at twice the food part")
	_set_coin(smith, floori(above) + 40)
	HouseholdPlanner.plan_comforts(w, smith)
	var budget := float(smith.plan["comforts"]["budget"])
	assert_near(budget, (floori(above) + 40 - above) * HouseholdPlanner.COMFORT_SHARE * mult, 0.001, "half of what's beyond")
	# Its bids still open on the board keep their coin back.
	w.market.post(w, smith.settlement, "bid", key, "grain", 5000, 0.0008)
	smith.plan["orders"]["buy"] = [{"item": "grain", "qty": 5000, "price": 0.0008}]
	HouseholdPlanner.plan_comforts(w, smith)
	assert_near(float(smith.plan["comforts"]["budget"]), budget - 4.0 * HouseholdPlanner.COMFORT_SHARE * mult, 0.001,
		"4f of grain bid for, kept back")


func test_tools_are_mended_at_forty_percent_once_savings_are_met() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	check(not sickles.is_empty(), "the farm has a sickle")
	var max_d := w.content.item("sickle").max_durability
	for stack in sickles:
		stack.durability = roundi(max_d * 0.35)
	var worst := sickles[0]
	for stack in sickles:
		if stack.id < worst.id:
			worst = stack  # of equals, the lowest id first
	_set_coin(farm, 2000)
	_smith_charcoal(1)  # a smith who could mend it now (D53)
	var plan := HouseholdPlanner.plan_household(w, farm)
	var tool := _tool_entry(plan, worst)
	assert_true(bool(tool["replace"]), "at 35%, with coin beyond its savings: mended")
	assert_true(bool(tool.get("wanted", false)), "a want, not a need")
	var mended := 0
	for t: Dictionary in plan["tools"]:
		if t["item"] == "sickle" and bool(t["replace"]):
			mended += 1
	assert_eq(mended, 1, "one of each kind a day")
	assert_near(float(plan["coin"]["tools_f"]), float(Services.REPAIR_FEE_F), 0.001, "its fee kept from its wants")
	farm.plan = plan
	HouseholdPlanner.plan_shopping(w, farm)
	assert_true((farm.plan["repairs"] as Array).has(worst.id), "taken to the smith")
	# Without coin beyond its savings it waits for 20%.
	_set_coin(farm, 0)
	plan = HouseholdPlanner.plan_household(w, farm)
	assert_false(bool(_tool_entry(plan, worst)["replace"]), "no coin to spare: kept")
	worst.durability = roundi(max_d * 0.15)
	plan = HouseholdPlanner.plan_household(w, farm)
	assert_true(bool(_tool_entry(plan, worst)["replace"]), "below 20% it's a need, coin or not")
	# With the comforts, 35% waits for 20% too.
	worst.durability = roundi(max_d * 0.35)
	_set_coin(farm, 2000)
	w.wants = false
	plan = HouseholdPlanner.plan_household(w, farm)
	assert_false(bool(_tool_entry(plan, worst)["replace"]), "comforts: kept until 20%")


## D53 a: a want waits until a smith could mend the tool now (charcoal at its forge or home); so
## does a need (D55 a), staying at home in use; a tool past mending is bought, charcoal or not.
func test_a_wanted_mend_waits_for_a_smith_with_charcoal() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	var max_d := w.content.item("sickle").max_durability
	for stack in sickles:
		stack.durability = roundi(max_d * 0.35)
	_set_coin(farm, 2000)
	_smith_charcoal(0)
	var smith: Household = h["smith"]
	assert_false(Services.ready_to_repair(w, smith), "no charcoal at the forge or at home")
	var plan := HouseholdPlanner.plan_household(w, farm)
	for tool: Dictionary in plan["tools"]:
		if tool["item"] == "sickle":
			assert_false(bool(tool["replace"]), "the want waits")
	assert_near(float(plan["coin"].get("tools_f", 0.0)), 0.0, 0.001, "nothing kept for it")
	w.create_items(smith.stores, "charcoal", 1, smith.owner_key(), "test")
	assert_true(Services.ready_to_repair(w, smith), "a bundle at home will do")
	plan = HouseholdPlanner.plan_household(w, farm)
	var mended := 0
	for tool: Dictionary in plan["tools"]:
		if tool["item"] == "sickle" and bool(tool["replace"]):
			mended += 1
	assert_eq(mended, 1, "now it goes")
	_smith_charcoal(0)
	for stack in sickles:
		stack.durability = roundi(max_d * 0.15)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_true((farm.plan["repairs"] as Array).is_empty(), "below 20% it's a need, but it waits at home too (D55)")
	_smith_charcoal(1)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_eq((farm.plan["repairs"] as Array).size(), 1, "one goes once the smith has a bundle for it")


func test_a_tool_past_mending_is_replaced_at_forty_percent() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	var max_d := w.content.item("sickle").max_durability
	for stack in sickles:
		stack.max_durability = roundi(max_d * 0.45)  # repaired too often: past mending
		stack.durability = roundi(max_d * 0.35)
	_set_coin(farm, 2000)
	_smith_charcoal(0)  # a new one is bought, whether or not the smith could mend
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	var bought := 0
	for entry: Dictionary in farm.plan["shopping"]:
		if entry["item"] == "sickle":
			bought += int(entry["qty"])
	assert_eq(bought, 1, "a new sickle bought, the old one kept as a spare")
	check(float(farm.plan["coin"]["tools_f"]) > 40.0, "its price kept from its wants")
	# A good one besides: nothing to buy.
	w.create_items(farm.stores, "sickle", 1, farm.owner_key(), "test")
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	for entry: Dictionary in farm.plan["shopping"]:
		check(entry["item"] != "sickle", "a good sickle besides: none bought")


func test_wants_switch_kept_in_the_save() -> void:
	_village()
	w.wants = false
	assert_false(WorldState.from_save_state(w.get_save_state()).wants)
	w.wants = true
	assert_true(WorldState.from_save_state(w.get_save_state()).wants, "kept in the save")
	var old := w.get_save_state()
	old.erase("wants")
	assert_true(WorldState.from_save_state(old).wants, "a save from before 14e2: on, as in a new world")


## The review of #9, finding 2: a worn-out tool kept as a spare (past mending) doesn't stop the
## working one being mended at 40%, and a mend is chosen over a new tool.
func test_a_worn_out_spare_doesnt_block_the_mend() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	assert_eq(sickles.size(), 2, "the farm keeps two sickles")
	var max_d := w.content.item("sickle").max_durability
	var old := sickles[0] if sickles[0].id < sickles[1].id else sickles[1]
	var working := sickles[1] if old == sickles[0] else sickles[0]
	old.max_durability = roundi(max_d * 0.45)  # past mending
	old.durability = 0
	working.durability = roundi(max_d * 0.35)
	_set_coin(farm, 2000)
	_smith_charcoal(2)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_true((farm.plan["repairs"] as Array).has(working.id), "the working sickle is mended")
	for entry: Dictionary in farm.plan["shopping"]:
		check(entry["item"] != "sickle", "and no new one bought")
	# Equally worn, the old one past mending: still a mend, not a new sickle.
	old.durability = roundi(max_d * 0.39)
	working.durability = roundi(max_d * 0.395)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_true((farm.plan["repairs"] as Array).has(working.id), "the mendable one is mended")
	for entry: Dictionary in farm.plan["shopping"]:
		check(entry["item"] != "sickle", "4f, not a new sickle")


## Finding 3: what a needed tool will cost is kept from the wants.
func test_a_needed_tool_is_paid_for_before_the_wants() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	var max_d := w.content.item("sickle").max_durability
	for i in range(1, sickles.size()):
		_destroy(farm, sickles[i])
	var only := sickles[0]
	only.max_durability = roundi(max_d * 0.45)  # past mending
	only.durability = roundi(max_d * 0.1)
	_set_coin(farm, 2000)
	w.market.cancel(farm.settlement, farm.owner_key())
	var plan := HouseholdPlanner.plan_household(w, farm)
	var price := w.price_of("sickle", farm.settlement) * Shops.RETAIL_MARKUP * 1.2
	assert_near(float(plan["coin"]["tools_f"]), price, 0.01, "the new sickle's price kept back")
	farm.plan = plan
	farm.plan["orders"]["buy"] = []
	HouseholdPlanner.plan_comforts(w, farm)
	var with_need := float(farm.plan["comforts"]["budget"])
	farm.plan["coin"]["tools_f"] = 0.0
	HouseholdPlanner.plan_comforts(w, farm)
	assert_near(float(farm.plan["comforts"]["budget"]) - with_need,
		price * HouseholdPlanner.COMFORT_SHARE * HouseholdPlanner._head_multiplier(w, farm, "comfort_spend_mult"), 0.01,
		"the wants spend that much less")


## D63: in summer and autumn the coin for winter's firewood still to buy is kept from the wants
## (needs before wants, as D55 for tools); not in spring, nor for the woodward, who makes his own.
func test_winter_fuel_is_paid_for_before_the_wants() -> void:
	_village()
	var smith: Household = h["smith"]
	var key := smith.owner_key()
	_set_coin(smith, 2000)
	w.market.cancel(smith.settlement, key)
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	assert_near(HouseholdPlanner.winter_fuel_f(w, smith, smith.plan), 0.0, 0.0001, "spring: nothing kept for winter yet")
	w.clock.tick = SimClock.DAYS_PER_SEASON * SimClock.TICKS_PER_DAY + 5 * SimClock.TICKS_PER_HOUR  # summer's first day
	assert_true(Shops.is_market_day(w), "a market day")
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	smith.plan["orders"]["buy"] = []
	var fuel: Dictionary = smith.plan["fuel"]
	var daily := float(fuel["daily"])
	var want := (daily * HouseholdPlanner.FUEL_BUY_DAYS + daily * 2.0 * SimClock.DAYS_PER_SEASON - float(fuel["have"])) \
		* w.price_of("firewood", smith.settlement)
	check(want > 0.0, "short of winter's fuel: %.2ff" % want)
	assert_near(HouseholdPlanner.winter_fuel_f(w, smith, smith.plan), want, 0.0001, "all of winter's still to buy")
	HouseholdPlanner.plan_comforts(w, smith)
	var with_need := float(smith.plan["comforts"]["budget"])
	smith.plan["fuel"]["have"] = 1000.0  # winter's fuel in
	assert_near(HouseholdPlanner.winter_fuel_f(w, smith, smith.plan), 0.0, 0.0001)
	HouseholdPlanner.plan_comforts(w, smith)
	assert_near(float(smith.plan["comforts"]["budget"]) - with_need,
		want * HouseholdPlanner.COMFORT_SHARE * HouseholdPlanner._head_multiplier(w, smith, "comfort_spend_mult"), 0.01,
		"the wants spend that much less")
	var ww: Household = h["woodward"]
	assert_near(HouseholdPlanner.winter_fuel_f(w, ww, HouseholdPlanner.plan_household(w, ww)), 0.0, 0.0001, "not the woodward")


## Finding 4: a mend that would leave the tool's maximum below half a new one's isn't a want: it
## waits for the need at 20%, and nothing is bought.
func test_a_last_mend_waits_for_the_need() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var sickles := _tools(farm, "sickle")
	var max_d := w.content.item("sickle").max_durability
	for stack in sickles:
		stack.max_durability = roundi(max_d * 0.6)  # mended to 0.48 of a new one's
		stack.durability = roundi(max_d * 0.35)
	_set_coin(farm, 2000)
	_smith_charcoal(4)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_true((farm.plan["repairs"] as Array).is_empty(), "no mend for a few uses")
	for entry: Dictionary in farm.plan["shopping"]:
		check(entry["item"] != "sickle", "and no new sickle")
	for stack in sickles:
		stack.max_durability = roundi(max_d * 0.7)  # mended to 0.56: worth it
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	HouseholdPlanner.plan_shopping(w, farm)
	assert_eq((farm.plan["repairs"] as Array).size(), 1, "a mend that leaves room is still a want")


## Finding 6: what tools take is kept from what a household lends and pays in wages.
func test_tool_coin_isnt_lent() -> void:
	_village()
	var smith: Household = h["smith"]
	_set_coin(smith, 2000)
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	smith.plan["coin"]["tools_f"] = 0.0
	var lendable := Credit.lendable_f(w, smith)
	var wages := Labour._spare_f(w, smith)
	smith.plan["coin"]["tools_f"] = 60.0
	assert_eq(Credit.lendable_f(w, smith), lendable - 60, "not lent")
	assert_near(Labour._spare_f(w, smith), wages - 60.0, 0.001, "nor paid in wages")


## Finding 7: a due on its day is owed (plan["owed"]), not counted again in the savings target.
func test_a_due_today_is_counted_once() -> void:
	_village()
	var smith: Household = h["smith"]
	var day := w.clock.day_index()
	smith.dues = []
	var food := float(HouseholdPlanner.plan_household(w, smith)["coin"]["savings_target"]) - Credit.owed_f(w, smith)
	smith.dues = [{"what": "Rent", "amount_f": 16, "due_day_of_year": day % SimClock.DAYS_PER_YEAR + 1, "to": "steward"}]
	var plan := HouseholdPlanner.plan_household(w, smith)
	assert_eq((plan["owed"] as Array).size(), 1, "owed from its day")
	assert_near(float(plan["coin"]["savings_target"]) - Credit.owed_f(w, smith), food, 0.001, "and not in the savings target too")
