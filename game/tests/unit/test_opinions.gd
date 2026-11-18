extends TestCase
## Opinions between people (GDD §7, §35).

const Village := preload("res://tests/support/village.gd")


func test_starting_opinions_come_from_the_relationship() -> void:
	var w := Village.build()
	var alice := Village.pawn(w, 1)
	assert_eq(OpinionSystem.opinion(w, alice, Village.pawn(w, 2)), 40, "family")
	assert_eq(OpinionSystem.opinion(w, alice, Village.pawn(w, 4)), 30, "the lodger: same household")
	assert_eq(OpinionSystem.opinion(w, alice, Village.pawn(w, 5)), 10, "neighbor in the hamlet")
	assert_eq(OpinionSystem.opinion(w, alice, Village.pawn(w, 6)), 0, "someone from the town")
	assert_eq(OpinionSystem.opinion(w, alice, Village.pawn(w, 7)), 0, "a stranger")


func test_theft_can_end_trading() -> void:
	var w := Village.build()
	var dena := Village.pawn(w, 5)
	var alice := Village.pawn(w, 1)
	assert_eq(OpinionSystem.change(w, dena, alice, OpinionSystem.THEFT_VICTIM), -30)
	assert_true(OpinionSystem.will_trade(w, dena, alice))
	OpinionSystem.change(w, dena, alice, -10)
	assert_false(OpinionSystem.will_trade(w, dena, alice), "no trading at -40 or lower")
	assert_eq(OpinionSystem.opinion(w, alice, dena), 10, "opinions are one-way")


func test_fair_trades_give_at_most_20() -> void:
	var w := Village.build()
	var alice := Village.pawn(w, 1)
	var edda := Village.pawn(w, 6)
	for i in 25:
		OpinionSystem.record_fair_trade(w, alice, edda)
	assert_eq(OpinionSystem.opinion(w, alice, edda), 20)
	assert_eq(OpinionSystem.opinion(w, edda, alice), 20)
	OpinionSystem.change(w, alice, edda, OpinionSystem.HELP)
	assert_eq(OpinionSystem.opinion(w, alice, edda), 25, "help still counts")


func test_opinions_drift_back_a_point_a_day() -> void:
	var w := Village.build()
	var alice := Village.pawn(w, 1)
	var dena := Village.pawn(w, 5)
	OpinionSystem.change(w, alice, dena, 3)
	OpinionSystem.change(w, dena, alice, -2)
	w.run_ticks(w.ticks_until_next_day() + 1)  # the daily systems run on the first tick of a day
	assert_eq(OpinionSystem.opinion(w, alice, dena), 12)
	assert_eq(OpinionSystem.opinion(w, dena, alice), 9)
	w.run_ticks(3 * SimClock.TICKS_PER_DAY)
	assert_eq(OpinionSystem.opinion(w, alice, dena), 10)
	assert_eq(alice.opinion_deltas.size(), 0, "back at the start, nothing stored")


func test_opinion_shifts_prices_by_up_to_5_percent() -> void:
	var w := Village.build()
	var alice := Village.pawn(w, 1)
	var edda := Village.pawn(w, 6)
	assert_near(OpinionSystem.price_factor(w, edda, alice), 1.0, 0.0001)
	OpinionSystem.change(w, edda, alice, 150)
	assert_eq(OpinionSystem.opinion(w, edda, alice), 100, "clamped")
	assert_near(OpinionSystem.price_factor(w, edda, alice), 0.95, 0.0001)
	OpinionSystem.change(w, edda, alice, -250)
	assert_near(OpinionSystem.price_factor(w, edda, alice), 1.05, 0.0001)
