extends TestCase
## Light and sight (GDD §4, §37, §38, §42): the sky, fires and torches, walls, who sees
## whom, and the witnesses recorded with a crime.

const Village := preload("res://tests/support/village.gd")
const HOUR := SimClock.TICKS_PER_HOUR
## A cottage (5 x 3 tiles) at (100, 100): floor x 100-104, y 100-102, door on the south side
## at (102, 102), the hearth in the middle at (102, 101).
const COTTAGE_AT := Vector2i(100, 100)
const HEARTH := Vector2i(102, 101)


## The small test village with a cottage and its hearth, nobody acting on their own, and a
## dry, moonless night at 23:00 on day 1.
func _scene() -> Dictionary:
	var w := Village.build()
	for pawn_id in w.people_ids():
		(w.people[pawn_id] as Pawn).ai_enabled = false
	var home := w.add_building("cottage", COTTAGE_AT, false, "south", Ownership.household(1), 1)
	var hearth := w.add_station("hearth", HEARTH, Ownership.household(1), 1)
	w.weather.rain_from = 0
	w.weather.rain_until = 0
	w.weather.moonlit_tonight = false
	w.weather.moonlit_last_night = false
	w.clock.tick = 23 * HOUR
	return {"w": w, "home": home, "hearth": hearth}


func _pawn(w: WorldState, pawn_id: int, tile: Vector2i) -> Pawn:
	var p: Pawn = w.people[pawn_id]
	p.tile = tile
	return p


func test_the_sky_outdoors_and_half_of_it_indoors() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var outside := Vector2i(90, 90)
	var inside := Vector2i(100, 100)
	assert_near(Light.at(w, outside, w.clock.tick), Weather.SKY_MOONLESS, 0.0001, "a moonless night")
	assert_near(Light.at(w, inside, w.clock.tick), Weather.SKY_MOONLESS * Light.INDOOR_SKY, 0.0001, "indoors, the hearth out")
	var noon := 12 * HOUR
	assert_near(Light.at(w, outside, noon), 1.0, 0.0001)
	assert_near(Light.at(w, inside, noon), Light.INDOOR_SKY, 0.0001, "indoors gets half the day's light")


func test_a_hearth_lights_its_home_and_nothing_outside() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var t := w.clock.tick
	var dark_inside := Weather.SKY_MOONLESS * Light.INDOOR_SKY
	assert_near(Light.at(w, Vector2i(100, 101), t), dark_inside, 0.0001, "unlit")
	hearth.fuel_hours = 4.0
	assert_near(Light.at(w, HEARTH, t), 1.0, 0.0001, "full at the fire")
	assert_near(Light.at(w, Vector2i(100, 101), t), dark_inside + 0.5, 0.0001, "half the radius away: +0.5")
	assert_near(Light.at(w, Vector2i(104, 102), t), dark_inside + 1.0 - sqrt(5.0) / 4.0, 0.0001, "fades with distance")
	assert_near(Light.at(w, Vector2i(102, 103), t), Weather.SKY_MOONLESS, 0.0001, "the walls keep it in: outside the door")
	assert_near(Light.at(w, Vector2i(102, 99), t), Weather.SKY_MOONLESS, 0.0001, "behind the back wall")
	var kinds := []
	for source in Light.sources(w, t):
		kinds.append(source["kind"])
	assert_eq(kinds, ["hearth"])


func test_ovens_and_forges_give_light_only_in_use() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var forge := w.add_station("forge", Vector2i(60, 60), Ownership.household(3), 3)
	assert_near(Light.at(w, Vector2i(61, 60), w.clock.tick), Weather.SKY_MOONLESS, 0.0001, "a cold forge")
	forge.user_id = 6
	assert_near(Light.at(w, Vector2i(61, 60), w.clock.tick), Weather.SKY_MOONLESS + 1.0 - 1.0 / 3.0, 0.0001, "radius 3")
	assert_near(Light.at(w, Vector2i(63, 60), w.clock.tick), Weather.SKY_MOONLESS, 0.0001, "nothing at the radius")


func test_light_adds_up_to_one_and_buildings_cast_shadows() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var t := w.clock.tick
	var carrier := _pawn(w, 5, Vector2i(102, 104))  # two tiles south of the door, outdoors
	carrier.torch_until = t + HOUR
	assert_near(Light.at(w, Vector2i(102, 104), t), 1.0, 0.0001, "capped at 1")
	assert_near(Light.at(w, Vector2i(105, 104), t), Weather.SKY_MOONLESS + 1.0 - 3.0 / 5.0, 0.0001, "torch radius 5")
	assert_near(Light.at(w, Vector2i(102, 101), t), Weather.SKY_MOONLESS * Light.INDOOR_SKY, 0.0001, "no light through the walls")
	# A torch west of the cottage doesn't light the tiles in its shadow, east of it.
	carrier.tile = Vector2i(98, 101)
	assert_true(Light.at(w, Vector2i(98, 104), t) > 0.3, "in the open")
	assert_near(Light.at(w, Vector2i(105, 101), t), Weather.SKY_MOONLESS, 0.0001, "behind the cottage")
	# A second torch adds its light, up to the cap.
	var other := _pawn(w, 6, Vector2i(94, 101))
	other.torch_until = t + HOUR
	var between := Light.at(w, Vector2i(96, 101), t)
	assert_near(between, minf(Weather.SKY_MOONLESS + 2.0 * (1.0 - 2.0 / 5.0), 1.0), 0.0001)


func test_sight_range() -> void:
	assert_near(Sight.range_for(5, 1.0, false), 13.0, 0.0001, "(8 + Perception) x light")
	assert_near(Sight.range_for(8, 0.5, false), 8.0, 0.0001, "at dusk")
	assert_near(Sight.range_for(5, 0.1, false), 2.0, 0.0001, "never less than 2")
	assert_near(Sight.range_for(5, 1.0, true), 26.0, 0.0001, "a torch carrier is seen from twice as far")
	assert_near(Sight.range_for(5, 0.1, true), 4.0, 0.0001)


## GDD §42: a theft in darkness beyond any light goes unwitnessed; the same theft beside a
## hearth is seen. A torch doubles the distance you can be seen from.
func test_who_witnesses_by_the_light() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var thief := _pawn(w, 7, Vector2i(103, 101))  # beside the hearth, inside the cottage
	var alice := _pawn(w, 1, Vector2i(100, 101))  # three tiles away, inside
	_pawn(w, 2, Vector2i(80, 80))  # far away
	for pawn_id in [3, 4, 5, 6]:
		_pawn(w, pawn_id, Vector2i(20, 20 + pawn_id))
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "in the dark, three tiles is too far")
	hearth.fuel_hours = 4.0
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id], "beside a lit hearth")
	alice.asleep = true
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "sleepers see nothing")
	alice.asleep = false
	# Outdoors on a moonless night: seen within 2 tiles, or from afar with a torch.
	thief.tile = Vector2i(60, 20)
	alice.tile = Vector2i(65, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "five tiles away in the dark")
	alice.tile = Vector2i(62, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id], "two tiles away")
	thief.torch_until = w.clock.tick + HOUR
	alice.tile = Vector2i(85, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id], "25 tiles away, but he carries a torch")
	alice.tile = Vector2i(87, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "beyond 26 tiles")
	# By day: 13 tiles, or 26 with a torch.
	w.clock.tick = 12 * HOUR
	thief.torch_until = 0
	alice.tile = Vector2i(73, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id])
	alice.tile = Vector2i(80, 20)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "20 tiles: too far by day")
	thief.torch_until = w.clock.tick + HOUR
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id], "a torch doubles the distance")


func test_walls_block_sight() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	w.clock.tick = 12 * HOUR
	for pawn_id in [2, 3, 4, 5, 6]:
		_pawn(w, pawn_id, Vector2i(20, 20 + pawn_id))
	var thief := _pawn(w, 7, Vector2i(101, 100))  # inside the cottage
	var alice := _pawn(w, 1, Vector2i(102, 103))  # just outside the door
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "a theft indoors is seen only by those inside")
	alice.tile = Vector2i(104, 102)
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id])
	assert_true(Sight.sees_pawn(w, alice, thief))
	# Outdoors, the cottage stands between them.
	thief.tile = Vector2i(98, 101)
	alice.tile = Vector2i(106, 101)
	assert_false(Sight.clear_line(w, thief.tile, alice.tile))
	assert_eq(Sight.witnesses(w, thief, thief.tile), [], "the cottage hides him")
	alice.tile = Vector2i(101, 106)
	assert_true(Sight.clear_line(w, thief.tile, alice.tile), "a clear view past the corner")
	assert_eq(Sight.witnesses(w, thief, thief.tile), [alice.id])


func test_a_crime_is_recorded_with_its_witnesses() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	(s["hearth"] as Station).fuel_hours = 4.0
	for pawn_id in [2, 4, 5, 6]:
		_pawn(w, pawn_id, Vector2i(20, 20 + pawn_id))
	var thief := _pawn(w, 7, Vector2i(103, 101))
	_pawn(w, 1, Vector2i(100, 101))
	_pawn(w, 3, Vector2i(101, 102))
	w.record_crime(thief, "theft", "home:1")
	var event: Dictionary = w.events[w.events.size() - 1]
	assert_eq(event["crime"], "theft")
	assert_eq(event["witnesses"], [1, 3])


func test_lighting_a_torch_at_the_hearth() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var p := _pawn(w, 4, Vector2i(101, 101))
	p.actions = [{"type": "light_torch"}]
	w.step()
	assert_eq(p.last_failure, "no fire here to light a torch at", "the hearth is out")
	hearth.fuel_hours = 8.0
	p.last_failure = ""
	p.actions = [{"type": "light_torch"}]
	w.step()
	assert_eq(p.last_failure, "no torch to light")
	w.create_items(p.inventory, "torch", 2, p.owner_key(), "test")
	p.last_failure = ""
	p.actions = [{"type": "light_torch"}]
	while not p.actions.is_empty():
		w.step()
	assert_eq(p.last_failure, "")
	assert_eq(p.inventory.count("torch"), 1, "one torch used up")
	assert_true(p.has_lit_torch(w.clock.tick))
	assert_eq(p.torch_until - w.clock.tick, 2 * HOUR - 1, "burns 2 hours from when it was lit")
	assert_eq(w.ledger.verify(), PackedStringArray())
	# Out in the dark it lights the way, until it burns out.
	p.tile = Vector2i(90, 90)
	assert_near(Light.at(w, Vector2i(90, 90), w.clock.tick), 1.0, 0.0001)
	w.clock.tick = p.torch_until
	assert_false(p.has_lit_torch(w.clock.tick))
	assert_near(Light.at(w, Vector2i(90, 90), w.clock.tick), w.weather.sky_light(w.clock.tick), 0.0001, "burned out")
	# Lit again, and put out.
	p.tile = Vector2i(101, 101)
	p.actions = [{"type": "light_torch"}, {"type": "douse_torch"}]
	while not p.actions.is_empty():
		w.step()
	assert_eq(p.inventory.count("torch"), 0)
	assert_false(p.has_lit_torch(w.clock.tick), "put out")
	assert_eq(w.ledger.verify(), PackedStringArray())


## Ticks a round of drawing water takes at the hour given, with or without a lit torch in hand.
func _water_ticks(hour: int, torch: bool) -> int:
	var s := _scene()
	var w: WorldState = s["w"]
	w.clock.tick = hour * HOUR
	var well := w.add_station("well", Vector2i(90, 90), Ownership.NOBODY)
	var p := _pawn(w, 4, Vector2i(90, 91))
	w.create_items(p.inventory, "bucket", 1, p.owner_key(), "test")
	if torch:
		p.torch_until = w.clock.tick + HOUR
	p.actions = [{"type": "work", "recipe": "draw_water", "station": well.id}]
	var start := w.clock.tick
	w.step()
	return int(p.actions[0]["end_tick"]) - start


func test_work_in_the_dark_is_slower_unless_a_torch_lights_it() -> void:
	var by_day := _water_ticks(12, false)
	var at_night := _water_ticks(23, false)
	assert_eq(at_night, roundi(by_day * WorkRules.DARK_WORK_MULT), "1.5x as long below light 0.3")
	assert_eq(_water_ticks(23, true), by_day, "a torch in hand lights the work")


func test_people_light_a_torch_to_go_out_after_dark() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var home: Building = s["home"]
	var h: Household = w.households[1]
	h.home_tile = Vector2i(101, 101)
	h.home_rect = home.rect
	hearth.fuel_hours = 8.0
	var p := _pawn(w, 4, Vector2i(101, 101))
	var out := [JobScripts.go(Vector2i(90, 90))]
	var tick := w.clock.tick
	assert_eq(AISystem.with_torch(w, p, out, tick), out, "no torch in the house")
	w.create_items(h.stores, "torch", 2, h.owner_key(), "test")
	var lit := AISystem.with_torch(w, p, out, tick)
	assert_eq(lit.size(), 3)
	assert_eq(lit[0]["to"], HEARTH, "to the hearth...")
	assert_eq(lit[1]["type"], "light_torch", "...to light one")
	assert_eq(AISystem.with_torch(w, p, [JobScripts.go(Vector2i(103, 101))], tick).size(), 1, "not to stay in")
	assert_eq(AISystem.with_torch(w, p, out, 12 * HOUR).size(), 1, "not by day")
	p.actions = lit
	while not p.actions.is_empty():
		w.step()
	assert_true(p.has_lit_torch(w.clock.tick), "out in the dark with a torch")
	assert_eq(h.stores.count("torch"), 1, "one of the household's two")
	p.tile = Vector2i(101, 101)
	var back := AISystem.with_torch(w, p, [{"type": "sleep", "until_rest": 95.0}], w.clock.tick)
	assert_eq(back[0]["type"], "douse_torch", "home to bed: put it out")
	var errand := AISystem.with_torch(w, p, [JobScripts.go(Vector2i(103, 101))], w.clock.tick)
	assert_eq(errand.size(), 1, "kept burning in the house for the next trip out")


## D65: the evening's walk to the gathering place goes unlit (the torches for it burned the
## winter's fuel); any other walk out in the dark still gets one.
func test_no_torch_for_the_evenings_walk() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var home: Building = s["home"]
	var h: Household = w.households[1]
	h.home_tile = Vector2i(101, 101)
	h.home_rect = home.rect
	hearth.fuel_hours = 8.0
	var p := _pawn(w, 4, Vector2i(101, 101))
	w.create_items(h.stores, "torch", 2, h.owner_key(), "test")
	var tick := w.clock.tick
	var evening := [JobScripts.go(Vector2i(90, 90)), {"type": "gather", "until": tick + HOUR, "spot": Vector2i(90, 90)},
		JobScripts.go(h.home_tile)]
	assert_eq(AISystem.with_torch(w, p, evening, tick), evening, "no torch for the evening")
	assert_eq(AISystem.with_torch(w, p, [JobScripts.go(Vector2i(90, 90))], tick).size(), 3, "a torch for an errand in the dark")


func test_households_keep_a_few_torches() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var hearth: Station = s["hearth"]
	var h: Household = w.households[1]
	h.home_tile = Vector2i(101, 101)
	hearth.fuel_hours = 8.0
	w.clock.tick = 12 * HOUR
	w.create_items(h.stores, "firewood", 6, h.owner_key(), "test")
	var p := _pawn(w, 1, Vector2i(101, 101))
	var HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
	var offer := HouseholdJobs.Torches.new().offer(AIContext.new(w, p, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "none at home: make some")
	p.actions = offer["actions"]
	while not p.actions.is_empty():
		w.step()
	assert_eq(h.stores.count("torch"), 2, "two torches from a bundle of firewood")
	assert_true(HouseholdJobs.Torches.new().offer(AIContext.new(w, p, w.clock.tick, {}, {})).is_empty(), "two kept")
