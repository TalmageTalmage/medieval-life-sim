extends TestCase


func test_dictionary_insertion_order_does_not_matter() -> void:
	var a := {"grain": 10, "bread": 4, Vector2i(1, 2): [1, 2]}
	var b := {}
	b[Vector2i(1, 2)] = [1, 2]
	b["bread"] = 4
	b["grain"] = 10
	assert_eq(StateHash.hex(a), StateHash.hex(b))


func test_types_are_distinguished() -> void:
	assert_ne(StateHash.hex(1), StateHash.hex(1.0))
	assert_ne(StateHash.hex(1), StateHash.hex("1"))
	assert_ne(StateHash.hex(["ab", "c"]), StateHash.hex(["a", "bc"]))


func test_nested_change_is_detected() -> void:
	var a := {"map": {Vector2i(0, 0): {5: 3}}, "tick": 100}
	var b := {"map": {Vector2i(0, 0): {5: 4}}, "tick": 100}
	assert_ne(StateHash.hex(a), StateHash.hex(b))


func test_hash_is_hex_sha256() -> void:
	var h := StateHash.hex({})
	assert_eq(h.length(), 64)
	assert_eq(StateHash.short(h).length(), 12)
