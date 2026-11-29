extends TestCase
## Spoilage (GDD §28): food goes off after its life, faster or slower by season and
## place, and people cook, bake and stock with that in mind.

const Village := preload("res://tests/support/village.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const HOUR := SimClock.TICKS_PER_HOUR


func test_bread_lasts_three_days_then_is_thrown_away() -> void:
	var w := Village.build()
	var smith: Household = w.households[3]
	w.create_items(smith.stores, "bread", 6, smith.owner_key(), "test")
	w.run_ticks(71 * HOUR)
	assert_eq(smith.stores.count("bread"), 6, "still good after 71 hours")
	assert_near(smith.stores.stacks[0].spoilage, 71.0 / 72.0, 0.0001)
	w.run_ticks(HOUR)
	assert_eq(smith.stores.count("bread"), 0, "spoiled after 72 hours")
	assert_eq(int(w.ledger.totals["bread"][Ledger.DESTROYED]), 6)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_things_that_keep_do_not_age() -> void:
	var w := Village.build()
	var smith: Household = w.households[3]
	var wood := w.create_items(smith.stores, "firewood", 10, smith.owner_key(), "test")[0]
	SpoilageSystem.age_world(w, 10000.0)
	assert_eq(wood.spoilage, 0.0)
	assert_eq(smith.stores.count("firewood"), 10)


func test_winter_and_the_granary_each_halve_the_rate() -> void:
	assert_eq(SpoilageSystem.season_rate(SimClock.Season.SUMMER), 1.0)
	assert_eq(SpoilageSystem.season_rate(SimClock.Season.WINTER), 0.5)
	var w := Village.build()
	var smith: Household = w.households[3]
	var barn := w.add_station("barn", Vector2i(10, 10), Ownership.faction(Village.BARONY))
	var at_home := w.create_items(smith.stores, "grain", 5000, smith.owner_key(), "test")[0]
	var in_barn := w.create_items(barn.pile, "grain", 5000, smith.owner_key(), "test")[0]
	w.clock.tick = 12 * SimClock.TICKS_PER_DAY  # the first day of winter
	w.run_ticks(24 * HOUR)
	assert_near(at_home.spoilage, 24 * 0.5 / 768.0, 0.000001, "winter: half the rate")
	assert_near(in_barn.spoilage, 24 * 0.25 / 768.0, 0.000001, "winter in a granary: a quarter")
	assert_near(SpoilageSystem.hours_left(w, in_barn, 0.25), (1.0 - in_barn.spoilage) * 768.0 / 0.25, 0.001)


func test_food_on_the_ground_spoils_and_the_tile_is_cleared() -> void:
	var w := Village.build()
	var tile := Vector2i(5, 5)
	w.create_items(w.ground_at(tile, true), "pottage", 2, Ownership.NOBODY, "test")
	var spoiled := SpoilageSystem.age_world(w, 24.0)
	assert_eq(int(spoiled.get("pottage", 0)), 2, "pottage keeps a day")
	assert_false(w.ground.has(tile), "the empty ground inventory is removed")


func test_batches_of_different_ages_stay_apart_oldest_first() -> void:
	var ids := IdAllocator.new()
	var inv := Inventory.new()
	var fresh := ItemStack.new(ids.next("stack"), "bread", 8, "x")
	var old := ItemStack.new(ids.next("stack"), "bread", 4, "x")
	old.spoilage = 0.6
	var older := ItemStack.new(ids.next("stack"), "bread", 2, "x")
	older.spoilage = 0.9
	inv.add(fresh)
	inv.add(old)
	inv.add(older)
	assert_eq(inv.stacks.size(), 3, "more than a tenth of their life apart: separate batches")
	assert_eq(inv.stacks[0], older, "the oldest first")
	assert_eq(inv.stacks[2], fresh)
	var taken := inv.take("bread", 3, ids)
	assert_eq(taken[0].spoilage, 0.9, "taking uses the oldest first")
	assert_eq(taken[1].spoilage, 0.6)
	assert_eq(inv.count("bread"), 11)


func test_starting_stores_aged_through_the_winter() -> void:
	var w := WorldState.new(1)
	StartingPeople.populate(w, StartingVillage.build(w))
	var checked := 0
	for s in w.stations_of("barn"):
		for stack in s.pile.stacks:
			assert_near(stack.spoilage, 4 * 24 * 0.25 / 768.0, 0.000001, "barn grain: 4 winter days in a granary")
			checked += 1
	for household_id in w.households:
		for stack in (w.households[household_id] as Household).stores.stacks:
			if stack.item_id == "venison_smoked":
				assert_near(stack.spoilage, 4 * 24 * 0.5 / 384.0, 0.000001, "smoked venison: 4 winter days")
				checked += 1
			elif stack.item_id == "firewood":
				assert_eq(stack.spoilage, 0.0)
	assert_true(checked >= 4)


func test_cooks_cook_for_who_is_eating_now() -> void:
	var w := Village.build()
	var tiller: Household = w.households[1]
	tiller.home_tile = Vector2i(20, 20)
	var hearth := w.add_station("hearth", Vector2i(21, 20), tiller.owner_key(), tiller.id)
	hearth.fuel_hours = 5.0
	w.create_items(tiller.stores, "grain", 10000, tiller.owner_key(), "test")
	w.create_items(tiller.stores, "water", 3, tiller.owner_key(), "test")
	w.create_items(tiller.stores, "pot", 1, tiller.owner_key(), "test")  # pottage is cooked in a pot (D39)
	var alice := Village.pawn(w, 1)
	for member_id in tiller.member_ids:
		(w.people[member_id] as Pawn).hunger = 90.0
	w.clock.tick = 12 * HOUR  # midday: not a mealtime
	var cook := HouseholdJobs.Cook.new()
	var ctx := AIContext.new(w, alice, w.clock.tick, {}, {})
	assert_eq(ctx.eaters_now(), 0)
	assert_true(cook.offer(ctx).is_empty(), "nobody hungry: no pot kept ready")
	Village.pawn(w, 2).hunger = 40.0
	ctx = AIContext.new(w, alice, w.clock.tick, {}, {})
	assert_eq(ctx.eaters_now(), 1)
	var offer := cook.offer(ctx)
	assert_false(offer.is_empty(), "Bert is hungry: someone cooks")
	var work: Dictionary = (offer["actions"] as Array)[1]
	assert_eq(int(work["count"]), 1, "one batch (2 meals) for one eater")


func test_a_trade_keeps_less_of_what_spoils_on_it() -> void:
	var w := Village.build()
	var hunter: Household = w.households[3]
	assert_eq(HouseholdPlanner._sale_target(w, hunter, "venison_smoked", 10000), 5000, "no history yet: one lot")
	assert_eq(HouseholdPlanner._sale_target(w, hunter, "firewood", 400), 200, "no history yet: half the space")
	var cross := w.add_station("market_square", Vector2i(30, 30), Ownership.commons("hale_market"))
	w.market.add_board(w, "hale_market", cross.id)
	w.market.boards["hale_market"]["history"] = [{"day": 0, "demand": {"venison_smoked": 5000, "firewood": 30}},
		{"day": 1, "demand": {"venison_smoked": 5000, "firewood": 30}}, {"day": 2, "demand": {}}]
	hunter.known_boards["hale_market"] = {"day": 2, "offered": null}
	w.clock.tick = 2 * SimClock.TICKS_PER_DAY
	assert_eq(HouseholdPlanner._sale_target(w, hunter, "venison_smoked", 10000), 10000, "bids seen, nothing spoiled: the whole space")
	# Three kilograms of its own go off.
	w.create_items(hunter.stores, "venison_smoked", 3000, hunter.owner_key(), "test")
	SpoilageSystem.age_world(w, 384.0)
	assert_eq(hunter.spoiled_since("venison_smoked", 0), 3000)
	assert_eq(HouseholdPlanner._sale_target(w, hunter, "venison_smoked", 10000), 7000, "three kg spoiled lately: three fewer")
	w.clock.tick = 6 * SimClock.TICKS_PER_DAY
	assert_eq(HouseholdPlanner._sale_target(w, hunter, "venison_smoked", 10000), 10000, "forgotten after a few days")


func test_bakers_bake_to_what_they_sold() -> void:
	var w := Village.build()
	var baker: Household = w.households[3]
	assert_eq(HouseholdPlanner._sale_target(w, baker, "bread", 24), 8, "no days behind it yet: one lot")
	w.clock.tick = 4 * SimClock.TICKS_PER_DAY
	assert_eq(HouseholdPlanner._sale_target(w, baker, "bread", 24), 8, "nothing sold: still a lot, for the board")
	for day in [1, 2, 3]:
		baker.note_sold("bread", 10, day, day - HouseholdPlanner.SALES_DAYS)
	assert_eq(HouseholdPlanner._sale_target(w, baker, "bread", 24), 15, "10 a day lately: a day and a half of it")
	baker.note_sold("bread", 40, 3, 0)
	assert_eq(HouseholdPlanner._sale_target(w, baker, "bread", 24), 24, "never more than the stock space")
	w.clock.tick = 8 * SimClock.TICKS_PER_DAY
	assert_eq(HouseholdPlanner._sale_target(w, baker, "bread", 24), 8, "only the last 3 days count")
