extends TestCase
## The lord's deer (GDD §31): where they live, when they run, how the herd grows, and
## hunting them with a bow (GDD §30, §36): the shot, the kill, the carcass and the right.

const Village := preload("res://tests/support/village.gd")
const HOUR := SimClock.TICKS_PER_HOUR
const DAY := SimClock.TICKS_PER_DAY


## A forest tile with forest all round it, well inside the forest.
static func _deep_forest(w: WorldState) -> Vector2i:
	var x := 300
	return Vector2i(x, w.plan.forest_edge_y[x] - 25)


static func _hunter(w: WorldState, at: Vector2i, licensed: bool) -> Pawn:
	var p := Village.pawn(w, 5)  # Dena, of the Wood household
	p.tile = at
	p.set_skill_level("archery", 6, 0)
	p.set_skill_level("stealth", 5, 0)
	var h: Household = w.households[p.household_id]
	var bow := w.create_items(p.inventory, "hunting_bow", 1, h.owner_key(), "test")[0]
	p.equip(bow, w.content)
	w.create_items(p.inventory, "arrow", 20, h.owner_key(), "test")
	w.ownership.set_owner("lords_forest", Ownership.faction(Village.BARONY))
	if licensed:
		w.ownership.grant(Ownership.RightKind.LICENSED, "hunting_licence", "lords_forest", h.owner_key(),
			Ownership.faction(Village.BARONY), 0)
	return p


func test_the_starting_herd_lives_in_the_forest() -> void:
	var w := WorldState.new(1)
	StartingVillage.build(w)
	var herd := w.herd("deer")
	assert_eq(herd.size(), 16, "16 deer at the start (GDD §41)")
	for a in herd:
		assert_true(FaunaSystem.can_stand(w, a.tile), "deer %d on forest floor at %s" % [a.id, a.tile])
		assert_eq(a.hp, 50.0)
	var again := WorldState.new(1)
	StartingVillage.build(again)
	assert_eq(again.herd("deer")[5].tile, herd[5].tile, "the same seed places the same herd")


func test_deer_run_from_someone_close_unless_they_are_stealthy_or_it_is_dark() -> void:
	var def := ContentDB.shared().animal("deer")
	var w := Village.build()
	var p := Village.pawn(w, 7)
	assert_near(FaunaSystem.notice_distance(def, p, 1.0), 8.0, 0.001, "(8 - Stealth) x light")
	p.set_skill_level("stealth", 5, 0)
	assert_near(FaunaSystem.notice_distance(def, p, 1.0), 3.0, 0.001)
	assert_near(FaunaSystem.notice_distance(def, p, 0.25), 0.75, 0.001, "a moonlit night")
	# In the forest by day: someone 6 tiles away sends a deer running; a stealthy one doesn't.
	w.clock.tick = 12 * HOUR
	var spot := _deep_forest(w)
	var deer := w.add_animal("deer", spot)
	var stalker := _hunter(w, spot + Vector2i(6, 0), false)
	for pawn_id in w.people_ids():
		if pawn_id != stalker.id:
			(w.people[pawn_id] as Pawn).tile = Vector2i(5, 180)  # out of the way
	w.run_ticks(FaunaSystem.DECIDE_TICKS)
	assert_eq(deer.state != "flee", true, "Stealth 5: noticed only within 3 tiles")
	stalker.set_skill_level("stealth", 0, 0)
	w.run_ticks(FaunaSystem.DECIDE_TICKS)
	assert_eq(deer.state, "flee", "Stealth 0: noticed within 8 tiles")
	var start := Vector2(deer.tile).distance_to(Vector2(stalker.tile))
	w.run_ticks(30)
	assert_true(Vector2(deer.tile).distance_to(Vector2(stalker.tile)) > start + 10.0, "it runs away, fast")
	assert_true(FaunaSystem.can_stand(w, deer.tile), "and stays in the forest")


func test_the_herd_grows_a_quarter_a_year_in_spring_up_to_its_capacity() -> void:
	var w := Village.build()
	var spot := _deep_forest(w)
	for i in 16:
		w.add_animal("deer", spot + Vector2i(i % 4, i / 4))
	var fauna := FaunaSystem.new()
	w.clock.tick = 5 * HOUR  # a spring morning
	fauna.births(w)
	assert_eq(w.herd("deer").size(), 17, "16 x 25% over 4 spring days: 1 a day")
	for i in 3:
		fauna.births(w)
	assert_eq(w.herd("deer").size(), 20, "4 a year")
	w.clock.tick = 5 * DAY + 5 * HOUR  # summer
	fauna.births(w)
	assert_eq(w.herd("deer").size(), 20, "births only in spring")
	w.clock.tick = 5 * HOUR
	for i in 40:
		fauna.births(w)
	assert_eq(w.herd("deer").size(), 24, "never above the capacity of 24")
	var few := Village.build()
	for i in 3:
		few.add_animal("deer", spot)
	few.clock.tick = 5 * HOUR
	for i in 8:
		FaunaSystem.new().births(few)
	assert_eq(few.herd("deer").size(), 3, "no births below 4")


func test_a_wound_heals_in_a_day() -> void:
	var w := Village.build()
	var deer := w.add_animal("deer", _deep_forest(w))
	deer.hp = 20.0
	for p in w.people.values():
		(p as Pawn).tile = Vector2i(5, 180)
	w.run_ticks(12 * HOUR)
	assert_near(deer.hp, 45.0, 0.01, "50 HP back over 24 hours")
	w.run_ticks(12 * HOUR)
	assert_eq(deer.hp, 50.0)


func test_the_bow_rules() -> void:
	assert_near(Hunting.hit_chance(6, 8.0, 1.0, false), 0.68, 0.0001, "50% + 3% x Archery within 10 tiles")
	assert_near(Hunting.hit_chance(6, 15.0, 1.0, false), 0.58, 0.0001, "-2% a tile beyond 10")
	assert_near(Hunting.hit_chance(6, 8.0, 0.2, false), 0.34, 0.0001, "x0.5 in the dark")
	assert_near(Hunting.hit_chance(6, 8.0, 1.0, true), 0.53, 0.0001, "-15% against a moving target")
	assert_near(Hunting.vital_chance(6), 0.32, 0.0001)
	assert_near(Hunting.damage(6, 5, 8.0, false), 22.0 * 0.88 * 1.0, 0.0001, "22 x skill and strength factors")
	assert_near(Hunting.damage(6, 5, 8.0, true), 22.0 * 0.88 * 1.5, 0.0001, "a vital hit x1.5")
	assert_near(Hunting.damage(6, 5, 40.0, false), 22.0 * 0.88 * 0.5, 0.0001, "half at the bow's reach")
	assert_eq(Hunting.draw_ticks(6), 10, "1.2 s x (1 - 0.025 x Archery)")


func test_a_shot_uses_an_arrow_and_startles_the_deer() -> void:
	var w := Village.build()
	w.clock.tick = 12 * HOUR
	var spot := _deep_forest(w)
	var deer := w.add_animal("deer", spot)
	var p := _hunter(w, spot + Vector2i(8, 0), true)
	var shot := Hunting.shoot(w, p, deer, w.clock.tick)
	assert_false(shot.is_empty())
	assert_eq(p.inventory.count("arrow"), 19, "one arrow loosed")
	var in_deer := deer.inventory.count("arrow")
	var g := w.ground_at(spot)
	var on_ground := g.count("arrow") if g != null else 0
	var lost := int(w.ledger.totals.get("arrow", {}).get(Ledger.DESTROYED, 0))
	assert_eq(in_deer + on_ground + lost, 1, "in the deer, on the ground, or broken")
	if shot["hit"]:
		assert_eq(in_deer + lost, 1, "a hit arrow is in the deer unless it broke")
	if not shot["killed"]:
		assert_eq(deer.state, "flee", "hit or miss, it runs")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_a_licensed_kill_is_the_hunters_and_poaching_stays_the_lords() -> void:
	for licensed in [true, false]:
		var w := Village.build()
		w.clock.tick = 12 * HOUR
		var spot := _deep_forest(w)
		var deer := w.add_animal("deer", spot)
		var p := _hunter(w, spot + Vector2i(5, 0), licensed)
		var h: Household = w.households[p.household_id]
		w.move_items(p.inventory, deer.inventory, "arrow", 2, h.owner_key())  # from earlier hits
		var witness := Village.pawn(w, 6)
		witness.tile = spot + Vector2i(0, 3)
		var tile := Hunting.kill(w, p, deer)
		assert_eq(tile, spot)
		assert_false(w.animals.has(deer.id), "the deer is gone")
		var g := w.ground_at(spot)
		assert_eq(g.count("deer_carcass"), 1, "the carcass lies where it fell")
		assert_eq(g.count("arrow", h.owner_key()), 2, "with the arrows that were in it, still the hunter's")
		var owner := h.owner_key() if licensed else Ownership.faction(Village.BARONY)
		assert_eq(g.count("deer_carcass", owner), 1, "licensed: the hunter's; poached: the lord's")
		var crimes := 0
		for e in w.events:
			if e["type"] == "crime":
				crimes += 1
				assert_eq(e["crime"], "poaching")
				assert_true((e["witnesses"] as Array).has(witness.id), "seen by whoever was near")
		assert_eq(crimes, 0 if licensed else 1)
		assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_the_hunt_action_closes_in_shoots_and_kills() -> void:
	var w := Village.build()
	w.clock.tick = 8 * HOUR
	var spot := _deep_forest(w)
	var deer := w.add_animal("deer", spot)
	var p := _hunter(w, spot + Vector2i(25, 0), true)
	for other in w.people.values():
		if other != p:
			(other as Pawn).tile = Vector2i(5, 180)
	p.ai_enabled = false
	p.actions = [{"type": "hunt", "animal": deer.id, "until": w.clock.tick + 4 * HOUR}]
	var ticks := 0
	while not p.actions.is_empty() and ticks < 4 * HOUR:
		w.step()
		ticks += 1
	assert_eq(p.last_failure, "", "the hunt ended without failing")
	assert_false(w.animals.has(deer.id), "the deer was killed")
	var carcasses := 0
	for tile in w.ground:
		carcasses += (w.ground[tile] as Inventory).count("deer_carcass", p.owner_key())
	assert_eq(carcasses, 1)
	assert_true(p.skill_xp("archery") > SkillSystem.xp_for_level(6), "Archery gained by shooting")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_the_hunt_gives_up_in_time_or_without_arrows() -> void:
	var w := Village.build()
	w.clock.tick = 8 * HOUR
	var spot := _deep_forest(w)
	var deer := w.add_animal("deer", spot)
	var p := _hunter(w, spot + Vector2i(25, 0), true)
	p.ai_enabled = false
	p.actions = [{"type": "hunt", "animal": deer.id, "until": w.clock.tick + 10}]
	w.run_ticks(20)
	assert_true(p.actions.is_empty())
	assert_eq(p.last_failure, "the deer got away")
	for s in p.inventory.stacks.duplicate():
		if s.item_id == "arrow":
			w.destroy_items(p.inventory, s, s.quantity, "test")
	p.actions = [{"type": "hunt", "animal": deer.id, "until": w.clock.tick + HOUR}]
	w.run_ticks(2)
	assert_eq(p.last_failure, "no arrows left")


func test_the_smokehouse_takes_a_deer_in_one_batch() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 5)
	var h: Household = w.households[p.household_id]
	var smokehouse := w.add_station("smokehouse", Vector2i(60, 120), h.owner_key(), h.id)
	p.tile = Vector2i(61, 120)
	w.create_items(p.inventory, "venison_raw", 15000, h.owner_key(), "test")
	w.create_items(smokehouse.pile, "firewood", 8, h.owner_key(), "test")
	p.ai_enabled = false
	p.actions = [{"type": "work", "recipe": "smoke_venison", "station": smokehouse.id, "count": 4}]
	w.run_ticks(2 * HOUR)
	assert_true(p.actions.is_empty())
	assert_eq(int(smokehouse.batch.get("loads", 0)), 3, "15 kg: three whole loads of 4 kg")
	assert_eq(p.inventory.count("venison_raw"), 3000, "the rest is left")
	w.run_ticks(6 * HOUR)
	assert_true(smokehouse.batch.is_empty(), "done 6 hours after the last load")
	assert_eq(smokehouse.pile.count("venison_smoked"), 12000)
	assert_eq(smokehouse.pile.count("firewood"), 2, "2 firewood a load")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_the_hunter_hunts_while_the_herd_is_above_ten() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var hunter: Household = village["hunter"]
	for s in hunter.stores.stacks.duplicate():
		if s.item_id == "venison_smoked":
			w.destroy_items(hunter.stores, s, s.quantity, "test")
	var plan := HouseholdPlanner.plan_household(w, hunter)
	var hunt_tasks: Array = (plan["agenda"] as Array).filter(func(e: Dictionary) -> bool: return e["task"] == "hunt")
	assert_eq(hunt_tasks.size(), 1, "no venison and 16 deer: hunt")
	assert_eq(int(plan["hunt"]["herd"]), 16)
	# Smoking venison for sale no longer pays (firewood dear): he still hunts for his own table.
	w.market.boards[hunter.settlement]["reference"]["firewood"] = 1.0
	w.market.boards[hunter.settlement]["reference"]["venison_smoked"] = 2.3 / 1000.0
	plan = HouseholdPlanner.plan_household(w, hunter)
	assert_false(plan["targets"].has("venison_smoked"), "nothing kept for sale")
	assert_eq(int(plan["hunt"]["target_g"]), 2000, "2 days of his own meals")
	hunt_tasks = (plan["agenda"] as Array).filter(func(e: Dictionary) -> bool: return e["task"] == "hunt")
	assert_eq(hunt_tasks.size(), 1, "and none left: hunt for himself")
	var herd := w.herd("deer")
	for i in 6:
		w.remove_animal(herd[i])
	plan = HouseholdPlanner.plan_household(w, hunter)
	hunt_tasks = (plan["agenda"] as Array).filter(func(e: Dictionary) -> bool: return e["task"] == "hunt")
	assert_eq(hunt_tasks.size(), 0, "10 deer: leave them be")


func test_venison_waits_at_the_block_while_the_smokehouse_is_busy() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var hunter: Household = village["hunter"]
	var key := hunter.owner_key()
	var who: Pawn = w.people[hunter.member_ids[0]]
	w.clock.tick = 10 * HOUR
	var block := JobScripts.household_station(w, hunter.id, "butchering_block")
	var smokehouse := JobScripts.household_station(w, hunter.id, "smokehouse")
	w.create_items(block.pile, "venison_raw", 15000, key, "test")
	smokehouse.batch = {"recipe": "smoke_venison", "done_tick": w.clock.tick + 4 * HOUR, "owner": key,
		"quality": ItemStack.NO_QUALITY, "loads": 3}
	who.tile = hunter.home_tile
	var TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
	var offer := TradeJobs.Hunter.new().offer(AIContext.new(w, who, w.clock.tick, {}, {}))
	assert_eq(str(offer.get("tag", "")), "hunter:%d:venison" % hunter.id)
	var taken := 0
	for a in offer["actions"]:
		if a["type"] == "take" and a["item"] == "venison_raw":
			taken += int(a["qty"])
	assert_eq(taken, 3000, "only the part short of a load goes home; 3 loads wait for the smokehouse")


func test_the_hunter_brings_home_a_deer_and_smokes_it() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var hunter: Household = village["hunter"]
	var who: Pawn = w.people[hunter.member_ids[0]]
	for s in hunter.stores.stacks.duplicate():
		if s.item_id == "venison_smoked":
			w.destroy_items(hunter.stores, s, s.quantity, "test")
	w.run_ticks(2 * HOUR)  # to 08:00, replanning first
	HouseholdPlanner.plan_all(w)
	var near := w.herd("deer")[0]
	near.tile = hunter.home_tile + Vector2i(0, -20)
	var smokehouse := JobScripts.household_station(w, hunter.id, "smokehouse")
	var ticks := 0
	while smokehouse.batch.is_empty() and ticks < 8 * HOUR:
		w.step()
		ticks += 1
	assert_false(smokehouse.batch.is_empty(), "within a working morning the venison is in the smokehouse")
	w.run_ticks(2 * HOUR)  # 20 minutes a load
	assert_eq(int(smokehouse.batch["loads"]), 3, "the whole deer, but for 3 kg")
	assert_eq(w.herd("deer").size(), 15)
	assert_true(who.alive)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_raw_venison_at_home_is_roasted_straight_away() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 5)
	var h: Household = w.households[p.household_id]
	h.home_tile = Vector2i(60, 120)
	var hearth := w.add_station("hearth", Vector2i(61, 120), h.owner_key(), h.id)
	hearth.fuel_hours = 4.0
	w.create_items(h.stores, "venison_raw", 3000, h.owner_key(), "test")
	p.tile = h.home_tile
	var ctx := AIContext.new(w, p, w.clock.tick, {}, {})
	var offer: Dictionary = preload("res://scripts/ai/job_givers/household_jobs.gd").Cook.new().offer(ctx)
	assert_false(offer.is_empty())
	var work: Dictionary = offer["actions"][1]
	assert_eq(work["recipe"], "roast_venison")
	assert_eq(int(work["count"]), 3, "all of it: raw keeps a day, roast two")


func test_ready_food_is_bread_or_venison_whichever_is_better_value_a_meal() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var smith: Household = village["smith"]
	var head: Pawn = w.people[smith.member_ids[0]]
	head.traits = PackedStringArray()
	assert_eq(HouseholdPlanner.taste_extra(w, smith, "venison_smoked"), 0.5, "tasty: worth 0.5f more a meal")
	assert_eq(HouseholdPlanner.taste_extra(w, smith, "bread"), 0.0, "plain")
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "bread", "venison 2f a meal, bread 1.1f + 0.5f for taste")
	var board: Dictionary = w.market.boards[smith.settlement]
	board["reference"]["venison_smoked"] = 2.8 / 1000.0  # 1.4f a meal: dearer than bread, but tasty
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "bread", "worth it, but none to be had")
	board["unsold"] = {"household:4|venison_smoked": 2.8 / 1000.0}
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "venison_smoked", "worth it, and left unsold yesterday")
	head.traits = PackedStringArray(["frugal"])
	assert_eq(HouseholdPlanner.taste_extra(w, smith, "venison_smoked"), 0.25, "a Frugal head pays half the extra")
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "bread", "not worth 0.3f more to the Frugal")


func test_venison_seen_on_the_other_board_is_bid_for_at_home_for_the_carter_to_bring() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var smith: Household = village["smith"]
	(w.people[smith.member_ids[0]] as Pawn).traits = PackedStringArray()
	w.market.boards["hamlet"]["reference"]["venison_smoked"] = 2.3 / 1000.0
	(w.market.boards["hamlet"]["history"].back()["reference"] as Dictionary)["venison_smoked"] = 2.3 / 1000.0  # as of today
	var day := w.clock.day_index()
	smith.known_boards["hamlet"] = {"day": day, "offered": {}}
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "bread", "not seen on offer there")
	smith.known_boards["hamlet"] = {"day": day, "offered": {"venison_smoked": true}}
	var ready := HouseholdPlanner.ready_food(w, smith)
	assert_eq(ready["item"], "venison_smoked", "seen at the hamlet, cheap enough with the carter's freight and margin")
	var landed := (2.3 / 1000.0 + 0.001 / Cart.FREIGHT_KG_PER_F) / (1.0 - CarterTrade.MARGIN)
	assert_near(float(ready["price"]), landed, 0.0000001, "bid at what the carter needs to bring it")
	w.clock.tick += (Market.OFFER_MEMORY_DAYS + 1) * DAY
	assert_eq(HouseholdPlanner.ready_food_to_buy(w, smith), "bread", "what was seen days ago isn't counted on")


func test_a_household_short_of_food_buys_what_is_here_not_what_the_carter_would_bring() -> void:
	var w := WorldState.new(1)
	var village := StartingVillage.build(w)
	StartingPeople.populate(w, village)
	var smith: Household = village["smith"]
	(w.people[smith.member_ids[0]] as Pawn).traits = PackedStringArray()
	w.market.boards["hamlet"]["reference"]["venison_smoked"] = 2.3 / 1000.0
	(w.market.boards["hamlet"]["history"].back()["reference"] as Dictionary)["venison_smoked"] = 2.3 / 1000.0
	smith.known_boards["hamlet"] = {"day": w.clock.day_index(), "offered": {"venison_smoked": true}}
	assert_eq(str(HouseholdPlanner.ready_food(w, smith, 0.0)["item"]), "venison_smoked", "with food in hand: worth waiting for")
	assert_eq(str(HouseholdPlanner.ready_food(w, smith, 0.6)["item"]), "bread", "short of food: what's to be had today")
