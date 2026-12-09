extends TestCase
## Pottery (GDD §30, D39; step 12c): cooking pots made by the smith's household, worn by every
## pottage cooked, and bought at the smith's counter before they break.

const KG := 1000
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR
	w.pots_needed = true  # the rules as designed (D39); on by default since 14e (D50)
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


func _run(p: Pawn, actions: Array, limit: int = 8000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func _ctx(p: Pawn) -> AIContext:
	return AIContext.new(w, p, w.clock.tick, {}, {})


func _pots(household: Household) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for inv in HouseholdPlanner._household_inventories(w, household):
		for stack: ItemStack in inv.stacks:
			if stack.item_id == "pot" and stack.owner == household.owner_key():
				out.append(stack)
	return out


func test_the_chain_is_in_the_content() -> void:
	var db := ContentDB.shared()
	var pot := db.item("pot")
	assert_eq(pot.category, ItemDef.Category.TOOL)
	assert_eq(pot.max_durability, 60, "about 60 cookings")
	assert_true(pot.breaks, "it breaks, and isn't mended")
	assert_eq(db.recipe("cook_pottage").tool, "pot", "pottage is cooked in a pot")
	assert_eq(db.recipe("throw_pot").inputs["clay"], 2 * KG)
	assert_near(db.recipe("dry_pots").wait_hours, 48.0, 0.001, "2 days drying")
	assert_eq(db.recipe("fire_pots").inputs, {"dry_pot": 2, "firewood": 1}, "a bundle fires two")
	assert_near(db.recipe("fire_pots").wait_hours, 12.0, 0.001)
	assert_eq(db.workstation("kiln").batch_loads, 10, "20 pots at once")


func test_everyone_starts_with_a_pot() -> void:
	_village()
	for key in h:
		var household: Household = h[key]
		var pots := _pots(household)
		check(not pots.is_empty(), "%s has a pot" % household.name)
		check(pots[0].durability >= 15 and pots[0].durability <= 60, "part worn: %d" % pots[0].durability)
	var smith: Household = h["smith"]
	assert_eq(Shops.for_sale(w, smith, "pot"), 4, "4 for sale at the smith's, his own kept back")


func test_cooking_wears_the_pot_and_a_worn_one_breaks() -> void:
	_village()
	var farm: Household = h["t_farm_a"]
	var key := farm.owner_key()
	var pot := _pots(farm)[0]
	pot.durability = 2
	var robert: Pawn = people["t_farm_a"][0]
	var hearth := JobScripts.household_station(w, farm.id, "hearth")
	hearth.fuel_hours = 8.0
	w.create_items(farm.stores, "water", 4, key, "test")
	w.create_items(farm.stores, "grain", 4 * KG, key, "test")
	assert_eq(_run(robert, [JobScripts.go(hearth.tile), {"type": "work", "recipe": "cook_pottage", "station": hearth.id, "count": 1}]), "")
	assert_eq(pot.durability, 1, "the pot by the hearth, not carried")
	assert_eq(robert.inventory.count("pot", key), 0)
	assert_eq(_run(robert, [JobScripts.go(hearth.tile), {"type": "work", "recipe": "cook_pottage", "station": hearth.id, "count": 3}]), "")
	assert_eq(_pots(farm).size(), 0, "worn out, it broke and was thrown away")
	assert_eq(farm.stores.count("pottage", key), 4, "two batches before it broke")
	assert_eq(w.ledger_problems.size(), 0)
	check(not Services.repairable(w, w.create_items(farm.stores, "pot", 1, key, "test")[0]), "a pot is never mended")


## Without a pot: a new one bought first, and its grain cooked as gruel meanwhile (D51), not bread.
func test_without_a_pot_gruel_and_a_new_pot() -> void:
	_village()
	var farm: Household = h["t_farm_b"]
	var key := farm.owner_key()
	for pot in _pots(farm):
		w.destroy_items(farm.stores, pot, 1, "test")
	HouseholdPlanner.plan_all(w)
	assert_false(bool(farm.plan["pot"]), "no pot")
	var shopping := []
	for entry: Dictionary in farm.plan["shopping"]:
		shopping.append(entry["item"])
	check(shopping.has("pot"), "a pot to buy: %s" % [shopping])
	var bread := 0
	for o: Dictionary in farm.plan["orders"]["buy"]:
		if o["item"] == "bread":
			bread += int(o["qty"])
	assert_eq(bread, 0, "no bread: it cooks its grain as gruel (D51)")
	var cook_offer := HouseholdJobs.Cook.new().offer(_ctx(people["t_farm_b"][0]))
	assert_true(cook_offer.is_empty() or str((cook_offer["actions"] as Array)[-1].get("recipe", "")) != "cook_pottage", "no pottage without a pot")
	var wilfrid: Pawn = people["t_farm_b"][0]
	w.clock.tick = 9 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.Shopping.new().offer(_ctx(wilfrid))
	assert_eq(str(offer.get("tag", "")), "shop:%d:pot" % farm.id)
	assert_eq(_run(wilfrid, offer["actions"]), "")
	assert_eq(_pots(farm).size(), 1, "bought at the smith's")


func test_a_worn_pot_is_replaced_before_it_breaks() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var pot := _pots(farm)[0]
	pot.durability = 10
	HouseholdPlanner.plan_all(w)
	var wanted := 0
	for entry: Dictionary in farm.plan["shopping"]:
		if entry["item"] == "pot":
			wanted += 1
	assert_eq(wanted, 1, "a new one before it breaks")
	w.create_items(farm.stores, "pot", 1, farm.owner_key(), "test")
	HouseholdPlanner.plan_all(w)
	wanted = 0
	for entry: Dictionary in farm.plan["shopping"]:
		if entry["item"] == "pot":
			wanted += 1
	assert_eq(wanted, 0, "not with a new one at hand")


func test_the_smith_makes_pots() -> void:
	_village()
	var smith: Household = h["smith"]
	var key := smith.owner_key()
	for pot in _pots(smith):
		if smith.stores.find(pot.id) != null:
			w.destroy_items(smith.stores, pot, 1, "test")
	HouseholdPlanner.plan_all(w)
	check(int(smith.plan["targets"].get("pot", 0)) > 0, "pots pay: a target")
	var bid := 0
	for o: Dictionary in smith.plan["orders"]["buy"]:
		if o["item"] == "firewood":
			bid += int(o["qty"])
	check(bid > 0, "firewood for the kiln")
	var potter: Pawn = people["smith"][1]
	var job := TradeJobs.Potter.new()
	var offer := job.offer(_ctx(potter))
	assert_eq(str(offer.get("tag", "")), "pots:%d" % smith.id, "clay first")
	assert_eq(_run(potter, offer["actions"]), "")
	assert_eq(smith.stores.count("clay", key), 20 * KG, "20 kg dug at the pit")
	offer = job.offer(_ctx(potter))
	assert_eq(_run(potter, offer["actions"], 20000), "")
	var wheel := JobScripts.household_station(w, smith.id, "potters_wheel")
	var thrown := wheel.pile.count("raw_pot", key)
	check(thrown >= 2, "pots thrown at the wheel: %d" % thrown)
	offer = job.offer(_ctx(potter))
	assert_eq(str(offer.get("tag", "")), "pots:%d:dry" % smith.id)
	assert_eq(_run(potter, offer["actions"]), "")
	var shelf := JobScripts.household_station(w, smith.id, "drying_shelf")
	assert_eq(int(shelf.batch.get("loads", 0)), thrown, "all on the shelf")
	w.clock.tick = int(shelf.batch["done_tick"])
	StationSystem.new().run(w, w.clock.tick)
	assert_eq(shelf.pile.count("dry_pot", key), thrown, "dried after 2 days")
	w.clock.tick = (w.clock.day_index() + 1) * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	w.create_items(smith.stores, "firewood", 10, key, "test")
	HouseholdPlanner.plan_all(w)
	offer = job.offer(_ctx(potter))
	assert_eq(str(offer.get("tag", "")), "pots:%d:fire" % smith.id)
	assert_eq(_run(potter, offer["actions"]), "")
	var kiln := JobScripts.household_station(w, smith.id, "kiln")
	assert_eq(int(kiln.batch.get("loads", 0)) * 2, thrown - thrown % 2, "into the kiln, two to a bundle")
	w.clock.tick = int(kiln.batch["done_tick"])
	StationSystem.new().run(w, w.clock.tick)
	w.clock.tick = (w.clock.day_index() + 1) * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	offer = job.offer(_ctx(potter))
	assert_eq(str(offer.get("tag", "")), "pots:%d:home" % smith.id)
	assert_eq(_run(potter, offer["actions"]), "")
	check(Shops.for_sale(w, smith, "pot") >= 2, "fired pots at the counter")
	assert_eq(w.ledger_problems.size(), 0)


## A farm with no coin and no pot (seed 11: the rent took its coin, then the pot broke and it
## starved with its grain): it borrows for a pot and offers grain for one (D39).
func test_a_broke_farm_borrows_and_sells_grain_for_a_pot() -> void:
	_village()
	var farm: Household = h["t_farm_a"]
	var key := farm.owner_key()
	for pot in _pots(farm):
		w.destroy_items(farm.stores, pot, 1, "test")
	for inv in HouseholdPlanner._household_inventories(w, farm):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "coin" and stack.owner == key:
				w.destroy_items(inv, stack, stack.quantity, "test")
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	assert_true(HouseholdPlanner.pot_wanted(farm.plan))
	check(int(farm.plan["credit"]["want_f"]) >= 1, "it would borrow for the pot: %s" % [farm.plan["credit"]])
	var grain := 0
	for o: Dictionary in farm.plan["orders"]["sell"]:
		if o["item"] == "grain":
			grain += int(o["qty"])
	check(grain * w.price_of("grain", farm.settlement) >= HouseholdPlanner.pot_budget(w, farm) * 0.99,
		"and offers grain enough to pay for one: %d g" % grain)



## A broke farm pays for a pot in grain (D51): carried from its grain in the lord's barn to the
## smith's counter, at the town board's price.
func test_a_broke_farm_pays_for_a_pot_in_grain() -> void:
	_village()
	var farm: Household = h["t_farm_a"]
	var smith: Household = h["smith"]
	var key := farm.owner_key()
	for pot in _pots(farm):
		w.destroy_items(farm.stores, pot, 1, "test")
	for inv in HouseholdPlanner._household_inventories(w, farm):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "coin" and stack.owner == key:
				w.destroy_items(inv, stack, stack.quantity, "test")
	HouseholdPlanner.plan_all(w)
	var entry: Dictionary = {}
	for e: Dictionary in farm.plan["shopping"]:
		if e["item"] == "pot":
			entry = e
	assert_true(bool(entry.get("kit", false)), "a pot it can't do without")
	var barn := HouseholdPlanner.settlement_barn(w, "hale_market")
	var in_barn := barn.pile.count("grain", key) + farm.stores.count("grain", key)
	var smith_grain := smith.stores.count("grain", smith.owner_key())
	var robert: Pawn = people["t_farm_a"][0]
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 9 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.Shopping.new().offer(_ctx(robert))
	assert_false(offer.is_empty(), "off to the smith with no coin")
	assert_eq(_run(robert, offer["actions"]), "")
	assert_eq(_pots(farm).size(), 1, "a pot home")
	var paid := in_barn - barn.pile.count("grain", key) - farm.stores.count("grain", key)
	check(paid > 0 and paid <= 8 * KG, "paid in grain: %d g" % paid)
	assert_eq(smith.stores.count("grain", smith.owner_key()), smith_grain + paid, "the smith's now, in its stores")
	check(paid * w.price_of("grain", "hale_market") >= Shops.unit_price(w, smith, robert, "pot") - 1.0, "worth the pot")
	assert_eq(w.ledger_problems.size(), 0)



## The smith sells its best pots and cooks in its most worn one (the review of #8: the counter
## sold the first pot in its stores, the one the smith cooked with).
func test_the_smith_sells_its_best_pot_and_cooks_in_its_worst() -> void:
	_village()
	var smith: Household = h["smith"]
	var skey := smith.owner_key()
	var worst := 60
	for stack in _pots(smith):
		worst = mini(worst, stack.durability)
	check(worst < 60, "its own pot is part worn: %d" % worst)
	var hearth := JobScripts.household_station(w, smith.id, "hearth")
	var cook: Pawn = people["smith"][0]
	cook.tile = smith.home_tile
	assert_eq(JobSystem._work_tool(w, cook, "pot").durability, worst, "it cooks in its most worn pot")
	var buyer: Pawn = people["t_farm_a"][0]
	buyer.tile = smith.home_tile
	w.create_items(buyer.inventory, "coin", 10, buyer.owner_key(), "test")
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 9 * SimClock.TICKS_PER_HOUR
	assert_eq(Shops.buy(w, buyer, smith, "pot", 1, 10.0), "")
	var bought: ItemStack = null
	for stack: ItemStack in buyer.inventory.stacks:
		if stack.item_id == "pot":
			bought = stack
	assert_eq(bought.durability, 60, "a new one")
	assert_eq(JobSystem._work_tool(w, cook, "pot").durability, worst, "and it keeps its own")
	assert_true(hearth != null)
	assert_eq(w.ledger_problems.size(), 0)


## A tool it can't do without, with coin just at the rounded price (the review of #8: the
## shopping job rounded the price, the counter didn't, and the buy failed every day).
func test_a_tool_bought_with_coin_at_the_rounded_price() -> void:
	_village()
	var farm: Household = h["t_farm_a"]
	var smith: Household = h["smith"]
	var key := farm.owner_key()
	for pot in _pots(farm):
		w.destroy_items(farm.stores, pot, 1, "test")
	for inv in HouseholdPlanner._household_inventories(w, farm):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "coin" and stack.owner == key:
				w.destroy_items(inv, stack, stack.quantity, "test")
	var buyer: Pawn = people["t_farm_a"][0]
	var ref: Dictionary = w.market.boards["hale_market"]["reference"]
	var per_ref := Shops.unit_price(w, smith, buyer, "pot") / float(ref["pot"])
	ref["pot"] = 3.25 / per_ref  # a counter price of 3.25f: 3 coin rounds to it, but doesn't cover it
	var price := Shops.unit_price(w, smith, buyer, "pot")
	assert_near(price, 3.25, 0.001)
	w.create_items(farm.stores, "coin", 3, key, "test")
	HouseholdPlanner.plan_all(w)
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 9 * SimClock.TICKS_PER_HOUR
	var offer := MarketJobs.Shopping.new().offer(_ctx(buyer))
	assert_false(offer.is_empty())
	assert_eq(_run(buyer, offer["actions"]), "", "bought")
	assert_eq(_pots(farm).size(), 1)
	assert_eq(farm.stores.count("coin", key), 0, "for its 3 coin, the price rounded")
	assert_eq(w.ledger_problems.size(), 0)


## A household with no pot but grain and fuel cooks gruel, and doesn't bid for bread on that
## account (the review of #8).
func test_no_bread_bid_for_want_of_a_pot() -> void:
	_village()
	var smith: Household = h["smith"]
	var key := smith.owner_key()
	for pot in _pots(smith):
		w.destroy_items(smith.stores, pot, 1, "test")
	w.create_items(smith.stores, "grain", 60 * KG, key, "test")
	smith.plan = HouseholdPlanner.plan_household(w, smith)
	assert_false(bool(smith.plan["pot"]))
	var bread := 0
	for o: Dictionary in smith.plan["orders"]["buy"]:
		if o["item"] == "bread":
			bread += int(o["qty"])
	assert_eq(bread, 0, "grain enough, cooked as gruel")


## Without a pot, grain is cooked as gruel (D51): half the meals a kilo, so a household with grain
## doesn't starve while it gets a pot.
func test_gruel_without_a_pot() -> void:
	_village()
	var farm: Household = h["t_farm_b"]
	var key := farm.owner_key()
	assert_eq(ContentDB.shared().recipe("cook_gruel").tool, "", "no pot")
	assert_eq(int(ContentDB.shared().recipe("cook_gruel").inputs["grain"]), 2 * int(ContentDB.shared().recipe("cook_pottage").inputs["grain"]),
		"twice the grain for the same pottage")
	var with_pot := HouseholdPlanner.grain_meals_per_kg(w, farm)
	for pot in _pots(farm):
		w.destroy_items(farm.stores, pot, 1, "test")
	assert_near(HouseholdPlanner.grain_meals_per_kg(w, farm), with_pot / 2.0, 0.0001, "half the meals a kilo")
	var hearth := JobScripts.household_station(w, farm.id, "hearth")
	hearth.fuel_hours = 8.0
	w.create_items(farm.stores, "water", 4, key, "test")
	w.create_items(farm.stores, "grain", 4 * KG, key, "test")
	var cook: Pawn = people["t_farm_b"][0]
	for pid in farm.member_ids:
		(w.people[pid] as Pawn).hunger = 40.0  # hungry: someone cooks
	var offer := HouseholdJobs.Cook.new().offer(_ctx(cook))
	assert_false(offer.is_empty(), "it cooks without a pot")
	assert_eq(str((offer["actions"] as Array)[1]["recipe"]), "cook_gruel")
	var grain_before := farm.stores.count("grain", key)
	var pottage_before := farm.stores.count("pottage", key)
	assert_eq(_run(cook, offer["actions"]), "")
	var made := farm.stores.count("pottage", key) - pottage_before
	check(made > 0, "pottage made: %d" % made)
	assert_eq(grain_before - farm.stores.count("grain", key), made * KG, "a kilo of grain a meal")
	assert_eq(w.ledger_problems.size(), 0)



## Without a flail a farm threshes by hand, four times as slow (D52): seed 15's famine came from a
## broke farm whose harvest lay unthreshed for want of one.
func test_threshing_by_hand_without_a_flail() -> void:
	_village()
	var farm: Household = h["t_farm_b"]
	var key := farm.owner_key()
	assert_eq(ContentDB.shared().recipe("thresh_by_hand").tool, "", "no flail")
	assert_near(ContentDB.shared().recipe("thresh_by_hand").work_minutes, 4.0 * ContentDB.shared().recipe("thresh").work_minutes, 0.001,
		"four times as slow")
	for inv in HouseholdPlanner._household_inventories(w, farm):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "flail" and stack.owner == key:
				w.destroy_items(inv, stack, 1, "test")
	var floor_station: Station = null
	for s in w.stations_of("threshing_floor"):
		if w.settlement_at(s.tile) == farm.settlement:
			floor_station = s
	w.create_items(floor_station.pile, "wheat_sheaf", 5, key, "test")
	var barn := HouseholdPlanner.settlement_barn(w, farm.settlement)
	var before := barn.pile.count("grain", key)
	var thresher: Pawn = people["t_farm_b"][0]
	var offer := TradeJobs.Farmer.new().offer(_ctx(thresher))
	assert_eq(str(offer.get("tag", "")), "thresh:%d" % farm.id, "it threshes without a flail")
	var work: Dictionary = {}
	for a: Dictionary in offer["actions"]:
		if a["type"] == "work":
			work = a
	assert_eq(str(work["recipe"]), "thresh_by_hand")
	var n := int(work["count"])  # the action counts down as it works
	assert_eq(_run(thresher, offer["actions"]), "")
	check(barn.pile.count("grain", key) > before, "the grain in the barn: %d g more" % (barn.pile.count("grain", key) - before))
	assert_eq(floor_station.pile.count("wheat_sheaf", key), 5 - n)
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	assert_true((farm.plan["missing"] as Array).has("flail"), "it still buys a flail first")
	assert_eq(w.ledger_problems.size(), 0)


## A tool it can't do without and has none of is bought first (seed 3: a fire took the hamlet
## farm's only flail and its harvest spoiled unthreshed); one at the smith's for repair isn't missing.
func test_a_lost_flail_is_bought_again() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var key := farm.owner_key()
	for inv in HouseholdPlanner._household_inventories(w, farm):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "flail" and stack.owner == key:
				w.destroy_items(inv, stack, 1, "test")
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	assert_eq(farm.plan["missing"], ["flail"])
	HouseholdPlanner.plan_shopping(w, farm)
	var wanted := []
	for entry: Dictionary in farm.plan["shopping"]:
		wanted.append(entry["item"])
	check(wanted.has("flail"), "a flail to buy: %s" % [wanted])
	var town: Household = h["t_farm_a"]
	var sickles: Array[ItemStack] = []
	for inv in HouseholdPlanner._household_inventories(w, town):
		for stack: ItemStack in inv.stacks:
			if stack.item_id == "sickle" and stack.owner == town.owner_key():
				sickles.append(stack)
	var holder: Pawn = people["t_farm_a"][0]
	holder.tile = JobScripts.household_station(w, h["smith"].id, "forge").tile + Vector2i(0, 1)
	for stack in sickles:
		for inv in HouseholdPlanner._household_inventories(w, town):
			if inv.find(stack.id) != null:
				inv.remove_stack(stack)
		holder.inventory.add(stack)
		assert_eq(w.services.drop_off(w, holder, stack.id, h["smith"]), "")
	town.plan = HouseholdPlanner.plan_household(w, town)
	assert_false((town.plan["missing"] as Array).has("sickle"), "its sickles are at the smith's, not lost")



## A tool it can't do without worn to nothing is as good as none (step 15c): bought first, though
## no smith can mend the old one (seeds 3 and 12: the woodward's axe wore out at home while the
## smith had no charcoal, and his firewood stopped for good).
func test_an_axe_worn_to_nothing_is_bought_again() -> void:
	_village()
	var ww: Household = h["woodward"]
	var key := ww.owner_key()
	var axe: ItemStack = null
	for inv in HouseholdPlanner._household_inventories(w, ww):
		for stack: ItemStack in inv.stacks:
			if stack.item_id == "axe" and stack.owner == key:
				axe = stack
	assert_true(axe != null, "the woodward's axe")
	axe.durability = 0
	var smith: Household = h["smith"]
	for inv in HouseholdPlanner._household_inventories(w, smith):
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "charcoal":
				w.destroy_items(inv, stack, stack.quantity, "test")
	var forge := JobScripts.household_station(w, smith.id, "forge")
	for stack: ItemStack in forge.pile.stacks.duplicate():
		if stack.item_id == "charcoal":
			w.destroy_items(forge.pile, stack, stack.quantity, "test")
	assert_eq(Services.repair_room(w, smith), 0, "the smith can't mend it")
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(ww.plan["missing"], ["axe"], "worn to nothing: as good as none")
	HouseholdPlanner.plan_shopping(w, ww)
	var axes := 0
	for entry: Dictionary in ww.plan["shopping"]:
		if entry["item"] == "axe" and bool(entry.get("kit", false)):
			axes += 1
	assert_eq(axes, 1, "a new axe bought first")
	axe.durability = 1
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(ww.plan["missing"], [], "worn, but it still cuts")


## The woodward keeps a flail on its shelf, so a farm that loses its only one can buy another
## (seed 3 in 14c: a fire burned a town farm's flail and no one made flails; it starved).
func test_the_woodward_keeps_a_flail_for_sale() -> void:
	_village()
	var ww: Household = h["woodward"]
	var key := ww.owner_key()
	assert_eq(HouseholdPlanner.trade_stock(w, ww, "flail"), 1, "one on the shelf from the start")
	for stack: ItemStack in ww.stores.stacks.duplicate():
		if stack.item_id == "flail":
			w.destroy_items(ww.stores, stack, 1, "test")  # sold
	ww.plan = HouseholdPlanner.plan_household(w, ww)
	assert_eq(int(ww.plan["targets"].get("flail", 0)), 1, "one on the shelf")
	var tasks := []
	for entry: Dictionary in ww.plan["agenda"]:
		tasks.append("%s %s" % [entry["task"], entry.get("item", "")])
	check(tasks.has("make flail"), "another to make: %s" % [tasks])
	if ww.stores.count("plank", key) < 1:
		w.create_items(ww.stores, "plank", 1, key, "test")
	var wright: Pawn = people["woodward"][0]
	var bench := JobScripts.household_station(w, ww.id, "workbench")
	var actions := TradeJobs.Woodward._at_bench(_ctx(wright), bench, "make_flail")
	assert_false(actions.is_empty(), "a knife to hand")
	assert_eq(_run(wright, actions), "")
	assert_eq(HouseholdPlanner.trade_stock(w, ww, "flail"), 1, "made")
	assert_eq(_run(wright, TradeJobs.Woodward.haul_home(_ctx(wright), bench, "flail", 1)), "")
	assert_eq(ww.stores.count("flail", key), 1, "on the shelf at home")
	var farm: Household = h["t_farm_b"]
	var buyer: Pawn = people["t_farm_b"][0]
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 9 * SimClock.TICKS_PER_HOUR
	var found := MarketJobs.Shopping._find_shop(_ctx(buyer), "flail")
	assert_eq(found, [ww, "hamlet"], "the town farm finds it in the hamlet")
	assert_eq(farm.settlement, "hale_market")
	assert_eq(w.ledger_problems.size(), 0)


## Switched off (as it was from D40 to D50): pots are made, sold and worn, but a household without one
## still cooks its pottage, and buys a pot only as it would a worn tool.
func test_pots_can_be_switched_off() -> void:
	assert_true(WorldState.new(2).pots_needed, "on in a new world (D50)")
	_village()
	w.pots_needed = false
	var farm: Household = h["t_farm_a"]
	var key := farm.owner_key()
	var hearth := JobScripts.household_station(w, farm.id, "hearth")
	hearth.fuel_hours = 8.0
	w.create_items(farm.stores, "water", 4, key, "test")
	w.create_items(farm.stores, "grain", 4 * KG, key, "test")
	var pot := _pots(farm)[0]
	var before := pot.durability
	var robert: Pawn = people["t_farm_a"][0]
	assert_eq(_run(robert, [JobScripts.go(hearth.tile), {"type": "work", "recipe": "cook_pottage", "station": hearth.id, "count": 1}]), "")
	assert_eq(pot.durability, before - 1, "the pot there is still wears")
	for stack in _pots(farm):
		w.destroy_items(farm.stores, stack, 1, "test")
	assert_eq(_run(robert, [JobScripts.go(hearth.tile), {"type": "work", "recipe": "cook_pottage", "station": hearth.id, "count": 1}]), "")
	assert_eq(farm.stores.count("pottage", key), 4, "and without one it still cooks")
	HouseholdPlanner.plan_all(w)
	assert_true(bool(farm.plan["pot"]), "it can cook")
	assert_false((farm.plan["missing"] as Array).has("pot"), "a pot isn't a tool it can't do without")
	var entry: Dictionary = {}
	for e: Dictionary in farm.plan["shopping"]:
		if e["item"] == "pot":
			entry = e
	assert_false(entry.is_empty(), "it still buys one")
	assert_near(float(entry["urgency"]), 0.0, 0.001, "as it would a worn tool")
	var loaded := WorldState.from_save_state(w.get_save_state())
	assert_false(loaded.pots_needed)
	w.pots_needed = true
	assert_true(WorldState.from_save_state(w.get_save_state()).pots_needed, "kept in the save")
