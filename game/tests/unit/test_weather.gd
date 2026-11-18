extends TestCase
## Weather, daylight and temperature, and what they do to crops and walking (GDD §4, §31, §38).

const DAY := SimClock.TICKS_PER_DAY
const HOUR := SimClock.TICKS_PER_HOUR


## A tick at an hour of a day (day 0 = spring day 1).
static func _at(day: int, hour: float) -> int:
	return day * DAY + roundi(hour * HOUR)


func test_daylight_by_season() -> void:
	assert_eq(Weather.daylight_hours(SimClock.Season.SPRING), 12.0)
	assert_eq(Weather.daylight_hours(SimClock.Season.SUMMER), 15.0)
	assert_eq(Weather.daylight_hours(SimClock.Season.AUTUMN), 12.0)
	assert_eq(Weather.daylight_hours(SimClock.Season.WINTER), 9.0)
	assert_eq(Weather.sunrise(SimClock.Season.SUMMER), 4.5)
	assert_eq(Weather.sunset(SimClock.Season.WINTER), 16.5)


func test_sky_light_through_a_dry_spring_day() -> void:
	var w := Weather.new()
	w.moonlit_last_night = true
	w.moonlit_tonight = false
	assert_eq(w.sky_light(_at(0, 3.0)), Weather.SKY_MOONLIT, "last night was moonlit")
	assert_eq(w.part_of_day(_at(0, 6.5)), "dawn")
	assert_eq(w.sky_light(_at(0, 6.5)), Weather.SKY_DUSK, "the first hour of daylight is dawn")
	assert_eq(w.sky_light(_at(0, 12.0)), Weather.SKY_DAY)
	assert_eq(w.sky_light(_at(0, 17.5)), Weather.SKY_DUSK, "the last hour is dusk")
	assert_eq(w.sky_light(_at(0, 22.0)), Weather.SKY_MOONLESS, "tonight is moonless")
	assert_eq(w.part_of_day(_at(0, 22.0)), "night")


func test_rain_dims_the_day_and_hides_the_moon() -> void:
	var w := Weather.new()
	w.moonlit_tonight = true
	w.rain_from = _at(0, 10.0)
	w.rain_until = _at(0, 23.0)
	assert_eq(w.sky_light(_at(0, 9.0)), Weather.SKY_DAY, "before the rain")
	assert_eq(w.sky_light(_at(0, 12.0)), Weather.SKY_OVERCAST)
	assert_eq(w.sky_light(_at(0, 17.5)), Weather.SKY_DUSK, "dusk is darker than overcast anyway")
	assert_eq(w.sky_light(_at(0, 22.0)), Weather.SKY_MOONLESS, "clouds hide the moon")
	assert_eq(w.sky_light(_at(0, 23.5)), Weather.SKY_MOONLIT, "the rain has stopped")
	assert_true(w.is_raining(_at(0, 10.0)))
	assert_false(w.is_raining(_at(0, 23.0)))


func test_temperature_follows_the_day_and_the_season() -> void:
	for season in SimClock.SEASONS_PER_YEAR:
		assert_near(Weather.temperature_at(season, 5.0), Weather.NIGHT_TEMP_C[season], 0.001, "coldest at 05:00")
		assert_near(Weather.temperature_at(season, 15.0), Weather.DAY_TEMP_C[season], 0.001, "warmest at 15:00")
		for hour in 24:
			var t := Weather.temperature_at(season, hour)
			assert_true(t >= Weather.NIGHT_TEMP_C[season] - 0.001 and t <= Weather.DAY_TEMP_C[season] + 0.001)
	var w := Weather.new()
	for hour in 24:
		assert_false(w.is_frost(_at(0, hour)), "no frost in spring")
		assert_false(w.is_frost(_at(9, hour)), "nor in autumn")
	assert_true(w.is_frost(_at(12, 0.0)), "frost from the first winter night")
	assert_false(w.is_frost(_at(12, 15.0)), "0 °C at the warmest is not below freezing")


func test_rain_and_storms_by_season() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var w := Weather.new()
	var days := 3000
	for season in SimClock.SEASONS_PER_YEAR:
		var wet := 0
		var storms := 0
		for i in days:
			var day := season * SimClock.DAYS_PER_SEASON + (i % SimClock.DAYS_PER_SEASON) + (i / SimClock.DAYS_PER_SEASON) * SimClock.DAYS_PER_YEAR
			w.draw_day(day, rng)
			if w.rains_today():
				wet += 1
				var hours := (w.rain_until - w.rain_from) / HOUR
				assert_true(hours >= Weather.RAIN_HOURS_MIN and hours <= Weather.RAIN_HOURS_MAX)
				assert_true(w.rain_from >= day * DAY and w.rain_until <= (day + 1) * DAY, "the rain falls within its day")
			if w.storm:
				storms += 1
				assert_true(w.rains_today(), "a storm brings rain")
				assert_true(w.strikes.size() <= Weather.MAX_STRIKES)
				for t in w.strikes:
					assert_true(w.is_raining(t), "lightning strikes while it rains")
			else:
				assert_true(w.strikes.is_empty())
			assert_eq(w.day, day)
		var storm_chance: float = Weather.STORM_CHANCE[season]
		var expected := storm_chance + (1.0 - storm_chance) * float(Weather.RAIN_CHANCE[season])
		assert_near(float(wet) / days, expected, 0.035, "rainy days in season %d" % season)
		assert_near(float(storms) / days, storm_chance, 0.025, "storms in season %d" % season)


func test_dry_spell_from_the_third_dry_day() -> void:
	var w := Weather.new()
	var rng := RandomNumberGenerator.new()
	var seen_spell := false
	var dry_run := 0
	for day in 200:
		w.draw_day(day, rng)
		dry_run = 0 if w.rains_today() else dry_run + 1
		assert_eq(w.dry_days, dry_run)
		assert_eq(w.is_dry_spell(), dry_run >= 3)
		seen_spell = seen_spell or w.is_dry_spell()
	assert_true(seen_spell)


func test_moon_carries_over_to_the_morning() -> void:
	var w := Weather.new()
	var rng := RandomNumberGenerator.new()
	for day in 20:
		var tonight := w.moonlit_tonight
		w.draw_day(day, rng)
		assert_eq(w.moonlit_last_night, tonight, "the night before lasts until sunrise")


func test_each_world_draws_its_days_weather_from_its_seed() -> void:
	var a := WorldState.new(5)
	var b := WorldState.new(5)
	assert_eq(a.weather.day, 0, "the first day's weather exists from the start")
	for i in 3:
		a.run_ticks(a.ticks_until_next_day())
		b.run_ticks(b.ticks_until_next_day())
		assert_eq(a.weather.get_state(), b.weather.get_state())
	assert_eq(a.weather.day, 2, "the day's hash is taken with its own weather")
	a.step()
	assert_eq(a.weather.day, 3, "the new day's weather comes with its first tick")
	assert_eq(a.daily_hashes, b.daily_hashes)
	var c := WorldState.new(6)
	var differs := false
	for i in 3:
		c.run_ticks(c.ticks_until_next_day())
	differs = c.weather.get_state() != a.weather.get_state()
	assert_true(differs, "another seed gives other weather")


func test_frost_kills_unharvested_wheat_in_winter() -> void:
	var w := WorldState.new(1)
	w.crops[Vector2i(10, 10)] = {"plant": "wheat", "sown_day": 2, "owner": "household:1"}
	w.crops[Vector2i(11, 10)] = {"plant": "wheat", "sown_day": 9, "owner": "household:1"}
	w.clock.tick = _at(11, 22.0)  # autumn's last evening
	w.run_ticks(HOUR + 1)
	assert_eq(w.crops.size(), 2, "no frost in autumn")
	w.run_ticks(HOUR)
	assert_true(w.crops.is_empty(), "the first winter night kills ripe and green wheat alike")
	var frost := {}
	for e in w.events:
		if e["type"] == "frost":
			frost = e
	assert_eq(int(frost.get("tiles", 0)), 2)


func test_summer_dry_spells_cut_the_yield_to_at_most_30_percent() -> void:
	var w := WorldState.new(1)
	var tile := Vector2i(10, 10)
	w.crops[tile] = {"plant": "wheat", "sown_day": 2, "owner": "household:1"}
	# A spring dry spell does nothing.
	w.clock.tick = _at(3, 4.5)
	w.weather.day = 3
	w.weather.dry_days = 5
	w.run_ticks(HOUR)
	assert_near(FloraSystem.crop_yield(w.crops[tile]), 1.0, 0.0001, "only summer dry spells hurt")
	# Summer: each dry-spell day takes 7.5%, down to 70%.
	var expected := [0.925, 0.85, 0.775, 0.7, 0.7]
	for i in expected.size():
		w.clock.tick = _at(4 + i, 4.5)
		w.weather.day = 4 + i
		w.weather.dry_days = 3 + i
		w.run_ticks(HOUR)
		assert_near(FloraSystem.crop_yield(w.crops[tile]), expected[i], 0.0001, "after %d dry-spell days" % (i + 1))
	# A summer day that isn't in a dry spell does nothing.
	w.crops[tile].erase("yield")
	w.clock.tick = _at(5, 4.5)
	w.weather.day = 5
	w.weather.dry_days = 2
	w.run_ticks(HOUR)
	assert_near(FloraSystem.crop_yield(w.crops[tile]), 1.0, 0.0001, "two dry days aren't a spell")


func test_a_withered_tile_gives_no_sheaf() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	var home: Household = h["h_farmer"]
	var p := w.add_pawn("Test", home.name, home.id, Pawn.Sex.MALE, -30 * SimClock.DAYS_PER_YEAR)
	p.ai_enabled = false
	w.create_items(p.inventory, "sickle", 1, p.owner_key(), "test")
	var tiles := [w.plan.hamlet_field.position, w.plan.hamlet_field.position + Vector2i(1, 0)]
	for tile: Vector2i in tiles:
		w.crops[tile] = {"plant": "wheat", "sown_day": -10, "owner": home.owner_key()}
	w.crops[tiles[0]]["yield"] = 0.0
	p.tile = tiles[0]
	p.actions = JobScripts.work_site("harvest_wheat", tiles[0]) + JobScripts.work_site("harvest_wheat", tiles[1])
	var ticks := 0
	while not p.actions.is_empty() and ticks < 20000:
		w.step()
		ticks += 1
	assert_eq(p.last_failure, "")
	assert_true(w.crops.is_empty(), "both tiles were cut")
	assert_eq(p.inventory.count("wheat_sheaf"), 1, "only the healthy tile gave a sheaf")


func test_rain_slows_walking_on_dirt_by_ten_percent() -> void:
	var dry := _road_walk_ticks(false)
	var wet := _road_walk_ticks(true)
	assert_true(dry[1] > 0, "the walk crosses dirt")
	var expected: float = dry[0] + dry[1] * (Weather.RAIN_DIRT_COST - 1.0) / (JobSystem.WALK_TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS)
	assert_near(wet[0], expected, 2.0, "dirt costs 10% more to cross in the rain")
	assert_true(wet[0] > dry[0])


## Walks 40 tiles east along the road: [ticks taken, cost of the dirt tiles crossed].
func _road_walk_ticks(raining: bool) -> Array:
	var w := WorldState.new(1)
	var p := w.add_pawn("Walker", "Test", 0, Pawn.Sex.MALE, -30 * SimClock.DAYS_PER_YEAR)
	p.ai_enabled = false
	var x := 300
	p.tile = Vector2i(x, roundi(w.plan.road_y_at(x)))
	var target := Vector2i(x + 40, roundi(w.plan.road_y_at(x + 40)))
	if raining:
		w.weather.rain_from = w.clock.tick
		w.weather.rain_until = w.clock.tick + HOUR
	var dirt_cost := 0.0
	var path := w.find_path(p.tile, target)
	for i in range(1, path.size()):
		if Terrain.is_dirt(w.map.get_terrain(path[i])):
			var step := 1.41421356 if (path[i].x != path[i - 1].x and path[i].y != path[i - 1].y) else 1.0
			dirt_cost += step * w.pathfinder().cost_at(path[i])
	p.actions = [JobScripts.go(target)]
	var ticks := 0
	while not p.actions.is_empty() and ticks < 5000:
		w.step()
		ticks += 1
	assert_eq(p.tile, target)
	return [ticks, dirt_cost]
