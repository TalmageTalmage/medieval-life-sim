extends TestCase
## The dev console (step 8b): each command does what it says through the world's own rules,
## and what it changes is recorded.


func _village(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	StartingPeople.populate(world, StartingVillage.build(world))
	return world


func _run(world: WorldState, line: String, context: Dictionary = {}) -> Dictionary:
	return DevConsole.run(world, line, context)


func _person(world: WorldState, role: String) -> Pawn:
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if (world.households[p.household_id] as Household).role == role:
			return p
	return null


func test_advance_and_until_run_the_world_on() -> void:
	var world := _village(1)
	var start := world.clock.tick
	assert_true(_run(world, "advance 90m")["ok"])
	assert_eq(world.clock.tick, start + SimClock.hours_to_ticks(1.5))
	assert_true(_run(world, "advance 2")["ok"], "hours by default")
	assert_eq(world.clock.tick, start + SimClock.hours_to_ticks(3.5))
	var result := _run(world, "until 18:30")
	assert_true(result["ok"], result["text"])
	assert_eq(world.clock.time_string(), "18:30")
	assert_eq(world.clock.day_index(), 0)
	_run(world, "until 06:00")
	assert_eq(world.clock.day_index(), 1, "the next 06:00 is tomorrow")
	_run(world, "advance 1d")
	assert_eq(world.clock.day_index(), 2)
	assert_false(_run(world, "advance soon")["ok"])
	assert_false(_run(world, "advance 11d")["ok"], "at most 10 days: the window waits while it runs")
	assert_eq(int(world.stats.get("dev_commands", 0)), 0, "running time on isn't a change to the world")


func test_view_commands_change_nothing() -> void:
	var world := _village(2)
	var before := world.compute_hash()
	var baker := _person(world, "baker")
	assert_eq(_run(world, "look hamlet")["ui"], {"look": world.plan.hamlet_center})
	assert_eq(_run(world, "look %s" % baker.given_name)["ui"], {"look": baker.tile})
	assert_eq(_run(world, "follow %d" % baker.id)["ui"], {"follow": baker.id})
	assert_eq(_run(world, "inspect item:grain")["ui"], {"inspect": "item:grain"})
	assert_eq(_run(world, "inspect %s" % baker.full_name())["ui"], {"inspect": "pawn:%d" % baker.id})
	assert_eq(_run(world, "speed 25x")["ui"], {"speed": 4})
	assert_false(_run(world, "speed 3")["ok"])
	assert_true(_run(world, "pause")["ui"].has("pause"))
	assert_true(str(_run(world, "help")["text"]).contains("spawn"))
	assert_true(str(_run(world, "help fire")["text"]).contains("fire out"))
	assert_true(str(_run(world, "hash")["text"]).contains(StateHash.short(before)))
	assert_false(_run(world, "dance")["ok"])
	assert_eq(world.compute_hash(), before)


func test_spawn_goes_through_the_ledger() -> void:
	var world := _village(3)
	var smith := _person(world, "smith")
	var h: Household = world.households[smith.household_id]
	var grain_before := h.stores.count("grain")
	var result := _run(world, "spawn grain 50 to %s household" % h.name)
	assert_true(result["ok"], result["text"])
	assert_eq(h.stores.count("grain") - grain_before, 50000, "50 kg")
	result = _run(world, "spawn knife 2 to %d" % smith.id)
	assert_true(result["ok"], result["text"])
	assert_eq(smith.inventory.count("knife"), 2)
	result = _run(world, "spawn bread", {"selected": "household:%d" % h.id})
	assert_true(result["ok"], result["text"])
	result = _run(world, "spawn firewood 3 to 100,120")
	assert_true(result["ok"], result["text"])
	assert_eq(world.ground_at(Vector2i(100, 120)).count("firewood"), 3)
	assert_eq(int(world.ledger.today["grain|%s|%s" % [Ledger.CREATED, DevConsole.SPAWN_CAUSE]]), 50000)
	assert_eq(int(world.ledger.today["knife|%s|%s" % [Ledger.CREATED, DevConsole.SPAWN_CAUSE]]), 2)
	assert_eq(world.ledger.verify(), PackedStringArray(), "the ledger balances")
	assert_eq(int(world.stats["dev_commands"]), 4)
	assert_eq(world.events[world.events.size() - 1]["type"], "dev")
	assert_false(_run(world, "spawn unicorn")["ok"])
	assert_false(_run(world, "spawn grain 5 to nowhere")["ok"])
	world.run_ticks(SimClock.TICKS_PER_DAY)
	assert_eq(world.ledger_problems.size(), 0, "clean at midnight too")


func test_teleport_moves_someone_and_stops_their_work() -> void:
	var world := _village(4)
	world.run_ticks(3 * SimClock.TICKS_PER_HOUR)
	var p := _person(world, "woodward")
	var result := _run(world, "tp %d 300,120" % p.id)
	assert_true(result["ok"], result["text"])
	assert_eq(p.tile, Vector2i(300, 120))
	assert_true(p.actions.is_empty(), "they drop what they were doing")
	assert_eq(result["ui"], {"look": Vector2i(300, 120)})
	var water := Vector2i(-1, -1)
	for x in range(0, 120):
		if world.map.get_terrain(Vector2i(x, 120)) == Terrain.WATER:
			water = Vector2i(x, 120)
			break
	assert_false(_run(world, "tp %d %d,%d" % [p.id, water.x, water.y])["ok"], "not into the stream")
	assert_true(_run(world, "tp this town", {"selected": "pawn:%d" % p.id})["ok"])
	assert_eq(p.tile, world.plan.town_square.get_center())
	world.run_ticks(SimClock.TICKS_PER_HOUR)
	assert_false(p.actions.is_empty() and p.job == "", "and get on with something from there")


func test_reputation_kill_heal_and_needs() -> void:
	var world := _village(5)
	var p := _person(world, "farmer")
	var faction := p.faction_id
	assert_true(_run(world, "rep %d -30" % p.id)["ok"])
	assert_eq(int(p.faction_rep[faction]), -30)
	assert_true(_run(world, "rep %d %s +10" % [p.id, faction])["ok"])
	assert_eq(int(p.faction_rep[faction]), -20)
	assert_true(_run(world, "rep %d -500" % p.id)["ok"])
	assert_eq(int(p.faction_rep[faction]), -100, "within -100..100")
	assert_false(_run(world, "rep %d nowhere 5" % p.id)["ok"])
	assert_true(_run(world, "set %d hunger 12" % p.id)["ok"])
	assert_eq(p.hunger, 12.0)
	assert_true(_run(world, "heal %d" % p.id)["ok"])
	assert_eq([p.hunger, p.rest, p.health], [100.0, 100.0, 100.0])
	assert_true(_run(world, "kill %d" % p.id)["ok"])
	assert_false(p.alive)
	assert_eq(p.death_cause, "dev")
	assert_false(_run(world, "kill %d" % p.id)["ok"], "only once")


func test_fire_and_putting_it_out() -> void:
	var world := _village(6)
	var tree: Vector2i = world.trees.keys()[0]
	var result := _run(world, "fire %d,%d" % [tree.x, tree.y])
	assert_true(result["ok"], result["text"])
	assert_true(world.fires.has(tree))
	var e: Dictionary = world.events[world.events.size() - 2]
	assert_eq([e["type"], e["cause"]], ["fire", DevConsole.FIRE_CAUSE], "the fire is recorded with its cause")
	assert_false(_run(world, "fire %d,%d" % [tree.x, tree.y])["ok"], "already burning")
	assert_false(_run(world, "fire 300,121")["ok"] and world.map.get_terrain(Vector2i(300, 121)) == Terrain.ROAD, "roads don't burn")
	var other: Vector2i = world.trees.keys()[1]
	assert_true(_run(world, "fire %d,%d" % [other.x, other.y])["ok"])
	assert_true(_run(world, "fire out %d,%d" % [tree.x, tree.y])["ok"], "one fire")
	assert_false(world.fires.has(tree))
	assert_true(world.fires.has(other), "and only that one")
	assert_true(_run(world, "fire out")["ok"])
	assert_true(world.fires.is_empty(), "every fire out")
	assert_false(_run(world, "fire out")["ok"], "nothing left")


func test_drought_stops_the_rain() -> void:
	var world := _village(7)
	var result := _run(world, "drought 10")
	assert_true(result["ok"], result["text"])
	assert_true(world.weather.is_dry_spell(), "the dry spell starts at once")
	assert_eq(world.weather.drought_until, 10)
	var rained := false
	for day in 9:
		world.run_ticks(SimClock.TICKS_PER_DAY)
		rained = rained or world.weather.rains_today()
	assert_false(rained, "no rain for the 10 days")
	assert_true(str(world.weather.describe(world.clock.tick)).contains("dev drought"))
	# The drought is part of the weather's state, so a save keeps it.
	var copy: WorldState = SaveManager.from_bytes(SaveManager.to_bytes(world))["world"]
	assert_eq(copy.weather.drought_until, 10)
	assert_true(_run(world, "drought off")["ok"])
	assert_eq(world.weather.drought_until, 0)
	assert_false(_run(world, "drought soon")["ok"])
	# The other draws (wind, moon) go on as they would have without it.
	var dry := _village(8)
	var wet := _village(8)
	_run(dry, "drought 5")
	dry.run_ticks(3 * SimClock.TICKS_PER_DAY)
	wet.run_ticks(3 * SimClock.TICKS_PER_DAY)
	assert_eq([dry.weather.wind_from, dry.weather.wind_strength, dry.weather.moonlit_tonight],
		[wet.weather.wind_from, wet.weather.wind_strength, wet.weather.moonlit_tonight])


func test_finding_people_and_places() -> void:
	var world := _village(9)
	var p: Pawn = world.people[world.people_ids()[0]]
	assert_eq(DevConsole.find_person(world, p.full_name().to_upper())["pawn"], p, "names in any case")
	assert_eq(DevConsole.find_person(world, "pawn:%d" % p.id)["pawn"], p)
	assert_eq(DevConsole.find_person(world, "this", {"selected": "pawn:%d" % p.id})["pawn"], p)
	assert_true(DevConsole.find_person(world, "this", {"selected": "item:grain"}).has("error"))
	assert_true(DevConsole.find_person(world, "Nobody Atall").has("error"))
	var given := {}
	var shared := ""
	for pawn_id in world.people_ids():
		var name := (world.people[pawn_id] as Pawn).given_name
		if given.has(name):
			shared = name
		given[name] = true
	if shared != "":
		assert_true(str(DevConsole.find_person(world, shared)["error"]).contains("Several"), "a shared given name is ambiguous")
	var h: Household = world.households[p.household_id]
	assert_eq(DevConsole.find_place(world, "the %ss" % h.name)["tile"], h.home_tile, "a household by name")
	assert_eq(DevConsole.find_place(world, "here", {"camera": Vector2(10.4, 20.6)})["tile"], Vector2i(10, 21))
	assert_eq(DevConsole.find_place(world, "12, 34")["tile"], Vector2i(12, 34))
	assert_true(DevConsole.find_place(world, "-3,4").has("error"), "off the map")


func test_teleport_indoors_and_the_cart() -> void:
	var world := _village(10)
	var baker := _person(world, "baker")
	var h: Household = world.households[baker.household_id]
	var other := _person(world, "smith")
	var result := _run(world, "tp %d %s" % [other.id, h.name])
	assert_true(result["ok"], result["text"])
	assert_eq(other.tile, h.home_tile, "into the Baxters' house")
	assert_true(world.building_at(other.tile) != null)
	baker.tile = h.home_tile
	assert_true(_run(world, "tp %d %d" % [_person(world, "farmer").id, baker.id])["ok"], "to someone indoors")
	var b := world.building_at(h.home_tile)
	assert_eq(DevConsole.find_place(world, "this", {"selected": "building:%d" % b.id})["tile"], b.door_inside)
	assert_eq(DevConsole.find_place(world, "this", {"selected": "household:%d" % h.id})["tile"], h.home_tile)
	# The carter driving on the road can't be taken off the cart; nothing changes.
	var cart: Cart = world.carts[world.carts.keys()[0]]
	for i in 200:
		if cart.at == "" and cart.driver_id != 0:
			break
		world.run_ticks(SimClock.TICKS_PER_HOUR / 4)
	assert_true(cart.at == "" and cart.driver_id != 0, "the cart sets out within two days")
	var driver: Pawn = world.people[cart.driver_id]
	var before := world.compute_hash()
	result = _run(world, "tp %d hamlet" % driver.id)
	assert_false(result["ok"], "the driver stays on the cart")
	assert_true(str(result["text"]).contains("driving"), result["text"])
	assert_eq(world.compute_hash(), before, "and nothing changed")
	for pawn_id in cart.passenger_ids.duplicate():
		assert_true(_run(world, "tp %d hamlet" % pawn_id)["ok"], "a passenger gets off")
		assert_false(cart.riders().has(int(pawn_id)))


func test_set_health_to_nothing_kills() -> void:
	var world := _village(11)
	var p := _person(world, "smith")
	assert_true(_run(world, "set %d health 0" % p.id)["ok"])
	assert_false(p.alive)
	assert_eq(p.death_cause, "dev")
	assert_false(_run(world, "set %d hunger 50" % p.id)["ok"], "not on the dead")


func test_theft_switch() -> void:
	var world := _village(1)
	assert_true(world.npc_theft, "on since the balance pass (D50)")
	assert_true(str(_run(world, "theft")["text"]).contains("on"))
	assert_true(_run(world, "theft off")["ok"])
	assert_false(world.npc_theft)
	assert_true(_run(world, "theft on")["ok"])
	assert_true(world.npc_theft)
	assert_false(_run(world, "theft maybe")["ok"])


func test_pots_switch() -> void:
	var world := _village(1)
	assert_true(world.pots_needed, "on since the balance pass (D50)")
	assert_true(str(_run(world, "pots")["text"]).contains("on"))
	assert_true(_run(world, "pots off")["ok"])
	assert_false(world.pots_needed)
	assert_true(_run(world, "pots on")["ok"])
	assert_true(world.pots_needed)
	assert_false(_run(world, "pots maybe")["ok"])


func test_wants_switch() -> void:
	var world := _village(1)
	assert_true(world.wants, "on since the balance pass (D50)")
	assert_true(str(_run(world, "wants")["text"]).contains("on"))
	assert_true(_run(world, "wants off")["ok"])
	assert_false(world.wants)
	assert_true(str(_run(world, "wants")["text"]).contains("comforts"))
	assert_true(_run(world, "wants on")["ok"])
	assert_true(world.wants)
	assert_false(_run(world, "wants maybe")["ok"])
