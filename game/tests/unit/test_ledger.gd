extends TestCase


func test_balanced_world_has_no_problems() -> void:
	var ledger := Ledger.new()
	ledger.created("grain", 100, "worldgen")
	ledger.consumed("grain", 30, "eat")
	ledger.destroyed("grain", 10, "fire")
	assert_eq(ledger.expected("grain"), 60)
	# Two holders: transfers between them never touch the ledger, only the totals matter.
	ledger.add_counter(func(): return {"grain": 45})
	ledger.add_counter(func(): return {"grain": 15})
	assert_eq(ledger.verify().size(), 0)


func test_unexplained_change_is_reported() -> void:
	var ledger := Ledger.new()
	ledger.created("coin", 120, "worldgen")
	ledger.add_counter(func(): return {"coin": 121, "bread": 2})
	var problems := ledger.verify()
	assert_eq(problems.size(), 2, str(problems))
	assert_true(problems[1].contains("+1 unexplained"), str(problems))
	assert_true(problems[0].begins_with("bread"), str(problems))


func test_close_day_keeps_history_and_resets_today() -> void:
	var ledger := Ledger.new()
	ledger.created("bread", 8, "recipe:bake_bread")
	ledger.created("bread", 8, "recipe:bake_bread")
	var summary := ledger.close_day(0)
	assert_eq(summary["flows"]["bread|created|recipe:bake_bread"], 16)
	assert_eq(ledger.today.size(), 0)
	assert_eq(ledger.history.size(), 1)
	assert_eq(ledger.expected("bread"), 16)
