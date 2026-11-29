extends TestCase
## The dev inspector (step 8a): everything can be inspected, every link leads somewhere,
## the AI's breakdown matches what the AI picks, and inspecting changes nothing.


func _village(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	StartingPeople.populate(world, StartingVillage.build(world))
	return world


func _first_key(registry: Dictionary) -> int:
	var keys := registry.keys()
	keys.sort()
	return int(keys[0])


func _missing(text: String) -> bool:
	return text.begins_with("Nothing is called")


func test_every_kind_of_thing_can_be_inspected() -> void:
	var world := _village(1)
	world.run_ticks(6 * SimClock.TICKS_PER_HOUR)  # noon on day 1: people at work, ovens lit
	var h: Household = world.households[_first_key(world.households)]
	var refs := ["pawn:%d" % _first_key(world.people), "household:%d" % h.id, "building:%d" % _first_key(world.buildings),
		"station:%d" % _first_key(world.stations), "animal:%d" % _first_key(world.animals), "cart:%d" % _first_key(world.carts),
		"tile:%d,%d" % [h.home_tile.x, h.home_tile.y], "settlement:hamlet", "settlement:hale_market",
		"faction:%s" % str(world.factions.keys()[0]), "item:grain", "item:bread", "stack:%d" % h.stores.stacks[0].id]
	for ref in refs:
		var text := Inspector.inspect(world, ref)
		assert_false(_missing(text), "%s: %s" % [ref, text.left(80)])
		assert_ne(Inspector.title(world, ref), ref, "%s has a title" % ref)
		assert_eq(text.count("[url="), text.count("[/url]"), "%s: links are closed" % ref)
	assert_true(_missing(Inspector.inspect(world, "pawn:99999")))
	assert_true(_missing(Inspector.inspect(world, "nonsense")))
	var person := Inspector.inspect(world, refs[0])
	for section in ["Needs", "Attributes", "Skills", "Carrying", "Doing", "What the AI would choose now", "Opinions"]:
		assert_true(person.contains(section), "a person shows %s" % section)
	var grain := Inspector.inspect(world, "item:grain")
	for section in ["In the world", "Ledger", "Board price"]:
		assert_true(grain.contains(section), "an item shows %s" % section)


func test_every_link_leads_somewhere() -> void:
	var world := _village(2)
	world.run_ticks(SimClock.TICKS_PER_DAY + 3 * SimClock.TICKS_PER_HOUR)
	var queue: Array[String] = ["settlement:hamlet", "settlement:hale_market", "faction:%s" % str(world.factions.keys()[0])]
	var seen := {}
	var broken := PackedStringArray()
	var kinds := {}
	var link := RegEx.create_from_string("\\[url=([^\\]]+)\\]")
	while not queue.is_empty() and seen.size() < 400:
		var ref: String = queue.pop_front()
		if seen.has(ref):
			continue
		seen[ref] = true
		kinds[ref.get_slice(":", 0)] = true
		var text := Inspector.inspect(world, ref)
		if _missing(text):
			broken.append(ref)
			continue
		for m in link.search_all(text):
			var target := m.get_string(1)
			if not target.begins_with("follow:") and not seen.has(target):
				queue.append(target)
	assert_eq(broken, PackedStringArray(), "every link opens something")
	for kind in ["pawn", "household", "building", "station", "tile", "settlement", "faction", "item", "stack", "cart"]:
		assert_true(kinds.has(kind), "the links reach a %s" % kind)


func test_the_ai_breakdown_starts_with_what_the_ai_picks() -> void:
	var world := _village(3)
	world.run_ticks(2 * SimClock.TICKS_PER_HOUR + 7)  # some busy, some about to choose
	var taken := AISystem.claims_and_sites(world)
	var compared := 0
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		var offers := world.ai.offers(world, p, world.clock.tick)
		assert_eq(offers.size(), world.ai.givers.size(), "every giver answers")
		var best := world.ai.choose(world, p, world.clock.tick, taken[0], taken[1])
		if best.is_empty():
			assert_true(float(offers[0]["score"]) < 0.0, "%s: no offers" % p.full_name())
		else:
			assert_eq(offers[0]["kind"], best["kind"], p.full_name())
			assert_eq(float(offers[0]["score"]), float(best["score"]), p.full_name())
			compared += 1
	assert_true(compared > 20, "most people have something to do (%d)" % compared)


func test_inspecting_changes_nothing() -> void:
	# One world is inspected all over every in-game hour, its twin never: they stay the same.
	var looked_at := _village(4)
	var left_alone := _village(4)
	for hour in 30:
		for pawn_id in looked_at.people_ids():
			Inspector.inspect(looked_at, "pawn:%d" % pawn_id)
		for household_id in looked_at.households:
			Inspector.inspect(looked_at, "household:%d" % household_id)
		for station_id in looked_at.stations:
			Inspector.inspect(looked_at, "station:%d" % station_id)
		for ref in ["settlement:hamlet", "settlement:hale_market", "item:grain", "item:firewood", "cart:%d" % _first_key(looked_at.carts)]:
			Inspector.inspect(looked_at, ref)
		looked_at.run_ticks(SimClock.TICKS_PER_HOUR)
		left_alone.run_ticks(SimClock.TICKS_PER_HOUR)
	assert_eq(looked_at.daily_hashes, left_alone.daily_hashes, "the same daily hash")
	assert_eq(looked_at.compute_hash(), left_alone.compute_hash(), "the same state")


func test_what_a_tile_holds_most_specific_first() -> void:
	var world := _village(5)
	var h: Household = null
	for household_id in world.households:
		var candidate: Household = world.households[household_id]
		if world.building_at(candidate.home_tile) != null:
			h = candidate
			break
	var p: Pawn = world.people[int(h.member_ids[0])]
	p.tile = h.home_tile
	var found := Inspector.targets_at(world, h.home_tile)
	assert_eq(found[0], "pawn:%d" % p.id, "the person first")
	assert_true(found.has("household:%d" % h.id), str(found))
	assert_true(found.has("building:%d" % world.building_at(h.home_tile).id), str(found))
	assert_eq(found[found.size() - 1], "tile:%d,%d" % [h.home_tile.x, h.home_tile.y], "the tile last")
	assert_eq(Inspector.area_of(world, "pawn:%d" % p.id), Rect2i(h.home_tile, Vector2i.ONE))
	assert_eq(Inspector.area_of(world, "building:%d" % world.building_at(h.home_tile).id), world.building_at(h.home_tile).rect)
	assert_eq(Inspector.targets_at(world, Vector2i(-5, -5)), PackedStringArray(), "off the map, nothing")


func test_durable_goods_remember_where_they_came_from() -> void:
	# D23: tools, clothing and weapons keep their maker; bulk goods leave it to the ledger.
	var world := _village(6)
	var smith: Pawn = null
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if (world.households[p.household_id] as Household).role == "smith":
			smith = p
			break
	var tunic: ItemStack = null
	for stack in smith.inventory.stacks:
		if stack.item_id == "tunic":
			tunic = stack
	assert_eq(tunic.made["cause"], "worldgen", "starting clothes come from the starting stock")
	assert_true(Inspector.made_text(world, tunic).contains("starting stock"))
	world.run_ticks(SimClock.TICKS_PER_DAY)
	var forge := world.stations_of("forge")[0]
	var made := world.create_items(forge.pile, "knife", 1, smith.owner_key(), "recipe:forge_knives", ItemStack.Quality.GOOD,
		smith, forge.tile)
	var knife: ItemStack = made[0]
	assert_eq(knife.made, {"cause": "recipe:forge_knives", "day": 1, "by": smith.id, "at": forge.tile})
	var text := Inspector.made_text(world, knife)
	assert_true(text.contains("[url=pawn:%d]" % smith.id) and text.contains("[url=station:%d]" % forge.id) and text.contains("day 2"), text)
	var grain := world.create_items(forge.pile, "grain", 1000, smith.owner_key(), "test")[0]
	assert_eq(grain.made, {}, "bulk goods keep no record of their own")
	assert_true(Inspector.made_text(world, grain).contains("[url=item:grain]"))
	# The record is saved with the stack.
	var copy := ItemStack.from_state(knife.get_state())
	assert_eq(copy.made, knife.made)
	assert_false(grain.get_state().has("made"), "and bulk stacks save as before")


func test_a_household_shows_its_loans() -> void:
	var world := _village(1)
	var ids := world.households.keys()
	ids.sort()
	var lender: Household = world.households[ids[0]]
	var borrower: Household = world.households[ids[1]]
	for stack: ItemStack in lender.stores.stacks:
		if stack.item_id == "coin" and stack.owner == lender.owner_key():
			Credit.lend(world, lender, borrower, mini(10, stack.quantity))
			break
	assert_eq(world.loans.size(), 1, "the first household keeps coin at home")
	var text := Inspector.inspect(world, "household:%d" % borrower.id)
	assert_true(text.contains("[b]Credit[/b]") and text.contains("owes") and text.contains("waiting at the lender's"), text.right(300))
	assert_true(Inspector.inspect(world, "household:%d" % lender.id).contains("is owed"))
