extends TestCase
## Flax and linen (GDD §30, D38; step 12b): each farm's flax plot, its retting pit by the stream,
## scutching into fibre; the shop's spinning, weaving and sewing, and what each buys and sells.

const KG := 1000
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")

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


## 08:00 on the first day of summer, when the flax plot isn't to be sown.
func _summer() -> void:
	w.clock.tick = SimClock.DAYS_PER_SEASON * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)


func _run(p: Pawn, actions: Array, limit: int = 8000) -> String:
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


func _ctx(p: Pawn) -> AIContext:
	return AIContext.new(w, p, w.clock.tick, {}, {})


func test_the_chain_is_in_the_content() -> void:
	var db := ContentDB.shared()
	var flax := db.plant("flax")
	assert_eq(flax.seed_item, "flax_seed")
	assert_eq(flax.seed_per_tile, 20)
	assert_eq(flax.harvest_recipe, "pull_flax")
	assert_eq(db.recipe("pull_flax").outputs, {"flax_straw": 1 * KG, "flax_seed": 40}, "a kg of straw and twice its seed a tile")
	assert_near(db.recipe("ret_flax").wait_hours, 144.0, 0.001, "6 days in the stream")
	assert_eq(db.recipe("scutch_flax").inputs["retted_flax"], 1 * KG)
	assert_eq(db.recipe("scutch_flax").outputs["flax_fibre"], 200, "5 kg of straw to a kg of fibre")
	assert_near(db.recipe("spin_yarn").work_minutes * 10.0, 600.0, 0.001, "10 hours to spin a kg")
	assert_eq(db.recipe("weave_linen").inputs["linen_yarn"], 1 * KG)
	assert_eq(int(db.recipe("sew_tunic").outputs["tunic"]), 1)
	assert_eq(int(db.recipe("sew_hoods").outputs["hood"]), 2)
	assert_eq(int(db.recipe("cut_linen_strips").outputs["linen_strips"]), 20)
	assert_eq(db.item("tunic").origin, ItemDef.Origin.MADE, "tunics are made now, not only starting stock")
	assert_eq(db.item("cloak").origin, ItemDef.Origin.WORLD_STOCK, "cloaks are wool: still imported")


func test_a_farm_sows_and_pulls_its_flax() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var key := farm.owner_key()
	var croft: Pawn = people["h_farmer"][0]
	var seed_before := farm.stores.count("flax_seed", key)
	var offer := TradeJobs.Farmer._flax(_ctx(croft))
	assert_eq(str(offer.get("tag", "")), "flax:%d:sow" % farm.id, "spring: the plot is sown")
	assert_eq(_run(croft, offer["actions"]), "")
	var sown := 0
	for tile in farm.flax_tiles:
		if w.crops.has(tile):
			sown += 1
			assert_eq(str(w.crops[tile]["plant"]), "flax")
	assert_eq(sown, 25, "the whole plot")
	assert_eq(farm.stores.count("flax_seed", key), seed_before - 25 * 20)
	for tile in farm.field_tiles:
		check(not w.crops.has(tile), "no flax on the wheat strip")
		break
	for tile in farm.flax_tiles:
		w.crops[tile]["sown_day"] = w.clock.day_index() - 7  # ripe
	offer = TradeJobs.Farmer._pull_flax(_ctx(croft))
	assert_false(offer.is_empty(), "ripe flax to pull")
	assert_eq(_run(croft, offer["actions"]), "")
	assert_eq(farm.stores.count("flax_straw", key), 25 * KG, "25 kg of straw home")
	assert_eq(farm.stores.count("flax_seed", key), seed_before - 25 * 20 + 25 * 40, "and next year's seed")
	for tile in farm.flax_tiles:
		check(not w.crops.has(tile), "pulled")
		break
	assert_eq(w.ledger_problems.size(), 0)


func test_a_farm_rets_and_scutches() -> void:
	_village()
	_summer()
	var farm: Household = h["t_farm_a"]
	var key := farm.owner_key()
	var robert: Pawn = people["t_farm_a"][0]
	var pit := JobScripts.household_station(w, farm.id, "retting_pit")
	assert_true(w.plan.beyond_stream(pit.tile + Vector2i(-1, 0)), "the pit is on the stream's bank")
	w.create_items(farm.stores, "flax_straw", 10 * KG, key, "test")
	var offer := TradeJobs.Farmer._flax(_ctx(robert))
	assert_eq(str(offer.get("tag", "")), "flax:%d:ret" % farm.id, "the straw to the stream")
	assert_eq(_run(robert, offer["actions"], 20000), "")
	assert_eq(int(pit.batch.get("loads", 0)), 10, "10 kg in one batch")
	assert_eq(farm.stores.count("flax_straw", key), 0)
	w.clock.tick = int(pit.batch["done_tick"])
	StationSystem.new().run(w, w.clock.tick)
	assert_eq(pit.pile.count("retted_flax", key), 10 * KG, "retted after 6 days")
	w.clock.tick = (w.clock.day_index() + 1) * SimClock.TICKS_PER_DAY + 8 * SimClock.TICKS_PER_HOUR
	HouseholdPlanner.plan_all(w)
	offer = TradeJobs.Farmer._flax(_ctx(robert))
	assert_eq(str(offer.get("tag", "")), "flax:%d:fetch" % farm.id)
	assert_eq(_run(robert, offer["actions"], 20000), "")
	assert_eq(farm.stores.count("retted_flax", key), 10 * KG, "home")
	var target := int(farm.plan["targets"].get("flax_fibre", 0))
	check(target > 0, "fibre pays: a target")
	offer = TradeJobs.Farmer._flax(_ctx(robert))
	assert_eq(str(offer.get("tag", "")), "flax:%d:scutch" % farm.id)
	assert_eq(_run(robert, offer["actions"], 20000), "")
	var fibre := farm.stores.count("flax_fibre", key)
	check(fibre > 0 and fibre <= maxi(target, 200), "scutched toward its target: %d g of %d" % [fibre, target])
	assert_eq(farm.stores.count("retted_flax", key), 10 * KG - fibre * 5, "5 kg of retted flax to a kg of fibre")
	assert_eq(w.ledger_problems.size(), 0)


func test_the_shop_spins_weaves_and_sews() -> void:
	_village()
	var shop: Household = h["shop"]
	var key := shop.owner_key()
	assert_true(JobScripts.household_station(w, shop.id, "loom") != null, "a loom in the shop")
	_clear(shop.stores, key, ["tunic"])
	w.create_items(shop.stores, "flax_fibre", 400, key, "test")
	HouseholdPlanner.plan_all(w)
	check(int(shop.plan["targets"].get("tunic", 0)) > 0, "tunics pay: a target")
	var mercer: Pawn = people["shop"][0]
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + 7 * SimClock.TICKS_PER_HOUR
	var offer := TradeJobs.Weaver.new().offer(_ctx(mercer))
	assert_false(offer.is_empty(), "fibre to spin")
	assert_eq(_run(mercer, offer["actions"]), "")
	assert_eq(shop.stores.count("linen_yarn", key), 400, "4 hours, 400 g of yarn")
	assert_eq(shop.stores.count("flax_fibre", key), 0)
	w.create_items(shop.stores, "linen_yarn", 600, key, "test")
	offer = TradeJobs.Weaver.new().offer(_ctx(mercer))
	assert_eq(_run(mercer, offer["actions"]), "")
	assert_eq(shop.stores.count("linen", key), 1, "a bolt from a kg of yarn, at the loom")
	offer = TradeJobs.Weaver.new().offer(_ctx(mercer))
	assert_eq(_run(mercer, offer["actions"]), "")
	assert_eq(shop.stores.count("tunic", key), 1, "a tunic, straight to the counter")
	assert_eq(shop.stores.count("linen", key), 0)
	assert_eq(w.ledger_problems.size(), 0)


func test_the_shop_buys_fibre_and_the_farms_sell_it() -> void:
	_village()
	var shop: Household = h["shop"]
	var farm: Household = h["t_farm_b"]
	_clear(shop.stores, shop.owner_key(), ["tunic", "hood"])
	w.create_items(farm.stores, "flax_fibre", 3 * KG, farm.owner_key(), "test")
	HouseholdPlanner.plan_all(w)
	var bid := 0
	for o: Dictionary in shop.plan["orders"]["buy"]:
		if o["item"] == "flax_fibre":
			bid += int(o["qty"])
	check(bid >= 6 * KG, "fibre for 6 tunics and 6 hoods (9 bolts): %d g" % bid)
	var ask := 0
	for o: Dictionary in farm.plan["orders"]["sell"]:
		if o["item"] == "flax_fibre":
			ask += int(o["qty"])
	assert_eq(ask, 3 * KG, "the farm offers its fibre")
	assert_true(CarterTrade.GOODS.has("flax_fibre"), "the carter carries it between the boards")


func test_the_flax_plots_survive_a_save() -> void:
	_village()
	var farm: Household = h["h_farmer"]
	var loaded := WorldState.from_save_state(w.get_save_state())
	var again: Household = loaded.households[farm.id]
	assert_eq(again.field_tiles.size(), 300, "the wheat strip")
	assert_eq(again.flax_tiles.size(), 25, "and the flax plot")
	assert_eq(again.flax_tiles[0], farm.flax_tiles[0])


## A farm with no retted flax has no fibre to make, so the task isn't on its agenda (and doesn't
## keep its people from hiring out, Labour); with retted flax at home, it is.
func test_fibre_to_make_only_with_retted_flax() -> void:
	_village()
	_summer()
	var farm: Household = h["t_farm_c"]
	assert_true(farm.plan["targets"].has("flax_fibre"), "fibre pays")
	var tasks := []
	for entry: Dictionary in farm.plan["agenda"]:
		tasks.append("%s %s" % [entry["task"], entry.get("item", "")])
	check(not tasks.has("make flax_fibre"), "nothing to scutch: %s" % [tasks])
	w.create_items(farm.stores, "retted_flax", 5 * KG, farm.owner_key(), "test")
	farm.plan = HouseholdPlanner.plan_household(w, farm)
	tasks.clear()
	for entry: Dictionary in farm.plan["agenda"]:
		tasks.append("%s %s" % [entry["task"], entry.get("item", "")])
	check(tasks.has("make flax_fibre"), "retted flax at home: %s" % [tasks])
