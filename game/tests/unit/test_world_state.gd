extends TestCase

const CountingSystem := preload("res://tests/support/counting_system.gd")
const TileChurnSystem := preload("res://tests/support/tile_churn_system.gd")


func _churn_world(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	world.add_system(TileChurnSystem.new(), SimClock.TICKS_PER_HOUR)
	return world


func test_hourly_system_runs_24_times_a_day() -> void:
	var world := WorldState.new(1)
	var hourly := CountingSystem.new()
	world.add_system(hourly, SimClock.TICKS_PER_HOUR)
	world.run_ticks(SimClock.TICKS_PER_DAY)
	assert_eq(hourly.ticks.size(), 24)
	assert_eq(hourly.ticks[0], 6000, "first run at the starting tick (06:00)")


func test_daily_system_runs_at_its_offset() -> void:
	var world := WorldState.new(1)
	var at_dawn := CountingSystem.new()
	world.add_system(at_dawn, SimClock.TICKS_PER_DAY, 5 * SimClock.TICKS_PER_HOUR)
	world.run_ticks(2 * SimClock.TICKS_PER_DAY)
	assert_eq(at_dawn.ticks.size(), 2)
	for t in at_dawn.ticks:
		assert_eq(t % SimClock.TICKS_PER_DAY, 5 * SimClock.TICKS_PER_HOUR, "runs at 05:00")


class OrderSystem extends SimSystem:
	var label: String
	var journal: Array

	func _init(system_label: String, shared_journal: Array) -> void:
		label = system_label
		journal = shared_journal

	func run(_world: WorldState, _tick: int) -> void:
		journal.append(label)


func test_systems_run_in_registration_order() -> void:
	var world := WorldState.new(1)
	var journal := []
	world.add_system(OrderSystem.new("b", journal), 1)
	world.add_system(OrderSystem.new("a", journal), 1)
	world.add_system(OrderSystem.new("c", journal), 2)
	world.run_ticks(2)
	assert_eq(journal, ["b", "a", "c", "b", "a"])
	assert_eq(world.clock.tick, 6002)


func test_midnight_records_a_hash_and_signals() -> void:
	var world := WorldState.new(1)
	var ended := []
	world.day_ended.connect(func(day, day_hash): ended.append([day, day_hash]))
	world.run_ticks(world.ticks_until_next_day() - 1)
	assert_eq(world.daily_hashes.size(), 0)
	world.step()
	assert_eq(world.daily_hashes.size(), 1)
	assert_eq(ended.size(), 1)
	assert_eq(ended[0][0], 0)
	assert_eq(world.clock.time_string(), "00:00")


func test_same_seed_gives_identical_daily_hashes() -> void:
	var a := _churn_world(21)
	var b := _churn_world(21)
	a.run_ticks(2 * SimClock.TICKS_PER_DAY)
	b.run_ticks(2 * SimClock.TICKS_PER_DAY)
	assert_eq(a.daily_hashes.size(), 2)
	assert_eq(a.daily_hashes, b.daily_hashes)
	assert_true(a.map.modified_tile_count() > 0, "the churn system really changed tiles")


func test_different_seed_gives_different_hashes() -> void:
	var a := _churn_world(21)
	var b := _churn_world(22)
	a.run_ticks(SimClock.TICKS_PER_DAY)
	b.run_ticks(SimClock.TICKS_PER_DAY)
	assert_ne(a.daily_hashes[0], b.daily_hashes[0])


func test_hash_tracks_tile_changes() -> void:
	var world := WorldState.new(4)
	var tile := Vector2i(200, 120)
	var original := world.map.get_terrain(tile)
	var before := world.compute_hash()
	world.map.set_terrain(tile, (original + 1) % Terrain.COUNT)
	assert_ne(world.compute_hash(), before)
	world.map.set_terrain(tile, original)
	assert_eq(world.compute_hash(), before)


func test_ledger_problems_are_caught_at_midnight() -> void:
	var world := WorldState.new(1)
	world.ledger.created("grain", 10, "test")
	world.ledger.add_counter(func(): return {"grain": 9})
	world.run_ticks(world.ticks_until_next_day())
	assert_eq(world.ledger_problems.size(), 1, str(world.ledger_problems))
	assert_true(world.ledger_problems[0].contains("-1 unexplained"), str(world.ledger_problems))
