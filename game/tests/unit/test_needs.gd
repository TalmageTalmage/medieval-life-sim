extends TestCase
## Hunger, Rest and health (GDD §32).

const Village := preload("res://tests/support/village.gd")


func test_hunger_and_rest_drain_while_awake() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	w.run_ticks(SimClock.TICKS_PER_HOUR)
	assert_near(p.hunger, 96.0, 0.001, "-4 an hour")
	assert_near(p.rest, 95.0, 0.001, "-5 an hour awake")
	w.run_ticks(10 * SimClock.TICKS_PER_HOUR)
	assert_true(p.is_tired() == false and p.is_hungry() == false)
	assert_near(p.speed_factor(), 1.0, 0.0001)


func test_sleep_restores_rest_and_heals() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	p.rest = 20.0
	p.health = 90.0
	p.asleep = true
	assert_near(p.speed_factor(), 0.9, 0.0001, "tired")
	w.run_ticks(2 * SimClock.TICKS_PER_HOUR)
	assert_near(p.rest, 45.0, 0.001, "+12.5 an hour asleep")
	assert_near(p.health, 94.0, 0.001, "+2 an hour asleep while fed")


func test_collapse_when_rest_runs_out() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	p.rest = 0.3
	assert_near(p.speed_factor(), 0.75, 0.0001, "exhausted")
	w.run_ticks(NeedsSystem.PERIOD_TICKS)
	assert_true(p.asleep, "collapsed asleep")


func test_starvation_kills_in_about_two_days() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	p.hunger = 0.0
	var hours := 0
	while p.alive and hours < 100:
		w.run_ticks(SimClock.TICKS_PER_HOUR)
		hours += 1
	assert_false(p.alive)
	assert_eq(p.death_cause, "starvation")
	assert_true(hours >= 49 and hours <= 51, "died after %d hours at zero Hunger" % hours)
	var hunger_at_death := p.hunger
	w.run_ticks(SimClock.TICKS_PER_HOUR)
	assert_eq(p.hunger, hunger_at_death, "the dead don't get hungrier")


func test_starving_hurts_slower_than_empty() -> void:
	var p := Pawn.new()
	p.hunger = 8.0
	NeedsSystem.update(p, 1.0)
	assert_near(p.health, 99.0, 0.001, "-1 an hour while starving")
	p.eat_meals(1.0)
	assert_near(p.hunger, 54.0, 0.001, "a meal gives +50")
