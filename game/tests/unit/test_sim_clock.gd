extends TestCase


func test_day_is_40_real_minutes_and_24_game_hours() -> void:
	assert_near(SimClock.TICKS_PER_DAY * SimClock.TICK_REAL_SECONDS, 40.0 * 60.0, 0.001)
	assert_near(SimClock.TICKS_PER_DAY * SimClock.GAME_SECONDS_PER_TICK, 86400.0, 0.001)
	assert_eq(SimClock.DAYS_PER_YEAR, 16)


func test_new_world_starts_at_dawn_on_spring_day_1() -> void:
	var clock := SimClock.new()
	assert_eq(clock.date_string(), "Year 1, Spring day 1")
	assert_eq(clock.time_string(), "06:00")
	assert_eq(clock.season(), SimClock.Season.SPRING)


func test_minutes() -> void:
	var clock := SimClock.new(6 * SimClock.TICKS_PER_HOUR + 500)
	assert_eq(clock.time_string(), "06:30")
	assert_near(clock.hour_of_day(), 6.5, 0.0001)


func test_seasons_and_years_roll_over() -> void:
	var clock := SimClock.new(4 * SimClock.TICKS_PER_DAY)
	assert_eq(clock.date_string(), "Year 1, Summer day 1")
	clock.tick = 15 * SimClock.TICKS_PER_DAY + 23 * SimClock.TICKS_PER_HOUR
	assert_eq(clock.date_string(), "Year 1, Winter day 4")
	assert_eq(clock.time_string(), "23:00")
	clock.tick = 16 * SimClock.TICKS_PER_DAY
	assert_eq(clock.date_string(), "Year 2, Spring day 1")
	assert_eq(clock.day_of_year(), 1)


func test_ticks_until_next_day() -> void:
	var clock := SimClock.new()
	assert_eq(clock.ticks_until_next_day(), 18 * SimClock.TICKS_PER_HOUR)
