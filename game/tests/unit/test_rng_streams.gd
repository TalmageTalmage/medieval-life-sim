extends TestCase


func _draw(rng: RandomNumberGenerator, count: int) -> Array:
	var out := []
	for i in count:
		out.append(rng.randi())
	return out


func test_same_seed_same_sequence() -> void:
	var a := RngStreams.new(42)
	var b := RngStreams.new(42)
	assert_eq(_draw(a.stream("weather"), 10), _draw(b.stream("weather"), 10))


func test_different_seeds_differ() -> void:
	var a := RngStreams.new(42)
	var b := RngStreams.new(43)
	assert_ne(_draw(a.stream("weather"), 10), _draw(b.stream("weather"), 10))


func test_streams_do_not_disturb_each_other() -> void:
	var a := RngStreams.new(7)
	var b := RngStreams.new(7)
	var first := _draw(a.stream("fire"), 5)
	_draw(b.stream("weather"), 100)  # another system draws a lot in world b only
	var second := _draw(b.stream("fire"), 5)
	assert_eq(second, first)


func test_different_names_differ() -> void:
	var streams := RngStreams.new(7)
	assert_ne(_draw(streams.stream("fire"), 5), _draw(streams.stream("weather"), 5))


func test_state_round_trip() -> void:
	var a := RngStreams.new(99)
	_draw(a.stream("deer"), 17)
	var saved := a.get_state()
	var expected := _draw(a.stream("deer"), 10)
	var b := RngStreams.new(99)
	b.set_state(saved)
	assert_eq(_draw(b.stream("deer"), 10), expected)


func test_derived_seed_is_stable() -> void:
	assert_eq(RngStreams.derive_seed(1, "world_plan"), RngStreams.derive_seed(1, "world_plan"))
	assert_ne(RngStreams.derive_seed(1, "world_plan"), RngStreams.derive_seed(2, "world_plan"))
