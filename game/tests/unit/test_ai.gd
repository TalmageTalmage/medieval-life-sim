extends TestCase
## The villagers (GDD §23-26) and the utility AI (step 4b).


func _village(seed_value: int = 1) -> Array:
	var w := WorldState.new(seed_value)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	return [w, h, people]


func test_the_villagers_match_the_design() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var people: Dictionary = built[2]
	assert_eq(w.people.size(), 36, "37 with the player, who arrives in 1b")
	var sizes := {"h_farmer": 3, "h_baker": 2, "woodward": 2, "hunter": 1, "reeve": 1, "manor": 5, "smith": 3, "shop": 2,
		"inn": 3, "t_baker": 2, "carter": 2, "t_farm_a": 4, "t_farm_b": 3, "t_farm_c": 3}
	for key in sizes:
		assert_eq((h[key] as Household).member_ids.size(), sizes[key], key)
	for p in people["h_farmer"] + people["t_farm_a"] + people["t_farm_b"]:
		check((p as Pawn).status == Pawn.Status.SERF, "%s is a serf" % (p as Pawn).full_name())
	for p in people["t_farm_c"]:
		check((p as Pawn).status == Pawn.Status.FREE, "the third town farm is free")
	var lord: Pawn = people["manor"][0]
	assert_eq(lord.status, Pawn.Status.NOBLE)
	assert_eq((w.factions["barony_of_hale"] as Faction).leader_id, lord.id)
	var woodward: Pawn = people["woodward"][0]
	check(woodward.attribute(Attributes.Id.STRENGTH) >= 7, "the woodward can carry a log and his axe")
	check(woodward.skill_level("woodcutting") >= 6, "and knows his trade")
	assert_eq(woodward.family.get(people["woodward"][1].id, ""), "spouse")
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		var worn := []
		for s in p.worn_clothing():
			worn.append(s.item_id)
		check(worn.has("tunic") and worn.has("shoes"), "%s is dressed" % p.full_name())
		check(p.traits.size() >= 1 and p.traits.size() <= 2, "%s has 1-2 traits" % p.full_name())
	check(woodward.equipped(Pawn.SLOT_MAIN_HAND) != null, "the woodward has his axe in hand")
	assert_eq((h["h_farmer"] as Household).stores.count("flail"), 1)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_the_same_seed_makes_the_same_people() -> void:
	var a: WorldState = _village(7)[0]
	var b: WorldState = _village(7)[0]
	var c: WorldState = _village(8)[0]
	assert_eq(a.compute_hash(), b.compute_hash())
	var names_a := []
	var names_c := []
	for pawn_id in a.people_ids():
		names_a.append((a.people[pawn_id] as Pawn).full_name())
		names_c.append((c.people[pawn_id] as Pawn).full_name())
	assert_ne(names_a, names_c, "another seed, other names")


func test_a_day_in_the_village() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var bread_before := (h["h_baker"] as Household).stores.count("bread")
	w.run_ticks(w.ticks_until_next_day() + 6 * SimClock.TICKS_PER_HOUR)  # to 06:00 on day 2
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		check(p.alive, "%s is alive" % p.full_name())
		check(p.hunger > 30.0, "%s isn't hungry (%.0f)" % [p.full_name(), p.hunger])
		check(p.rest > 60.0, "%s slept (%.0f)" % [p.full_name(), p.rest])
	for s in w.stations_of("hearth"):
		check(s.fuel_hours > 0.0, "hearth %d is still burning" % s.id)
	var sown := 0
	for tile in (h["h_farmer"] as Household).field_tiles:
		if w.crops.has(tile):
			sown += 1
	check(sown >= 200, "the hamlet farmers sowed %d of 300 tiles on the first day" % sown)
	check((h["h_baker"] as Household).stores.count("bread") > bread_before, "the hamlet baker baked")
	var eaten := 0
	for summary in w.ledger.history:
		for key in summary["flows"]:
			if str(key).ends_with("|eaten"):
				eaten += int(summary["flows"][key])
	check(eaten > 0, "people ate")
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))
	# A one-person shop is shut while its keeper is out: the hunter at the inn in town on market day (D60).
	check(w.ai.failure_counts.size() <= 4, "few failed jobs: %s" % w.ai.failure_counts)


func test_everyone_is_in_bed_at_night() -> void:
	var built := _village()
	var w: WorldState = built[0]
	w.run_ticks(23 * SimClock.TICKS_PER_HOUR - w.clock.tick)  # 23:00 on day 1
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		var station := w.station_at(p.tile)
		check(p.asleep, "%s is asleep" % p.full_name())
		check(station != null and station.def_id == "bed", "%s is in a bed" % p.full_name())


func test_working_hours_follow_traits() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var p: Pawn = built[2]["smith"][0]
	p.traits = PackedStringArray(["lazy"])
	w.clock.tick = 15 * SimClock.TICKS_PER_HOUR  # 15:00
	assert_false(AIContext.new(w, p, w.clock.tick, {}, {}).is_work_time(), "lazy: done by about 15:00")
	p.traits = PackedStringArray(["industrious"])
	w.clock.tick = 18 * SimClock.TICKS_PER_HOUR + 500  # 18:30
	assert_true(AIContext.new(w, p, w.clock.tick, {}, {}).is_work_time(), "industrious: until about 19:00")
	p.traits = PackedStringArray()
	assert_false(AIContext.new(w, p, w.clock.tick, {}, {}).is_work_time())


func test_starving_people_drop_their_work_to_eat() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var hunter: Pawn = built[2]["hunter"][0]  # has smoked venison at home
	hunter.actions = [{"type": "wait", "ticks": 5000}]
	hunter.job_kind = "rest"
	hunter.hunger = 10.0
	w.run_ticks(AISystem.PERIOD_TICKS * 2)
	assert_eq(hunter.job_kind, "eat")


func test_the_woodward_fells_when_logs_run_low() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var block := JobScripts.household_station(w, (h["woodward"] as Household).id, "chopping_block")
	var logs: Array[ItemStack] = block.pile.take("log", 6, w.ids)
	for s in logs:
		w.ledger.consumed("log", s.quantity, "test")
	var trees_before := _mature_trees(w)
	w.run_ticks(w.ticks_until_next_day() + 18 * SimClock.TICKS_PER_HOUR)
	check(_mature_trees(w) < trees_before, "felled %d trees" % (trees_before - _mature_trees(w)))
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


func _mature_trees(w: WorldState) -> int:
	var n := 0
	for tile: Vector2i in w.trees:
		if str(w.trees[tile]["stage"]) == "mature":
			n += 1
	return n


func test_the_village_is_deterministic() -> void:
	var a: WorldState = _village(3)[0]
	var b: WorldState = _village(3)[0]
	a.run_ticks(a.ticks_until_next_day() + 6000)
	b.run_ticks(b.ticks_until_next_day() + 6000)
	assert_eq(a.daily_hashes, b.daily_hashes)
	assert_eq(a.compute_hash(), b.compute_hash())


## A job cut short can leave the household's only axe in the hands of someone who can't fell
## (a log needs 40 kg of room). With nothing else to do, they take it home, where the woodward
## finds it.
func test_an_idle_person_puts_the_households_tools_and_coin_away() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var people: Dictionary = built[2]
	var wood: Household = h["woodward"]
	var key := wood.owner_key()
	var ralph: Pawn = people["woodward"][0]
	var agnes: Pawn = people["woodward"][1]
	var axe: ItemStack = null
	for inv: Inventory in [wood.stores, ralph.inventory, agnes.inventory]:
		for stack in inv.stacks:
			if stack.item_id == "axe" and axe == null:
				axe = stack
				inv.remove_stack(stack)
	assert_true(axe != null, "the woodward has an axe")
	agnes.inventory.add(axe)
	w.create_items(agnes.inventory, "coin", 7, key, "test")
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR
	agnes.tile = wood.home_tile + Vector2i(4, 4)
	var HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
	var offer := HouseholdJobs.PutAway.new().offer(AIContext.new(w, agnes, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	check(float(offer["score"]) > 1.0 and float(offer["score"]) < 10.0, "only instead of resting")
	agnes.ai_enabled = false
	JobSystem.abort(w, agnes)
	agnes.actions = offer["actions"]
	for i in 2000:
		w.step()
		if agnes.actions.is_empty():
			break
	assert_true(wood.stores.find(axe.id) != null, "the axe is at home")
	assert_eq(agnes.inventory.count("coin", key), 0, "and the coin")
	assert_true(HouseholdJobs.PutAway.new().offer(AIContext.new(w, agnes, w.clock.tick, {}, {})).is_empty(), "nothing left to put away")
	# Grain left in hand (a carry that failed) goes home too, where the cook finds it (D36).
	w.create_items(agnes.inventory, "grain", 10 * 1000, key, "test")
	offer = HouseholdJobs.PutAway.new().offer(AIContext.new(w, agnes, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the grain goes home")
	agnes.actions = offer["actions"]
	for i in 2000:
		w.step()
		if agnes.actions.is_empty():
			break
	assert_eq(agnes.inventory.count("grain", key), 0)
	check(wood.stores.count("grain", key) >= 10 * 1000, "at home")
	var fetch: Variant = AIContext.new(w, ralph, w.clock.tick, {}, {}).fetch_tool("axe")
	assert_true(fetch != null, "Ralph can fetch it from home")
	assert_eq(w.ledger_problems.size(), 0)
