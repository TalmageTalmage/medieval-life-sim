extends TestCase
## Fire (GDD §39): what burns, how it spreads and burns out, what it destroys, how fires
## start, and people getting out of its way.

const Village := preload("res://tests/support/village.gd")
const HOUR := SimClock.TICKS_PER_HOUR
## A thatched cottage (5 x 3 tiles) at (100, 100), door south at (102, 102), on grass.
const COTTAGE_AT := Vector2i(100, 100)


## The small test village with household 1's cottage and its stores, on a dry day at noon
## with no wind, nobody acting on their own.
func _scene() -> Dictionary:
	var w := Village.build()
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		p.tile = Vector2i(20, 180)
	var home := w.add_building("cottage", COTTAGE_AT, false, "south", Ownership.household(1), 1)
	var h: Household = w.households[1]
	h.home_tile = Vector2i(101, 101)
	h.home_rect = home.rect
	w.weather.rain_from = 0
	w.weather.rain_until = 0
	w.weather.dry_days = 2
	w.weather.wind_strength = 0.0
	w.weather.strikes = []
	w.clock.tick = 12 * HOUR
	return {"w": w, "home": home, "h": h}


func _burn(w: WorldState, steps: int) -> void:
	for i in steps:
		FireSystem.step(w, w.clock.tick)


func test_what_burns() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	assert_near(FireSystem.flammability(w, Vector2i(101, 101)), 0.9, 0.0001, "a thatched roof")
	var manor := w.add_building("manor", Vector2i(140, 100), false, "south", Ownership.faction(Village.BARONY), 0)
	assert_eq(FireSystem.flammability(w, manor.rect.position), 0.0, "slate and stone don't burn")
	var grass := Vector2i(90, 110)
	assert_eq(w.map.get_terrain(grass), Terrain.GRASS)
	assert_near(FireSystem.flammability(w, grass), 0.6, 0.0001, "dry grass")
	w.weather.dry_days = 1
	assert_near(FireSystem.flammability(w, grass), 0.1, 0.0001, "wet the day after rain")
	w.weather.dry_days = 2
	w.create_items(w.ground_at(grass, true), "straw", 4, Ownership.household(1), "test")
	assert_near(FireSystem.flammability(w, grass), 1.0, 0.0001, "a straw pile")
	assert_eq(FireSystem.flammability(w, w.plan.hamlet_yard.position + Vector2i(2, 2)), 0.0, "a dirt yard")
	var field := w.plan.hamlet_field.position
	assert_eq(FireSystem.flammability(w, field), 0.0, "a ploughed field")
	w.crops[field] = {"plant": "wheat", "sown_day": 0, "owner": "x"}
	assert_near(FireSystem.flammability(w, field), 0.6, 0.0001, "standing wheat")


func test_a_house_fire_burns_the_house_and_its_stores() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var h: Household = s["h"]
	var home: Building = s["home"]
	var key := h.owner_key()
	w.create_items(h.stores, "grain", 20000, key, "test")
	w.create_items(h.stores, "firewood", 10, key, "test")
	w.create_items(h.stores, "coin", 40, key, "test")
	w.create_items(h.stores, "knife", 1, key, "test")
	assert_true(FireSystem.ignite(w, Vector2i(100, 100), "test"))
	assert_true(FireSystem.is_burning(w, Vector2i(100, 100)))
	_burn(w, 400)
	assert_true(w.fires.is_empty(), "it burned itself out")
	assert_true(home.burned, "the cottage is burned")
	assert_eq(h.stores.count("grain"), 0, "the grain burned with the house")
	assert_eq(h.stores.count("firewood"), 0)
	assert_eq(h.stores.count("coin"), 40, "coin doesn't burn")
	assert_eq(h.stores.count("knife"), 1, "nor metal")
	assert_eq(int(w.ledger.totals["grain"][Ledger.DESTROYED]), 20000, "in the ledger, as destroyed")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))
	assert_eq(FireSystem.flammability(w, Vector2i(101, 101)), 0.0, "a burned house doesn't burn again")


func test_rain_puts_fires_out_and_wind_drives_them() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var east := Vector2(1, 0)
	var calm := FireSystem.spread_chance(0.6, 1.0, Vector2i(1, 0), east, 0.0, 0.0)
	assert_near(calm, 0.6 * FireSystem.SPREAD, 0.0001, "flammability x intensity x spread")
	assert_near(FireSystem.spread_chance(0.6, 1.0, Vector2i(1, 0), east, 1.0, 0.0), calm * 2.0, 0.0001, "downwind: twice")
	assert_near(FireSystem.spread_chance(0.6, 1.0, Vector2i(-1, 0), east, 1.0, 0.0), calm * 0.5, 0.0001, "upwind: half")
	assert_near(FireSystem.spread_chance(0.6, 1.0, Vector2i(1, 0), east, 0.0, 0.8), calm * 0.2, 0.0001, "in the rain: a fifth")
	var tile := Vector2i(90, 110)
	FireSystem.ignite(w, tile, "test")
	w.weather.rain_from = w.clock.tick
	w.weather.rain_until = w.clock.tick + HOUR
	_burn(w, 6)
	assert_false(FireSystem.is_burning(w, tile), "the rain put it out")


func test_burned_out_fields_and_forest_lose_their_crop_and_trees() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var field := w.plan.hamlet_field.position
	w.crops[field] = {"plant": "wheat", "sown_day": 0, "owner": "x"}
	FireSystem.ignite(w, field, "test")
	_burn(w, 60)
	assert_false(w.crops.has(field), "the wheat burned")
	var tree := Vector2i(300, 20)
	w.trees[tree] = {"stage": "mature", "since": -48}
	w.deadwood[tree + Vector2i(1, 0)] = 2
	FireSystem.burn_out(w, tree)
	assert_false(w.trees.has(tree), "the tree burned")


func test_a_dropped_torch_sets_the_grass_alight() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var p: Pawn = w.people[4]
	p.tile = Vector2i(90, 110)
	p.torch_until = w.clock.tick + 2 * HOUR
	p.rest = 0.1
	w.run_ticks(NeedsSystem.PERIOD_TICKS)
	assert_true(p.asleep, "collapsed")
	assert_false(p.has_lit_torch(w.clock.tick), "the torch fell from the hand")
	assert_true(w.dropped_torches.has(Vector2i(90, 110)) or FireSystem.is_burning(w, Vector2i(90, 110)), "where it fell")
	w.run_ticks(30 * FireSystem.STEP_TICKS)
	var started := false
	for e in w.events:
		started = started or (e["type"] == "fire" and e["cause"] == "dropped torch")
	assert_true(started, "within a few minutes the grass caught (25% a minute)")


func test_setting_someone_elses_house_alight_is_arson() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var p: Pawn = w.people[5]  # Dena, of the Wood household
	p.tile = Vector2i(101, 103)
	assert_eq(FireSystem.set_alight(w, p, Vector2i(101, 102)), "no lit torch")
	p.torch_until = w.clock.tick + HOUR
	var witness: Pawn = w.people[6]
	witness.tile = Vector2i(104, 106)
	p.actions = [{"type": "set_alight", "tile": Vector2i(101, 102)}]
	w.step()
	w.step()
	assert_eq(p.last_failure, "")
	assert_true(FireSystem.is_burning(w, Vector2i(101, 102)), "the thatch caught")
	var arson := 0
	for e in w.events:
		if e["type"] == "crime" and e["crime"] == "arson":
			arson += 1
			assert_true((e["witnesses"] as Array).has(witness.id), "seen by the neighbor")
	assert_eq(arson, 1)


func test_a_fire_lights_the_night_and_hurts_who_stands_in_it() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	w.clock.tick = 23 * HOUR
	w.weather.moonlit_tonight = false
	var tile := Vector2i(90, 110)
	var dark := Light.at(w, tile + Vector2i(1, 0), w.clock.tick)
	FireSystem.ignite(w, tile, "test")
	assert_true(Light.at(w, tile + Vector2i(1, 0), w.clock.tick) > dark + 0.5, "a burning tile lights 4 tiles round")
	var p: Pawn = w.people[7]
	p.tile = tile
	FireSystem.step(w, w.clock.tick)
	assert_true(p.health < 100.0, "burned")


func test_sleepers_wake_and_get_out_of_a_burning_house() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var home: Building = s["home"]
	var p: Pawn = w.people[1]
	p.ai_enabled = true
	p.tile = Vector2i(104, 100)
	p.asleep = true
	p.actions = [{"type": "sleep", "until_rest": 95.0}]
	p.job_kind = "sleep"
	FireSystem.ignite(w, Vector2i(100, 100), "test")
	for i in 600:
		w.step()
		if not home.contains(p.tile):
			break
	assert_false(p.asleep, "woken")
	assert_false(home.contains(p.tile), "out of the house")
	assert_true(p.alive)


func test_the_starving_get_out_at_night_without_stopping_for_a_torch() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var home: Building = s["home"]
	var h: Household = s["h"]
	w.clock.tick = SimClock.TICKS_PER_DAY + HOUR  # 01:00, dark
	var hearth := w.add_station("hearth", Vector2i(102, 101), Ownership.household(1), 1)
	hearth.fuel_hours = 4.0
	w.create_items(h.stores, "torch", 2, h.owner_key(), "test")
	var p: Pawn = w.people[1]
	p.ai_enabled = true
	p.tile = Vector2i(103, 101)
	p.hunger = 5.0  # starving: the AI looks again every round
	FireSystem.ignite(w, hearth.tile, "test")
	for i in 300:
		w.step()
		if not home.contains(p.tile):
			break
	assert_false(home.contains(p.tile), "out of the house")
	assert_true(p.alive)
	assert_eq(p.torch_until, 0, "no torch lit at the burning hearth")


func test_whoever_sees_a_fire_raises_the_alarm_and_it_wakes_the_neighbours() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var watcher: Pawn = w.people[5]
	watcher.tile = Vector2i(102, 106)  # outdoors, 4 tiles south of the cottage
	var sleeper: Pawn = w.people[6]
	sleeper.tile = Vector2i(110, 120)
	sleeper.asleep = true
	sleeper.actions = [{"type": "sleep", "until_rest": 95.0}]
	var far: Pawn = w.people[7]
	far.tile = Vector2i(200, 120)
	far.asleep = true
	FireSystem.ignite(w, Vector2i(101, 101), "test")
	FireSystem.raise_alarms(w, w.clock.tick)
	assert_eq(w.alarms.size(), 1, "the roof fire is seen from outside")
	assert_eq(int(w.alarms[0]["by"]), watcher.id)
	assert_false(sleeper.asleep, "woken within 30 tiles")
	assert_true(far.asleep, "too far to hear it")
	assert_false(FireSystem.alarm_near(w, Vector2i(110, 120)).is_empty())
	assert_true(FireSystem.alarm_near(w, Vector2i(200, 120)).is_empty())


func test_who_fights_fires() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var adult: Pawn = w.people[1]
	assert_true(FireSystem.fights(w, adult), "an adult fights")
	adult.birth_day = -60 * SimClock.DAYS_PER_YEAR
	assert_false(FireSystem.fights(w, adult), "the old keep clear")
	adult.birth_day = -10 * SimClock.DAYS_PER_YEAR
	assert_false(FireSystem.fights(w, adult), "so do children")


func test_a_bucket_of_water_and_the_thanks_for_it() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var tile := Vector2i(101, 102)
	FireSystem.ignite(w, tile, "test")
	w.fires[tile]["intensity"] = 0.6
	var helper: Pawn = w.people[5]  # Dena, of the Wood household
	helper.tile = Vector2i(101, 104)
	assert_eq(FireSystem.throw_water(w, helper, tile), "no water to throw")
	w.create_items(helper.inventory, "water", 1, helper.owner_key(), "test")
	FireSystem.raise_alarms(w, w.clock.tick)
	var owner: Pawn = w.people[1]
	var before := OpinionSystem.opinion(w, owner, helper)
	assert_eq(FireSystem.throw_water(w, helper, tile), "")
	assert_near(float(w.fires[tile]["intensity"]), 0.35, 0.0001, "each bucket takes 0.25 off")
	assert_eq(helper.inventory.count("water"), 0, "the water is used up")
	assert_eq(OpinionSystem.opinion(w, owner, helper), before + FireSystem.HELP_OPINION, "the household thinks better of the helper")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_a_tile_put_out_with_water_stays_soaked_for_an_hour() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var tile := Vector2i(101, 101)
	FireSystem.ignite(w, tile, "test")
	assert_false(FireSystem.douse(w, tile, 0.2), "not out yet")
	assert_true(FireSystem.douse(w, tile, 0.2), "out")
	assert_false(w.burnt.has(tile), "most of its fuel was left: not burned out")
	assert_near(FireSystem.flammability(w, tile), FireSystem.WET_GRASS, 0.0001, "soaked thatch burns like wet grass")
	w.clock.tick += SimClock.hours_to_ticks(FireSystem.SOAKED_HOURS)
	FireSystem.dry_out(w, w.clock.tick)
	assert_false(w.soaked.has(tile), "dry again")
	assert_near(FireSystem.flammability(w, tile), 0.9, 0.0001, "thatch again")


func test_a_household_whose_bucket_burned_draws_with_the_wells() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var h: Household = s["h"]
	var well := w.add_station("well", Vector2i(103, 108), Ownership.commons("hamlet"))
	w.create_items(well.pile, "bucket", 2, Ownership.commons("hamlet"), "test")
	w.create_items(h.stores, "grain", 5000, h.owner_key(), "test")
	w.create_items(h.stores, "firewood", 20, h.owner_key(), "test")
	assert_eq(h.stores.count("bucket"), 0, "no bucket at home")
	var p: Pawn = w.people[1]
	p.ai_enabled = true
	p.tile = h.home_tile
	var ticks := 0
	while h.stores.count("water") <= 0 and ticks < 4 * HOUR:
		w.step()
		ticks += 1
	assert_true(h.stores.count("water") > 0, "water fetched")
	w.run_ticks(HOUR / 10)
	assert_eq(well.pile.count("bucket"), 2, "the well's bucket left at the well")
	assert_eq(p.inventory.count("bucket"), 0)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_the_bucket_line_saves_the_house() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var home: Building = s["home"]
	var well := w.add_station("well", Vector2i(103, 108), Ownership.commons("hamlet"))
	w.create_items(well.pile, "bucket", 2, Ownership.commons("hamlet"), "test")
	var h: Household = s["h"]
	w.create_items(h.stores, "bucket", 1, h.owner_key(), "test")
	w.create_items(h.stores, "grain", 10000, h.owner_key(), "test")
	for pawn_id in [1, 2, 4, 5]:
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = true
		p.tile = Vector2i(98 + pawn_id, 106)
	FireSystem.ignite(w, Vector2i(104, 102), "test")
	var ticks := 0
	while not w.fires.is_empty() and ticks < 2 * HOUR:
		w.step()
		ticks += 1
	assert_true(w.fires.is_empty(), "the fire is out")
	assert_false(home.burned, "the cottage stands")
	assert_true(int(w.stats.get("buckets_thrown", 0)) >= 2, "%d buckets thrown" % int(w.stats.get("buckets_thrown", 0)))
	assert_eq(h.stores.count("grain"), 10000, "the stores were saved")
	w.run_ticks(HOUR)
	assert_eq(well.pile.count("bucket"), 2, "the well's buckets are put back")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_a_burned_out_tile_is_forgotten_once_it_can_burn_again() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var tile := Vector2i(110, 110)
	FireSystem.burn_out(w, tile)
	assert_true(w.burnt.has(tile))
	w.clock.tick += (FireSystem.BURNT_DAYS - 1) * SimClock.TICKS_PER_DAY
	FireSystem.dry_out(w, w.clock.tick)
	assert_true(w.burnt.has(tile), "still burned out")
	w.clock.tick += SimClock.TICKS_PER_DAY
	FireSystem.dry_out(w, w.clock.tick)
	assert_false(w.burnt.has(tile), "it can burn again: forgotten")


func test_a_borrowed_bucket_goes_back_to_its_own_well() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var own := w.add_station("well", Vector2i(103, 130), Ownership.commons("hamlet"))
	var other := w.add_station("well", Vector2i(103, 108), Ownership.commons("hale_market"))
	var p: Pawn = w.people[1]
	p.tile = Vector2i(103, 106)
	var bucket := w.create_items(p.inventory, "bucket", 1, Ownership.commons("hamlet"), "test")[0]
	var FireJobs := preload("res://scripts/ai/job_givers/fire_jobs.gd")
	var offer := FireJobs.ReturnBucket.new().offer(AIContext.new(w, p, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	var to := ""
	for a in offer["actions"]:
		if a["type"] == "drop":
			to = str(a["place"])
	assert_eq(to, "station:%d" % own.id, "to the hamlet's well, not the nearer town well %d" % other.id)
	assert_eq(int(offer["actions"][1]["stack"]), bucket.id)


func test_each_bucket_line_counts_its_own_places() -> void:
	var s := _scene()
	var w: WorldState = s["w"]
	var h: Household = s["h"]
	var well := w.add_station("well", Vector2i(103, 112), Ownership.commons("hamlet"))
	w.create_items(well.pile, "bucket", 2, Ownership.commons("hamlet"), "test")
	FireSystem.ignite(w, Vector2i(104, 102), "test")
	w.alarms.append({"tile": Vector2i(104, 102), "tick": w.clock.tick, "by": 0, "helped": {}})
	var elsewhere: Pawn = w.people[4]  # in a line at some other well
	elsewhere.job_kind = "fight"
	elsewhere.actions = [{"type": "bucket_line", "head": Vector2i(10, 10), "every": 20, "well": well.id + 1000}]
	var p: Pawn = w.people[2]
	p.tile = Vector2i(103, 110)
	var FireJobs := preload("res://scripts/ai/job_givers/fire_jobs.gd")
	var offer := FireJobs.Fight.new().offer(AIContext.new(w, p, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	var line: Dictionary = offer["actions"].back()
	var spot: Dictionary = offer["actions"][offer["actions"].size() - 2]
	assert_eq(int(line["well"]), well.id)
	assert_eq(spot["to"], line["head"], "first in this line: at its head")
	assert_true(h != null)
