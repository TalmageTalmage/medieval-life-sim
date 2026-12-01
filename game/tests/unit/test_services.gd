extends TestCase
## Shops, services and dues (GDD §9.2, §25, §34): counter sales, the inn, repairs,
## the tenant baker's fees, rent and arrears, the lord's share, the manor's keep, the
## lord's grain reserve, and the smith at work.

const KG := 1000
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR  # 10:00 on day 1, shops open


func _hold(p: Pawn) -> void:
	p.ai_enabled = false
	JobSystem.abort(w, p)


## Runs the pawn's queue to the end (or a limit) and returns its last failure.
func _run(p: Pawn, actions: Array, limit: int = 3000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func _give_coin(p: Pawn, amount: int) -> void:
	w.create_items(p.inventory, "coin", amount, p.owner_key(), "test")


func test_buying_bread_at_the_counter() -> void:
	_village()
	var baker: Household = h["t_baker"]
	var buyer: Pawn = people["smith"][1]
	_hold(buyer)
	w.create_items(baker.stores, "bread", 20, baker.owner_key(), "test")
	buyer.tile = baker.home_tile
	_give_coin(buyer, 20)
	assert_true(Shops.is_open(w, baker), "the bakers are home in working hours")
	var unit := Shops.unit_price(w, baker, buyer, "bread")
	var greedy := Market.head(w, baker.owner_key()).trait_multiplier(w.content, "ask_price_mult")
	var factor := OpinionSystem.price_factor(w, Market.head(w, baker.owner_key()), buyer)
	assert_near(unit, 1.1 * 1.25 * greedy * factor, 0.0001, "1.25x the reference, by trait and opinion")
	var bread_before := baker.stores.count("bread", baker.owner_key())
	var coin_before := baker.stores.count("coin", baker.owner_key())
	assert_eq(Shops.buy(w, buyer, baker, "bread", 4, 2.0), "")
	assert_eq(buyer.inventory.count("bread", buyer.owner_key()), 4)
	assert_eq(baker.stores.count("bread", baker.owner_key()), bread_before - 4)
	assert_eq(baker.stores.count("coin", baker.owner_key()), coin_before + roundi(4 * unit))
	assert_eq(baker.sold_since("bread", 0), 4, "the bakers note what they sold")
	assert_eq(Shops.buy(w, buyer, baker, "bread", 4, 0.5), "too dear")


func test_a_shop_is_shut_out_of_hours_or_with_nobody_there() -> void:
	_village()
	var shop: Household = h["shop"]
	assert_true(Shops.is_open(w, shop))
	for pawn_id in shop.member_ids:
		(w.people[pawn_id] as Pawn).tile = Vector2i(300, 120)  # out on the road
	assert_false(Shops.is_open(w, shop), "nobody minding it")
	for pawn_id in shop.member_ids:
		(w.people[pawn_id] as Pawn).tile = shop.home_tile
	w.clock.tick = 18 * SimClock.TICKS_PER_HOUR
	assert_false(Shops.is_open(w, shop), "after 17:00")
	assert_true(Shops.is_open(w, h["inn"]), "the inn serves until 21:00")


func test_a_meal_at_the_inn() -> void:
	_village()
	var inn: Household = h["inn"]
	w.create_items(inn.stores, "pottage", 6, inn.owner_key(), "test")
	var guest: Pawn = people["carter"][0]
	_hold(guest)
	for pawn_id in inn.member_ids:
		_hold(w.people[pawn_id])  # the inn's own people stay put (no coin taken out for shopping)
	guest.tile = inn.home_tile
	guest.hunger = 30.0
	_give_coin(guest, 2)
	var coin_before := inn.stores.count("coin", inn.owner_key())
	assert_eq(_run(guest, [{"type": "meal", "inn": inn.id}], 400), "")
	assert_near(guest.hunger, 80.0, 2.0, "a meal")
	assert_eq(inn.stores.count("coin", inn.owner_key()), coin_before + 2, "2f to the inn")
	assert_eq(guest.inventory.count("coin", guest.owner_key()), 0)


func test_a_tool_left_for_repair() -> void:
	_village()
	var smith: Household = h["smith"]
	var forge := JobScripts.household_station(w, smith.id, "forge")
	var farmer: Household = h["t_farm_a"]
	var robert: Pawn = people["t_farm_a"][0]
	_hold(robert)
	var sickle := w.create_items(robert.inventory, "sickle", 1, farmer.owner_key(), "test")[0]
	sickle.durability = 60
	robert.tile = forge.tile + Vector2i(0, 1)
	assert_eq(w.services.drop_off(w, robert, sickle.id, smith), "")
	assert_eq(w.services.waiting_for(smith.id).size(), 1)
	var edmund: Pawn = people["smith"][0]
	_hold(edmund)
	edmund.tile = forge.tile + Vector2i(1, 0)
	var offer := TradeJobs.Smith.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the smith takes it up")
	assert_eq(_run(edmund, offer["actions"]), "")
	assert_eq(sickle.max_durability, 480, "its maximum drops 20%")
	assert_eq(sickle.durability, 300, "+50% of the new maximum")
	var order: Dictionary = w.services.orders_of(farmer.owner_key())[0]
	assert_true(order["done"])
	assert_eq(w.services.collect(w, robert, int(order["id"])), "")
	assert_true(robert.inventory.find(sickle.id) != null, "the farmer has it back")
	assert_eq(w.ledger_problems.size(), 0)


func test_a_worn_tool_goes_to_the_smith_and_comes_back() -> void:
	_village()
	var farm: Household = h["t_farm_b"]
	var richard: Pawn = people["t_farm_b"][0]
	_hold(richard)
	var sickle: ItemStack = null
	for stack in farm.stores.stacks + richard.inventory.stacks:
		if stack.item_id == "sickle" and sickle == null:
			sickle = stack
	assert_true(sickle != null, "the farm has a sickle")
	sickle.durability = 50  # under 20%
	HouseholdPlanner.plan_all(w)
	assert_true((farm.plan["repairs"] as Array).has(sickle.id), "planned for repair")
	var MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
	var offer := MarketJobs.Repair.new().offer(AIContext.new(w, richard, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	var smith: Household = h["smith"]
	var smith_coin := smith.stores.count("coin", smith.owner_key())
	assert_eq(_run(richard, offer["actions"]), "")
	assert_eq(smith.stores.count("coin", smith.owner_key()), smith_coin + Services.REPAIR_FEE_F, "the fee paid")
	var order: Dictionary = w.services.orders_of(farm.owner_key())[0]
	w.services.repaired(int(order["stack"]))
	offer = MarketJobs.Repair.new().offer(AIContext.new(w, richard, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "repair:%d" % order["id"], "then fetches it back")
	assert_eq(_run(richard, offer["actions"]), "")
	assert_true(farm.stores.find(sickle.id) != null, "back in the farm's stores")
	assert_eq(w.services.repairs.size(), 0)


func test_a_tool_left_with_a_smith_who_is_gone_is_taken_back() -> void:
	_village()
	var smith: Household = h["smith"]
	var forge := JobScripts.household_station(w, smith.id, "forge")
	var farm: Household = h["t_farm_a"]
	var robert: Pawn = people["t_farm_a"][0]
	_hold(robert)
	var sickle := w.create_items(robert.inventory, "sickle", 1, farm.owner_key(), "test")[0]
	sickle.durability = 60
	robert.tile = forge.tile + Vector2i(0, 1)
	assert_eq(w.services.drop_off(w, robert, sickle.id, smith), "")
	var MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
	var offer := MarketJobs.Repair.new().offer(AIContext.new(w, robert, w.clock.tick, {}, {}))
	assert_true(offer.is_empty() or str(offer.get("tag", "")).begins_with("repair:stack"), "waiting for the smith")
	for pawn_id in smith.member_ids:
		w.kill(w.people[pawn_id], "test")
	assert_eq(Services.repairer(w, smith.settlement), null, "nobody left to mend tools")
	offer = MarketJobs.Repair.new().offer(AIContext.new(w, robert, w.clock.tick, {}, {}))
	var order: Dictionary = w.services.orders_of(farm.owner_key())[0]
	assert_eq(str(offer.get("tag", "")), "repair:%d" % order["id"], "the owner goes to take it back")
	assert_eq(_run(robert, offer["actions"]), "")
	assert_true(farm.stores.find(sickle.id) != null, "back in the farm's stores, unmended")
	assert_eq(sickle.durability, 60)
	assert_eq(w.services.repairs.size(), 0)


## A smith who can't mend it (no charcoal, D53): after 2 days the owner takes it back unmended,
## as from a smith whose household is gone; the fee stays paid.
func test_a_tool_left_unmended_two_days_is_taken_back() -> void:
	_village()
	var smith: Household = h["smith"]
	var forge := JobScripts.household_station(w, smith.id, "forge")
	var farm: Household = h["t_farm_a"]
	var robert: Pawn = people["t_farm_a"][0]
	_hold(robert)
	var sickle := w.create_items(robert.inventory, "sickle", 1, farm.owner_key(), "test")[0]
	sickle.durability = 60
	robert.tile = forge.tile + Vector2i(0, 1)
	assert_eq(w.services.drop_off(w, robert, sickle.id, smith), "")
	var order: Dictionary = w.services.orders_of(farm.owner_key())[0]
	var MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
	w.clock.tick += (Services.REPAIR_WAIT_DAYS - 1) * SimClock.TICKS_PER_DAY
	assert_true(Services.can_be_done(w, order), "a day later it still waits")
	var offer := MarketJobs.Repair.new().offer(AIContext.new(w, robert, w.clock.tick, {}, {}))
	assert_true(offer.is_empty() or str(offer.get("tag", "")).begins_with("repair:stack"), "waiting for the smith")
	w.clock.tick += SimClock.TICKS_PER_DAY
	assert_false(Services.can_be_done(w, order), "2 days unmended")
	assert_true(Services.repairer(w, smith.settlement) != null, "though the smith's household is still going")
	offer = MarketJobs.Repair.new().offer(AIContext.new(w, robert, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "repair:%d" % order["id"], "the owner goes to take it back")
	assert_eq(_run(robert, offer["actions"]), "")
	assert_true(farm.stores.find(sickle.id) != null, "back in the farm's stores, unmended")
	assert_eq(sickle.durability, 60)
	assert_eq(w.services.repairs.size(), 0)
	order["done"] = true
	assert_true(Services.can_be_done(w, order), "a mended tool is collected, however long it waited")
	assert_eq(w.ledger_problems.size(), 0)


## D55 a: a tool below 20% goes to the smith only while he has room for it (charcoal beyond the
## tools waiting at his forge and those planned before it today); until then it stays at home.
## The review of #9, finding 5: two households don't count on the same bundle.
func test_a_needed_mend_waits_for_a_smith_with_room() -> void:
	_village()
	var smith: Household = h["smith"]
	var forge := JobScripts.household_station(w, smith.id, "forge")
	var key := smith.owner_key()
	var farms: Array[Household] = [h["t_farm_a"], h["t_farm_b"]]
	var worn := {}
	for farm in farms:
		for stack in farm.stores.stacks:
			if stack.item_id == "sickle" and not worn.has(farm.id):
				stack.durability = 50  # under 20%
				worn[farm.id] = stack.id
	assert_eq(worn.size(), 2, "both farms have a sickle at home")
	for inv: Inventory in [smith.stores, forge.pile]:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.owner == key and stack.item_id == "charcoal":
				w.destroy_items(inv, stack, stack.quantity, "test")
	assert_eq(Services.repair_room(w, smith), 0, "no charcoal: no room")
	HouseholdPlanner.plan_all(w)
	for farm in farms:
		assert_false((farm.plan["repairs"] as Array).has(worn[farm.id]), "it stays at home, in use")
	w.create_items(forge.pile, "charcoal", 1, key, "test")
	assert_eq(Services.repair_room(w, smith), 1)
	HouseholdPlanner.plan_all(w)
	var going := 0
	for farm in farms:
		going += (farm.plan["repairs"] as Array).size()
	assert_eq(going, 1, "one bundle: one of the two sickles goes")
	var robert: Pawn = people["t_farm_a"][0]
	_hold(robert)
	var sickle := w.create_items(robert.inventory, "sickle", 1, h["t_farm_a"].owner_key(), "test")[0]
	sickle.durability = 60
	robert.tile = forge.tile + Vector2i(0, 1)
	assert_eq(w.services.drop_off(w, robert, sickle.id, smith), "")
	assert_eq(Services.repair_room(w, smith), 0, "a tool waiting at the forge takes the bundle")


func test_a_household_with_no_food_and_no_coin_is_given_alms() -> void:
	_village()
	var smith: Household = h["smith"]
	for stack in smith.stores.stacks.duplicate():
		if stack.item_id in ["grain", "coin", "bread"]:
			w.destroy_items(smith.stores, stack, stack.quantity, "test")
	for pawn_id in smith.member_ids:
		var p: Pawn = w.people[pawn_id]
		for stack in p.inventory.stacks.duplicate():
			if stack.item_id in ["coin", "grain", "bread"]:
				w.destroy_items(p.inventory, stack, stack.quantity, "test")
	var lord := Ownership.faction(StartingVillage.BARONY)
	var barn := HouseholdPlanner.settlement_barn(w, smith.settlement)
	var smiths_head := Market.head(w, smith.owner_key())
	for other_id in w.households:  # nobody thinks well enough of them to lend: credit comes before alms
		var head := Market.head(w, (w.households[other_id] as Household).owner_key())
		if head != null and head != smiths_head:
			OpinionSystem.change(w, head, smiths_head, -20)
	HouseholdPlanner.plan_all(w)
	assert_eq(int(smith.plan["alms"]), 0, "nothing of the lord's in the town barn before the harvest")
	w.create_items(barn.pile, "grain", 20 * KG, lord, "test")  # the lord's share, after a harvest
	HouseholdPlanner.plan_all(w)
	assert_eq(int(smith.plan["alms"]), 3000, "a day's grain for three: 3 kg")
	var shop: Household = h["shop"]
	assert_eq(int(shop.plan["alms"]), 0, "a household with food or coin asks for none")
	var edmund: Pawn = people["smith"][0]
	_hold(edmund)
	var MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
	var offer := MarketJobs.Alms.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	var lords_grain := barn.pile.count("grain", lord)
	assert_eq(_run(edmund, offer["actions"]), "")
	assert_eq(smith.stores.count("grain", smith.owner_key()), 3000, "carried home")
	assert_eq(barn.pile.count("grain", lord), lords_grain - 3000, "from the lord's grain")
	assert_true(MarketJobs.Alms.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {})).is_empty(), "once a day")
	assert_eq(w.ledger_problems.size(), 0)


func test_the_tenant_baker_takes_his_fee_from_others() -> void:
	_village()
	var quern: Station = null
	for s in w.stations_of("quern"):
		if Services.tenant_of(w, s) == (h["t_baker"] as Household).id:
			quern = s
	assert_true(quern != null)
	var smith: Pawn = people["smith"][1]
	_hold(smith)
	w.create_items(smith.inventory, "grain", 1 * KG, smith.owner_key(), "test")
	smith.tile = quern.tile + Vector2i(0, 1)
	assert_eq(_run(smith, [{"type": "work", "recipe": "mill_flour", "station": quern.id}]), "")
	var tenant := (h["t_baker"] as Household).owner_key()
	assert_eq(quern.pile.count("flour", tenant), 56, "1/16 of the flour")
	assert_eq(quern.pile.count("flour", smith.owner_key()), 900 - 56)


func test_rent_day_arrears_and_paying_up() -> void:
	_village()
	var smith: Household = h["smith"]
	var manor: Household = h["manor"]
	var day_due := Obligations._due_index(0, smith.dues[0])
	assert_eq(Obligations.owed(w, smith).size(), 0, "nothing owed before rent day")
	w.clock.tick = day_due * SimClock.TICKS_PER_DAY + 10 * SimClock.TICKS_PER_HOUR
	var owed := Obligations.owed(w, smith)
	assert_eq(owed.size(), 1)
	assert_false(owed[0]["overdue"], "due today")
	w.clock.tick += SimClock.TICKS_PER_DAY
	assert_true(Obligations.owed(w, smith)[0]["overdue"], "in arrears the day after")
	var steward_head := Market.head(w, manor.owner_key())
	var smith_head := Market.head(w, smith.owner_key())
	var before := OpinionSystem.opinion(w, steward_head, smith_head)
	Obligations.new().run(w, w.clock.tick)
	assert_eq(OpinionSystem.opinion(w, steward_head, smith_head), before - 10, "the collector thinks 10 worse a day")
	var edmund: Pawn = people["smith"][0]
	_hold(edmund)
	edmund.tile = manor.home_tile
	_give_coin(edmund, 16)
	var lord := Ownership.faction("barony_of_hale")
	var coffer := manor.stores.count("coin", lord)
	assert_eq(Obligations.pay(w, edmund, smith, 0), "")
	assert_eq(manor.stores.count("coin", lord), coffer + 16, "the rent is the lord's")
	assert_eq(Obligations.owed(w, smith).size(), 0)


func test_the_reeve_keeps_his_wage_from_the_rents() -> void:
	_village()
	var farmer: Household = h["h_farmer"]
	var reeve: Household = h["reeve"]
	w.clock.tick = Obligations._due_index(0, farmer.dues[0]) * SimClock.TICKS_PER_DAY + 10 * SimClock.TICKS_PER_HOUR
	var robert: Pawn = people["h_farmer"][0]
	_hold(robert)
	robert.tile = reeve.home_tile
	_give_coin(robert, 24)
	var lord := Ownership.faction("barony_of_hale")
	var lords := reeve.stores.count("coin", lord)
	var own := reeve.stores.count("coin", reeve.owner_key())
	assert_eq(Obligations.pay(w, robert, farmer, 0), "")
	assert_eq(reeve.stores.count("coin", reeve.owner_key()), own + 24, "all of it toward his 10d")
	assert_eq(reeve.stores.count("coin", lord), lords)


func test_the_lords_share_goes_in_with_the_grain() -> void:
	_village()
	var barn := HouseholdPlanner.settlement_barn(w, "hale_market")
	var farmer: Household = h["t_farm_a"]
	var stephen: Pawn = people["t_farm_a"][0]
	_hold(stephen)
	w.create_items(stephen.inventory, "grain", 30 * KG, farmer.owner_key(), "test")
	stephen.tile = barn.tile + Vector2i(0, 1)
	var lord := Ownership.faction("barony_of_hale")
	var lords := barn.pile.count("grain", lord)
	var drop := JobScripts.drop("station:%d" % barn.id, "grain")
	drop["share"] = true
	assert_eq(_run(stephen, [drop]), "")
	assert_eq(barn.pile.count("grain", lord), lords + 3 * KG, "a tenth is the lord's (no reeve in town)")
	var hamlet_barn := HouseholdPlanner.settlement_barn(w, "hamlet")
	var robert: Pawn = people["h_farmer"][0]
	_hold(robert)
	w.create_items(robert.inventory, "grain", 30 * KG, robert.owner_key(), "test")
	robert.tile = hamlet_barn.tile + Vector2i(0, 1)
	drop = JobScripts.drop("station:%d" % hamlet_barn.id, "grain")
	drop["share"] = true
	assert_eq(_run(robert, [drop]), "")
	assert_eq(hamlet_barn.pile.count("grain", (h["reeve"] as Household).owner_key()), 3 * KG, "the reeve's wage first")


func test_the_manor_gets_its_keep_and_the_lord_sells_his_spare_grain() -> void:
	_village()
	var manor: Household = h["manor"]
	var comforts := int(manor.plan["comforts"]["budget"])
	check(comforts > 0, "day 1 is a market day: the lord spends a quarter of what's beyond his coffer target")
	assert_eq(Market.coin_held(w, manor.owner_key()), HouseholdPlanner.MANOR_KEEP_F + comforts, "its keep, and the lord's comforts")
	var barn := HouseholdPlanner.settlement_barn(w, "hale_market")
	var lord := Ownership.faction("barony_of_hale")
	w.create_items(barn.pile, "grain", 45 * KG, lord, "test")
	HouseholdPlanner.plan_all(w)
	var asked := w.market.open_qty("hale_market", lord, "grain", "ask")
	var sold := 0
	for deal in w.market.deals.values():
		if deal["seller"] == lord:
			sold += int(deal["qty"])
	assert_eq(asked + sold, 20 * KG, "all but the 20 kg reserve, in whole lots")


func test_the_smith_forges_knives_without_planks() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_hold(edmund)
	var offer := TradeJobs.Smith.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "no planks for axes or sickles, so knives")
	assert_eq(str(offer["actions"].back()["recipe"]), "forge_knives")
	assert_eq(_run(edmund, offer["actions"], 3000), "")
	var forge := JobScripts.household_station(w, smith.id, "forge")
	assert_eq(forge.pile.count("knife", smith.owner_key()), 2)


## The inn keeps back a meal for each of its own people (D36): guests can't eat its last food.
func test_the_inn_keeps_its_familys_meal() -> void:
	_village()
	var inn: Household = h["inn"]
	var key := inn.owner_key()
	for stack: ItemStack in inn.stores.stacks.duplicate():
		if stack.owner == key and AIContext.FOOD_PREFERENCE.has(stack.item_id):
			w.destroy_items(inn.stores, stack, stack.quantity, "test")
	var family := Shops.inn_family(w, inn)
	assert_eq(family, inn.member_ids.size(), "all alive")
	w.create_items(inn.stores, "pottage", family, key, "test")
	assert_near(Shops.meals_for_sale(w, inn), 0.0, 0.001, "only the family's own meals in the pot")
	var guest: Pawn = people["carter"][0]
	_hold(guest)
	guest.tile = inn.home_tile
	_give_coin(guest, 2)
	assert_eq(Shops.can_serve_meal(w, guest, inn), "the inn has no meals")
	w.create_items(inn.stores, "pottage", 1, key, "test")
	assert_near(Shops.meals_for_sale(w, inn), 1.0, 0.001)
	assert_eq(Shops.can_serve_meal(w, guest, inn), "", "one beyond the family's")
