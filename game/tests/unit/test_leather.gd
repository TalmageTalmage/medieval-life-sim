extends TestCase
## Tanning and leatherwork (GDD §30, D35; step 12a): bark from felling, the hunter's tanning
## pit, the shop's shoes and packs, and what each buys for it.

const KG := 1000
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


func _run(p: Pawn, actions: Array, limit: int = 6000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func _clear(inv: Inventory, owner: String, items: Array) -> void:
	for stack: ItemStack in inv.stacks.duplicate():
		if stack.owner == owner and items.has(stack.item_id):
			w.destroy_items(inv, stack, stack.quantity, "test")


func test_the_chain_is_in_the_content() -> void:
	var db := ContentDB.shared()
	assert_eq(int(db.recipe("fell_tree").outputs.get("bark", 0)), 2 * KG, "a felled tree gives 2 kg of bark")
	var tan := db.recipe("tan_hide")
	assert_eq(tan.inputs, {"bark": 2 * KG, "hide": 1, "water": 1})
	assert_eq(int(tan.outputs["leather"]), 1)
	assert_near(tan.wait_hours, 144.0, 0.001, "6 days in the pit")
	assert_eq(int(db.recipe("make_shoes").outputs["shoes"]), 2, "a leather makes two pairs")
	assert_eq(int(db.recipe("make_pack").inputs["leather"]), 2)
	assert_eq(db.item("shoes").origin, ItemDef.Origin.MADE, "shoes are made now, not only starting stock")


func test_the_hunter_tans_his_hides() -> void:
	_village()
	var hunter: Household = h["hunter"]
	var key := hunter.owner_key()
	var pit := JobScripts.household_station(w, hunter.id, "tanning_pit")
	assert_true(pit != null, "a tanning pit in the hunter's yard")
	var block := JobScripts.household_station(w, hunter.id, "butchering_block")
	w.create_items(block.pile, "hide", 2, key, "test")
	w.create_items(hunter.stores, "bark", 4 * KG, key, "test")
	w.create_items(hunter.stores, "water", 2, key, "test")
	HouseholdPlanner.plan_all(w)
	check(int(hunter.plan["targets"].get("leather", 0)) > 0, "tanning pays: a leather target")
	var fowler: Pawn = people["hunter"][0]
	var offer := TradeJobs.Hunter.new().offer(AIContext.new(w, fowler, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "hunter:%d:tan" % hunter.id, "the hides into the pit")
	assert_eq(_run(fowler, offer["actions"]), "")
	assert_eq(str(pit.batch.get("recipe", "")), "tan_hide")
	assert_eq(int(pit.batch.get("loads", 0)), 2, "both hides in one batch")
	assert_eq(block.pile.count("hide", key), 0)
	assert_eq(hunter.stores.count("bark", key), 0)
	w.clock.tick = int(pit.batch["done_tick"])
	StationSystem.new().run(w, w.clock.tick)
	assert_eq(pit.pile.count("leather", key), 2, "two leathers after 6 days")
	offer = TradeJobs.Hunter.new().offer(AIContext.new(w, fowler, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "hunter:%d:leather" % hunter.id)
	assert_eq(_run(fowler, offer["actions"]), "")
	assert_eq(hunter.stores.count("leather", key), 2, "home, to sell")
	assert_eq(w.ledger_problems.size(), 0)


func test_the_shop_makes_shoes_from_leather() -> void:
	_village()
	var shop: Household = h["shop"]
	var key := shop.owner_key()
	var bench := JobScripts.household_station(w, shop.id, "workbench")
	assert_true(bench != null, "a workbench in the shop")
	_clear(shop.stores, key, ["shoes"])
	w.create_items(shop.stores, "leather", 1, key, "test")
	HouseholdPlanner.plan_all(w)
	check(int(shop.plan["targets"].get("shoes", 0)) > 0, "shoes pay: a target")
	var mercer: Pawn = people["shop"][0]
	w.clock.tick = 8 * SimClock.TICKS_PER_HOUR
	var offer := TradeJobs.Leatherworker.new().offer(AIContext.new(w, mercer, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "shoes to make")
	assert_eq(_run(mercer, offer["actions"]), "")
	assert_eq(shop.stores.count("shoes", key), 2, "two pairs, straight to the counter (the bench is in the shop)")
	assert_eq(shop.stores.count("leather", key), 0)
	assert_eq(w.ledger_problems.size(), 0)


func test_each_buys_what_it_needs() -> void:
	_village()
	var hunter: Household = h["hunter"]
	var shop: Household = h["shop"]
	var block := JobScripts.household_station(w, hunter.id, "butchering_block")
	w.create_items(block.pile, "hide", 3, hunter.owner_key(), "test")
	_clear(shop.stores, shop.owner_key(), ["shoes", "pack"])
	HouseholdPlanner.plan_all(w)
	var bark := 0
	for o: Dictionary in hunter.plan["orders"]["buy"]:
		if o["item"] == "bark":
			bark += int(o["qty"])
	check(bark >= 3 * HouseholdPlanner.BARK_PER_HIDE_G, "the hunter bids for bark for three hides: %d g" % bark)
	var leather := 0
	for o: Dictionary in shop.plan["orders"]["buy"]:
		if o["item"] == "leather":
			leather += int(o["qty"])
	check(leather >= 2, "the shop bids for leather for its shoes and packs: %d" % leather)


## A hired day cut short left a farm's flail in a hand's hands: it goes back to the farm.
func test_someone_elses_tools_go_back() -> void:
	_village()
	var farm: Household = h["t_farm_b"]
	var flail: ItemStack = null
	for inv: Inventory in HouseholdPlanner._household_inventories(w, farm):
		for stack in inv.stacks:
			if stack.item_id == "flail" and flail == null:
				flail = stack
				inv.remove_stack(stack)
	assert_true(flail != null, "the farm has a flail")
	var baker: Pawn = people["t_baker"][0]
	baker.inventory.add(flail)
	var offer := HouseholdJobs.ReturnGoods.new().offer(AIContext.new(w, baker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	check(float(offer["score"]) > TradeJobs.Leatherworker.new().offer(AIContext.new(w, baker, w.clock.tick, {}, {})).get("score", 0.0),
		"before trade work")
	assert_eq(_run(baker, offer["actions"]), "")
	assert_true(farm.stores.find(flail.id) != null, "back at the farm")
