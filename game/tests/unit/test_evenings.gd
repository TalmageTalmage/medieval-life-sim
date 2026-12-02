extends TestCase
## Evenings (D64, step 13a; GDD §33, §35): after supper and the day's work, adults with nothing
## else to do spend the evening at the settlement's gathering place, and an evening together
## raises each one's opinion of the others, up to +15 above where it started.

const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


func _at(hour: float) -> void:
	w.clock.tick = w.clock.day_index() * SimClock.TICKS_PER_DAY + SimClock.hours_to_ticks(hour)


func _offer(p: Pawn) -> Dictionary:
	return HouseholdJobs.Evening.new().offer(AIContext.new(w, p, w.clock.tick, {}, {}))


## Runs the people's queues until all are done.
func _run(ps: Array[Pawn], limit: int = 20000) -> void:
	for i in limit:
		w.step()
		var busy := false
		for p in ps:
			busy = busy or not p.actions.is_empty()
		if not busy:
			return


func test_an_evening_after_the_days_work() -> void:
	_village()
	var baker: Pawn = people["h_baker"][0]
	var spot := w.market.board_tile(w, "hamlet")
	_at(15.0)
	assert_true(_offer(baker).is_empty(), "not in the work day")
	_at(19.25)
	var offer := _offer(baker)
	assert_false(offer.is_empty(), "after supper and work")
	var actions: Array = offer["actions"]
	assert_eq(actions[0]["to"], spot, "to the hamlet's cross")
	assert_eq(str(actions[1]["type"]), "gather")
	assert_eq(actions[2]["to"], (h["h_baker"] as Household).home_tile, "and home again")
	_at(19.75)
	assert_true(_offer(baker).is_empty(), "too late to set out")
	_at(19.25)
	var child: Pawn = null
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		if p.age_years(w.clock.day_index()) < AIContext.ADULT_AGE:
			child = p
	assert_true(child != null and _offer(child).is_empty(), "not the children")
	(h["h_baker"] as Household).plan["food"]["ration"] = "minimal"
	assert_true(_offer(baker).is_empty(), "not while the household eats once a day")


func test_an_evening_together_raises_opinions() -> void:
	_village()
	var baker: Pawn = people["h_baker"][0]
	var cutter: Pawn = people["woodward"][0]
	var base := OpinionSystem.base_opinion(w, baker, cutter)
	assert_eq(base, OpinionSystem.NEIGHBOR, "neighbours")
	var before_bc := OpinionSystem.opinion(w, baker, cutter)  # a fair trade at the first dawn may have raised it
	var before_cb := OpinionSystem.opinion(w, cutter, baker)
	_at(19.25)
	baker.actions = _offer(baker)["actions"]
	cutter.actions = _offer(cutter)["actions"]
	_run([baker, cutter])
	assert_eq(baker.last_failure, "")
	assert_eq(cutter.last_failure, "")
	assert_eq(OpinionSystem.opinion(w, baker, cutter), before_bc + OpinionSystem.EVENING, "the baker thinks better of the woodward")
	assert_eq(OpinionSystem.opinion(w, cutter, baker), before_cb + OpinionSystem.EVENING, "and he of her")
	check(w.near(baker.tile, (h["h_baker"] as Household).home_tile), "home for bed")
	# Up to +15 above where it started, no further.
	OpinionSystem.change(w, baker, cutter, OpinionSystem.EVENING_CAP - OpinionSystem.EVENING + 1 - (OpinionSystem.opinion(w, baker, cutter) - base))
	w.clock.tick += SimClock.TICKS_PER_DAY
	_at(19.25)
	baker.actions = _offer(baker)["actions"]
	cutter.actions = _offer(cutter)["actions"]
	_run([baker, cutter])
	assert_eq(OpinionSystem.opinion(w, baker, cutter) - base, OpinionSystem.EVENING_CAP, "at most +15 above where it started")


func test_alone_at_the_cross_changes_nothing() -> void:
	_village()
	var baker: Pawn = people["h_baker"][0]
	var cutter: Pawn = people["woodward"][0]
	var before := OpinionSystem.opinion(w, baker, cutter)
	_at(19.25)
	baker.actions = _offer(baker)["actions"]
	_run([baker])
	assert_eq(baker.last_failure, "")
	assert_eq(OpinionSystem.opinion(w, baker, cutter), before, "the woodward stayed at home")


func test_credit_asks_twenty_again() -> void:
	assert_eq(Credit.MIN_OPINION, 20, "§C3's +20, now that evenings raise opinions (D64)")
