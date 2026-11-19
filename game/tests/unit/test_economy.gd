extends TestCase
## The economy dashboard's numbers (step 8d): flows by settlement add up to the ledger's, the
## daily samples add up to the world, and none of it changes the world.


func _village(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	StartingPeople.populate(world, StartingVillage.build(world))
	return world


func test_every_flow_lands_in_one_settlement() -> void:
	var world := _village(1)
	world.run_ticks(world.ticks_until_next_day() + SimClock.TICKS_PER_DAY + 9 * SimClock.TICKS_PER_HOUR)
	var settlements := Inspector.settlements(world)
	assert_eq(settlements, PackedStringArray(["hale_market", "hamlet"]))
	var checked := 0
	for entry in world.ledger.history + [{"flows": world.ledger.today, "places": world.ledger.places_today}]:
		var by_item := {}  # "item|kind" -> total, from the ledger's flows
		for key in entry["flows"]:
			var bits := str(key).split("|")
			var k := "%s|%s" % [bits[0], bits[1]]
			by_item[k] = int(by_item.get(k, 0)) + int(entry["flows"][key])
		var by_place := {}
		for key in entry["places"]:
			var bits := str(key).split("|")
			assert_true(settlements.has(bits[0]), "a known settlement: %s" % key)
			var k := "%s|%s" % [bits[1], bits[2]]
			by_place[k] = int(by_place.get(k, 0)) + int(entry["places"][key])
		assert_eq(by_place, by_item, "the places add up to the ledger")
		checked += by_item.size()
	assert_true(checked > 20, "plenty made, used and lost (%d)" % checked)
	# The hamlet bakes its bread and the town eats its own; both burn firewood.
	var hamlet := EconomyStats.flows(world, "hamlet", 7)
	var town := EconomyStats.flows(world, "hale_market", 7)
	assert_true(int(hamlet.get("bread", {}).get("made", 0)) > 0, "the hamlet's baker bakes")
	assert_true(int(town.get("firewood", {}).get("used", 0)) > 0, "the town burns firewood")


func test_samples_add_up_to_the_world() -> void:
	var world := _village(2)
	world.run_ticks(world.ticks_until_next_day() + SimClock.TICKS_PER_DAY)
	assert_eq(EconomyStats.days(world), PackedInt32Array([0, 1]), "a sample each midnight")
	var s := EconomyStats.sample(world, world.clock.day_index())
	var total := {}
	var alive := 0
	var people := 0
	for settlement in s["settlements"]:
		var entry: Dictionary = s["settlements"][settlement]
		alive += int(entry["alive"])
		people += int(entry["people"])
		for item_id in entry["stock"]:
			total[item_id] = int(total.get(item_id, 0)) + int(entry["stock"][item_id])
	assert_eq(people, world.people.size())
	assert_eq(alive, 36)
	var world_total := world.ledger.count_world()
	for item_id in world_total:
		if int(world_total[item_id]) == 0:
			world_total.erase(item_id)
	assert_eq(total, world_total, "every holder's goods are in one settlement's stock")
	var hamlet_alive := EconomyStats.series(world, "hamlet", "alive")
	assert_eq(hamlet_alive.size(), 2)
	assert_eq(int(hamlet_alive[1]) + int(EconomyStats.series(world, "hale_market", "alive")[1]), 36)
	assert_true(EconomyStats.series(world, "hamlet", "food_days")[1] > 3.0, "the hamlet has food in store")
	var prices := EconomyStats.price_series(world, "hamlet", "grain")
	assert_near(prices[1], world.market.reference_on("hamlet", "grain", 1) * 1000.0, 0.0001, "per kg")


func test_the_report_and_the_world_are_untouched() -> void:
	var world := _village(3)
	var twin := _village(3)
	for day in 3:
		for settlement in ["hamlet", "hale_market"]:
			var report := EconomyStats.report(world, settlement)
			assert_true(report.contains("Goods") and report.contains("Coin"), report.left(120))
			assert_eq(report.count("[cell]"), report.count("[/cell]"))
		world.run_ticks(SimClock.TICKS_PER_DAY)
		twin.run_ticks(SimClock.TICKS_PER_DAY)
	assert_eq(world.daily_hashes, twin.daily_hashes, "reading the dashboard changes nothing")
	assert_true(EconomyStats.report(world, "nowhere").begins_with("No settlement"))
	# The samples and today's flows by place are saved (a reload gives the same bytes).
	var copy: WorldState = SaveManager.from_bytes(SaveManager.to_bytes(world))["world"]
	assert_eq(copy.economy_history, world.economy_history)
	assert_eq(copy.ledger.places_today, world.ledger.places_today)
	assert_true(SaveManager.to_bytes(copy) == SaveManager.to_bytes(world))
