extends TestCase
## Feast days (D64, step 13b; GDD §33): Midsummer and Harvest home, no trade work, and the lord
## feeding the village at the manor: grain bought on the eve with his coin beyond his coffer
## target, cooked as pottage on the morning, a bowl for whoever comes from 11:00 to 15:00.

const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")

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


func _at(day: int, hour: float) -> void:
	w.clock.tick = day * SimClock.TICKS_PER_DAY + SimClock.hours_to_ticks(hour)


func test_the_feast_days() -> void:
	assert_eq(Feasts.feast_on(6), "Midsummer", "the 3rd day of summer")
	assert_eq(Feasts.feast_on(10), "Harvest home", "the 3rd day of autumn")
	assert_eq(Feasts.feast_on(6 + SimClock.DAYS_PER_YEAR), "Midsummer", "every year")
	assert_eq(Feasts.feast_on(7), "")
	_village()
	_at(6, 9.0)
	assert_true(Feasts.is_feast_day(w))
	for kind in ["farmer", "baker", "smith", "hunter", "hired", "stall"]:
		assert_true(Feasts.rests(w, kind), "no %s work on a feast day" % kind)
	for kind in ["cook", "water", "eat", "carter", "shop", "collect", "woodward"]:
		assert_false(Feasts.rests(w, kind), "%s goes on (the woodward's fuel is a need, D66)" % kind)
	_at(7, 9.0)
	assert_false(Feasts.rests(w, "farmer"), "back to work the day after")


func test_the_eve_buys_the_feasts_grain_with_the_lords_coin() -> void:
	_village()
	var manor: Household = h["manor"]
	var lord := Ownership.faction(manor.faction_id)
	w.create_items(manor.stores, "coin", 100, lord, "test")  # well beyond his coffer target
	_at(5, 5.0)
	assert_true(Feasts.is_eve(w))
	manor.plan = HouseholdPlanner.plan_household(w, manor)
	var lord_coin := Market.coin_held(w, lord)
	var manor_coin := Market.coin_held(w, manor.owner_key())
	Feasts.plan_eve(w, manor)
	var bid := {}
	for o: Dictionary in manor.plan["orders"]["buy"]:
		if o.get("feast", false):
			bid = o
	assert_false(bid.is_empty(), "a bid for the feast's grain")
	var lot := w.content.item("grain").bulk_lot
	assert_eq(int(bid["qty"]), ceili(Feasts.meals_wanted(w) / Feasts.MEALS_PER_KG * 1000.0 / lot) * lot, "a meal for everyone, in whole lots")
	var cost := ceili(int(bid["qty"]) * float(bid["price"]))
	assert_eq(Market.coin_held(w, lord), lord_coin - cost, "paid from the lord's coin")
	assert_eq(Market.coin_held(w, manor.owner_key()), manor_coin + cost, "handed to the steward's household")
	_at(4, 5.0)
	manor.plan = HouseholdPlanner.plan_household(w, manor)
	var before: int = (manor.plan["orders"]["buy"] as Array).size()
	Feasts.plan_eve(w, manor)
	assert_eq((manor.plan["orders"]["buy"] as Array).size(), before, "not on other days")


func test_no_hires_on_a_feast_day() -> void:
	_village()
	_at(6, 5.0)
	HouseholdPlanner.plan_all(w)
	var today := 0
	for hire: Dictionary in w.hires.values():
		if int(hire["day"]) == 6:
			today += 1
	assert_eq(today, 0, "nobody works for hire on a feast day")


func test_the_manor_cooks_for_everyone_on_the_morning() -> void:
	_village()
	var manor: Household = h["manor"]
	var cook: Pawn = null
	for p: Pawn in people["manor"]:
		if p.age_years(0) >= AIContext.ADULT_AGE:
			cook = p
	cook.tile = manor.home_tile
	w.create_items(manor.stores, "grain", 30000, manor.owner_key(), "test")
	w.create_items(manor.stores, "water", 20, manor.owner_key(), "test")
	for s in w.stations_of("hearth"):
		if s.household_id == manor.id:
			s.fuel_hours = 8.0
	_at(6, 7.0)
	manor.plan = HouseholdPlanner.plan_household(w, manor)
	var offer := HouseholdJobs.Cook.new().offer(AIContext.new(w, cook, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "cooking for the feast")
	var work: Dictionary = offer["actions"][1]
	assert_eq(int(work["count"]), HouseholdJobs.Cook.FEAST_BATCHES, "a few batches at a time")
	_at(6, 12.0)
	offer = HouseholdJobs.Cook.new().offer(AIContext.new(w, cook, w.clock.tick, {}, {}))
	check(offer.is_empty() or int(offer["actions"][1]["count"]) < HouseholdJobs.Cook.FEAST_BATCHES, "not once the serving starts")


func test_a_bowl_at_the_manor() -> void:
	_village()
	var manor: Household = h["manor"]
	var baker: Pawn = people["h_baker"][0]  # from the hamlet
	var home := (h["h_baker"] as Household).home_tile
	w.create_items(manor.stores, "pottage", 10, manor.owner_key(), "test")
	_at(6, 9.0)
	baker.hunger = 60.0
	baker.tile = home
	var eat := NeedsJobs.Eat.new()
	var offer := eat.offer(AIContext.new(w, baker, w.clock.tick, {}, {}))
	var to_feast := false
	for a: Dictionary in offer.get("actions", []):
		to_feast = to_feast or a["type"] == "feast"
	assert_false(to_feast, "not before 11:00")
	_at(6, 11.5)
	offer = eat.offer(AIContext.new(w, baker, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "to the manor for a bowl")
	assert_eq(str(offer["actions"][1]["type"]), "feast")
	baker.actions = offer["actions"]
	for i in 30000:
		w.step()
		if baker.actions.is_empty():
			break
	assert_eq(baker.last_failure, "")
	assert_eq(Feasts.pottage_left(w, manor), 9, "a bowl from the lord's pottage")
	check(baker.hunger > 60.0, "fed: %.0f" % baker.hunger)
	check(w.near(baker.tile, home), "and home again")
	_at(6, 13.5)
	baker.hunger = 60.0
	baker.tile = home
	offer = eat.offer(AIContext.new(w, baker, w.clock.tick, {}, {}))
	to_feast = false
	for a: Dictionary in offer.get("actions", []):
		to_feast = to_feast or a["type"] == "feast"
	assert_false(to_feast, "too late to set out from the hamlet")
	assert_eq(w.ledger_problems.size(), 0)
