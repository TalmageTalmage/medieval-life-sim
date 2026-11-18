extends TestCase
## Items in the world and the conservation ledger.

const Village := preload("res://tests/support/village.gd")


func test_creating_and_using_items_balances_the_ledger() -> void:
	var w := Village.build()
	var farm: Household = w.households[1]
	var alice := Village.pawn(w, 1)
	var grain := w.create_items(farm.stores, "grain", 90000, farm.owner_key(), "worldgen")[0]
	w.create_items(alice.inventory, "bread", 4, Ownership.person(alice.id), "worldgen")
	assert_eq(w.ledger.expected("grain"), 90000)
	w.consume_items(farm.stores, grain, 1000, "recipe:cook_pottage")
	w.destroy_items(farm.stores, grain, 500, "spoilage")
	assert_eq(w.ledger.expected("grain"), 88500)
	assert_eq(farm.stores.count("grain"), 88500)
	# Moving goods is not a ledger event.
	assert_eq(w.move_items(farm.stores, alice.inventory, "grain", 3000), 3000)
	assert_eq(alice.inventory.count("grain", farm.owner_key()), 3000, "still the household's grain")
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))
	w.run_ticks(w.ticks_until_next_day())
	assert_eq(w.ledger_problems.size(), 0, str(w.ledger_problems))


func test_items_appearing_outside_the_ledger_are_caught() -> void:
	var w := Village.build()
	var farm: Household = w.households[1]
	farm.stores.add(ItemStack.new(999, "grain", 1000, farm.owner_key()))  # sneaked in
	w.run_ticks(w.ticks_until_next_day())
	assert_eq(w.ledger_problems.size(), 1)


func test_using_the_whole_stack_removes_it() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	var bread := w.create_items(p.inventory, "bread", 2, Ownership.person(p.id), "test")[0]
	w.consume_items(p.inventory, bread, 2, "eat")
	assert_eq(p.inventory.stacks.size(), 0)


func test_people_are_visited_in_id_order_and_part_of_the_hash() -> void:
	var w := Village.build()
	assert_eq(w.people_ids(), [1, 2, 3, 4, 5, 6, 7])
	var before := w.compute_hash()
	Village.pawn(w, 3).hunger -= 1.0
	assert_ne(w.compute_hash(), before)


func test_twin_villages_hash_identically() -> void:
	var a := Village.build(5)
	var b := Village.build(5)
	for w in [a, b]:
		var farm: Household = w.households[1]
		w.create_items(farm.stores, "grain", 5000, farm.owner_key(), "worldgen")
		w.create_items(farm.stores, "sickle", 2, farm.owner_key(), "worldgen")
		w.move_items(farm.stores, Village.pawn(w, 2).inventory, "grain", 1200)
		w.run_ticks(2 * SimClock.TICKS_PER_DAY)
	assert_eq(a.daily_hashes, b.daily_hashes)
