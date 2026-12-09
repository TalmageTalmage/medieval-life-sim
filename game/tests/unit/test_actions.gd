extends TestCase
## Timed actions: walking, work at stations and sites, eating, sleeping, fuelling (GDD §30, §32).

const KG := 1000
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")


## A built village plus one person in a household, standing at its home.
func _setup(role_key: String, seed_value: int = 1) -> Dictionary:
	var w := WorldState.new(seed_value)
	var h := StartingVillage.build(w)
	var household: Household = h[role_key]
	var p := w.add_pawn("Test", household.name, household.id, Pawn.Sex.MALE, -30 * SimClock.DAYS_PER_YEAR)
	p.tile = household.home_tile
	p.attributes[Attributes.Id.STRENGTH] = 7
	p.ai_enabled = false  # these tests drive the actions by hand
	return {"w": w, "h": h, "p": p, "home": household}


func _run_until_idle(w: WorldState, p: Pawn, max_ticks: int = 200000) -> int:
	var ticks := 0
	while not p.actions.is_empty() and ticks < max_ticks:
		w.step()
		ticks += 1
	return ticks


func _give(w: WorldState, p: Pawn, item_id: String, qty: int) -> ItemStack:
	return w.create_items(p.inventory, item_id, qty, p.owner_key(), "test")[0]


func test_walking_speed() -> void:
	var s := _setup("reeve")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	p.tile = w.building_at(p.tile).door_outside
	var target: Vector2i = p.tile + Vector2i(30, 0)
	var path := w.find_path(p.tile, target)
	var cost := 0.0
	for i in range(1, path.size()):
		var step := 1.41421356 if (path[i].x != path[i - 1].x and path[i].y != path[i - 1].y) else 1.0
		cost += step * w.pathfinder().cost_at(path[i])
	p.actions = [JobScripts.go(target)]
	var ticks := _run_until_idle(w, p)
	assert_eq(p.tile, target)
	var expected := cost / (JobSystem.WALK_TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS)
	assert_near(ticks, expected, 2.0, "3 tiles a second, slower on rough ground")


func test_splitting_firewood_at_the_chopping_block() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var block := JobScripts.household_station(w, p.household_id, "chopping_block")
	var axe := _give(w, p, "axe", 1)
	p.set_skill_level("woodcutting", 10, 0)
	p.actions = JobScripts.work_at(block, "split_firewood", 2)
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(block.pile.count("log"), 4, "6 logs at the start, 2 split")
	assert_eq(block.pile.count("firewood"), 10, "5 bundles a log")
	assert_eq(block.pile.count("firewood", p.owner_key()), 10, "the household's firewood")
	assert_eq(axe.durability, 398, "1 wear per use")
	assert_true(p.skill_xp("woodcutting") > SkillSystem.xp_for_level(10), "learned something")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_skill_and_tiredness_change_work_time() -> void:
	var r := ContentDB.shared().recipe("forge_axe")
	var novice := WorkRules.work_ticks(r, 0, 1.0)
	var master := WorkRules.work_ticks(r, 20, 1.0)
	assert_eq(WorkRules.work_ticks(r, 10, 1.0), 2000, "2 hours at skill 10")
	assert_eq(novice, 2400)
	assert_eq(master, 1600)
	assert_eq(WorkRules.work_ticks(r, 10, 0.75), 2667, "exhausted")


func test_quality_follows_skill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for case in [[5, ItemStack.Quality.PLAIN], [10, ItemStack.Quality.PLAIN], [15, ItemStack.Quality.GOOD], [20, ItemStack.Quality.FINE]]:
		var counts := {}
		for i in 2000:
			var q := WorkRules.quality_tier(WorkRules.quality_value(case[0], WorkRules.roll(rng)))
			counts[q] = int(counts.get(q, 0)) + 1
		var best := -1
		for q in counts:
			if best == -1 or counts[q] > counts[best]:
				best = q
		assert_eq(best, case[1], "most common quality at skill %d: %s" % [case[0], counts])


func test_felling_with_and_without_the_licence() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	_give(w, p, "axe", 1)
	var tree := JobScripts.nearest_tree(w, p.tile)
	p.actions = JobScripts.work_site("fell_tree", tree)
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(str(w.trees[tree]["stage"]), "sapling", "coppice (D72): the stump sprouts again")
	assert_eq(int(w.trees[tree]["since"]), w.clock.day_index())
	assert_eq(p.inventory.count("log") + w.ground_at(tree).count("log"), 3)
	assert_eq(p.inventory.count("log"), 1, "carries one log with his axe; two left on the ground")
	assert_eq(w.ground_at(tree).count("log", p.owner_key()), 2)
	# A farmer with no licence: the logs stay the lord's, and it's timber theft.
	var s2 := _setup("h_farmer")
	var w2: WorldState = s2["w"]
	var thief: Pawn = s2["p"]
	_give(w2, thief, "axe", 1)
	var tree2 := JobScripts.nearest_tree(w2, thief.tile)
	thief.actions = JobScripts.work_site("fell_tree", tree2)
	_run_until_idle(w2, thief)
	assert_eq(thief.inventory.count("log", "faction:barony_of_hale"), 1)
	assert_eq(w2.events.size(), 1)
	assert_eq(w2.events[0]["crime"], "timber_theft")


## D72: the woodward fells and drags the tree's three logs and its bark to his chopping block
## in one trip, and the tree's stump is left to sprout again.
func test_the_woodward_drags_a_trees_logs_home_in_one_trip() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var home: Household = s["home"]
	_give(w, p, "axe", 1)
	var block := JobScripts.household_station(w, home.id, "chopping_block")
	for stack: ItemStack in block.pile.stacks.duplicate():
		w.destroy_items(block.pile, stack, stack.quantity, "test")
	w.clock.tick = 7 * SimClock.TICKS_PER_HOUR
	var offer: Dictionary = TradeJobs.Woodward.new().offer(AIContext.new(w, p, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "ww:%d:fell" % home.id, "logs run low: he fells")
	var walks := 0
	for a: Dictionary in offer["actions"]:
		if str(a["type"]) == "move":
			walks += 1
	assert_eq(walks, 2, "out to the tree and back, once")
	var mature := _mature_trees(w)
	p.actions = offer["actions"]
	_run_until_idle(w, p)
	assert_eq(block.pile.count("log", home.owner_key()), 3, "all three logs at the block")
	assert_eq(block.pile.count("bark", home.owner_key()), 2000, "and the bark")
	assert_eq(p.inventory.count("log"), 0)
	assert_eq(_mature_trees(w), mature - 1)
	assert_eq(w.trees.size(), 350, "a sapling where it stood")
	check(p.carried_kg(w.content) <= p.carry_capacity_kg(w.content), "nothing left on him beyond his own load")
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


func _mature_trees(w: WorldState) -> int:
	var n := 0
	for tile: Vector2i in w.trees:
		if str(w.trees[tile]["stage"]) == "mature":
			n += 1
	return n


func test_gathering_deadwood() -> void:
	var s := _setup("h_farmer")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var spot := JobScripts.nearest_tree(w, p.tile) + Vector2i(1, 0)
	w.deadwood[spot] = 2
	p.actions = JobScripts.work_site("gather_deadwood", spot)
	_run_until_idle(w, p)
	assert_eq(p.inventory.count("firewood", p.owner_key()), 1)
	assert_eq(w.deadwood[spot], 1)
	assert_eq(w.events.size(), 0, "residents may gather deadwood")


func test_deadwood_falls_every_morning() -> void:
	var w := WorldState.new(3)
	StartingVillage.build(w)
	w.run_ticks(3 * SimClock.TICKS_PER_DAY)
	var bundles := 0
	for tile in w.deadwood:
		bundles += w.deadwood[tile]
	check(bundles >= 15 and bundles <= 45, "about 10 a day: %d in 3 days" % bundles)


func test_charcoal_finishes_on_its_own() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var clamp := JobScripts.household_station(w, p.household_id, "charcoal_clamp")
	var block := JobScripts.household_station(w, p.household_id, "chopping_block")
	w.move_items(block.pile, clamp.pile, "log", 4)
	p.actions = JobScripts.work_at(clamp, "burn_charcoal")
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_false(clamp.batch.is_empty(), "smouldering")
	assert_eq(clamp.pile.count("log"), 0)
	p.actions = JobScripts.work_at(clamp, "burn_charcoal")
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "the Charcoal clamp is still busy")
	w.run_ticks(SimClock.hours_to_ticks(12.0) + StationSystem.PERIOD_TICKS)
	assert_true(clamp.batch.is_empty())
	assert_eq(clamp.pile.count("charcoal", p.owner_key()), 8)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_eating_sleeping_and_fuelling_at_home() -> void:
	var s := _setup("h_baker")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var home: Household = s["home"]
	var hearth := JobScripts.household_station(w, home.id, "hearth")
	p.hunger = 40.0
	p.rest = 80.0
	p.actions = [{"type": "eat", "item": "bread"}, {"type": "fuel", "station": hearth.id, "units": 2},
		{"type": "sleep", "until_rest": 95.0}]
	var fuel_before := hearth.fuel_hours
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(home.stores.count("bread"), 7)
	# Hunger and fuel keep draining through the meal, the fuelling and about 1.2 hours of sleep.
	var hours := w.clock.tick / 1000.0 - 6.0
	assert_near(p.hunger, 40.0 + 50.0 - 4.0 * hours, 0.5, "a meal gives +50")
	assert_eq(home.stores.count("firewood"), 10)
	assert_near(hearth.fuel_hours, fuel_before + 16.0 - hours, 0.2, "2 bundles, 8 hours each")
	assert_true(p.rest >= 95.0 and not p.asleep)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_a_failed_action_drops_the_queue() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var block := JobScripts.household_station(w, p.household_id, "chopping_block")
	p.actions = JobScripts.work_at(block, "split_firewood")
	p.actions.append({"type": "wait", "ticks": 5})
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "needs a working axe")
	assert_eq(block.user_id, 0, "the block is free again")


func test_carrying_is_limited_by_strength() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var home: Household = s["home"]
	p.actions = [JobScripts.take("home:%d" % home.id, "firewood", 40)]
	_run_until_idle(w, p)
	assert_eq(p.inventory.count("firewood"), 9, "Strength 7 carries 46 kg: 9 bundles of 5 kg")
	p.actions = [JobScripts.drop("home:%d" % home.id, "firewood", 4)]
	_run_until_idle(w, p)
	assert_eq(p.inventory.count("firewood"), 5)
	assert_eq(home.stores.count("firewood"), 35)


func test_sowing_and_harvesting() -> void:
	var s := _setup("h_farmer")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var field_tile := w.plan.hamlet_field.position
	_give(w, p, "grain", 1 * KG)
	p.actions = JobScripts.work_site("sow_wheat", field_tile)
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(p.inventory.count("grain"), 750, "250 g of seed per tile")
	assert_true(w.crops.has(field_tile))
	assert_false(w.is_ripe(w.crops[field_tile]))
	w.crops[field_tile]["sown_day"] -= 7  # a week on (the farmer would starve waiting: nobody feeds him until 4b)
	assert_true(w.is_ripe(w.crops[field_tile]))
	_give(w, p, "sickle", 1)
	p.actions = JobScripts.work_site("harvest_wheat", field_tile)
	_run_until_idle(w, p)
	assert_eq(p.inventory.count("wheat_sheaf", p.owner_key()), 1)
	assert_false(w.crops.has(field_tile))


func test_repairing_a_tool_lowers_its_maximum() -> void:
	var s := _setup("smith")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var forge: Station = w.stations_of("forge")[0]
	var axe := _give(w, p, "axe", 1)
	axe.durability = 10
	p.actions = JobScripts.work_at(forge, "repair_tool")
	p.actions[1]["target"] = axe.id
	_run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(axe.max_durability, 320, "400 x 0.8")
	assert_eq(axe.durability, 170, "+50% of the new maximum")
	assert_eq(forge.pile.count("charcoal"), 19)


func test_the_demo_woodcutting_round() -> void:
	var s := _setup("woodward")
	var w: WorldState = s["w"]
	var p: Pawn = s["p"]
	var home: Household = s["home"]
	_give(w, p, "axe", 1)
	p.set_skill_level("woodcutting", 6, 0)
	var hearth := JobScripts.household_station(w, home.id, "hearth")
	var firewood_before := home.stores.count("firewood")
	p.actions = JobScripts.woodcutting_round(w, p)
	var ticks := _run_until_idle(w, p)
	assert_eq(p.last_failure, "")
	assert_eq(_mature_trees(w), 349)
	assert_eq(w.trees.size(), 350, "a sapling where it stood")
	assert_eq(home.stores.count("firewood"), firewood_before + 8 - 1, "brought 8 home, burned 1")
	var block := JobScripts.household_station(w, home.id, "chopping_block")
	assert_eq(block.pile.count("firewood"), 7, "15 split, 8 taken home")
	assert_eq(block.pile.count("log"), 6, "the 6 old logs are still there")
	check(hearth.fuel_hours > 8.0, "the hearth was fed")
	check(ticks > 1000 and ticks < 20000, "took %d ticks (%.1f in-game hours)" % [ticks, ticks / 1000.0])
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_twin_worlds_with_workers_hash_identically() -> void:
	var hashes := []
	for i in 2:
		var s := _setup("woodward", 4)
		var w: WorldState = s["w"]
		var p: Pawn = s["p"]
		_give(w, p, "axe", 1)
		p.actions = JobScripts.woodcutting_round(w, p)
		w.run_ticks(w.ticks_until_next_day())
		hashes.append(w.daily_hashes[0])
	assert_eq(hashes[0], hashes[1])
