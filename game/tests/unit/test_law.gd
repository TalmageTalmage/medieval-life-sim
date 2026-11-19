extends TestCase
## Crimes, witnesses and reports (GDD §35, §37; step 9b): what witnesses think of a thief, and
## their reports to the lord's officers when they meet them.

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR  # 10:00 on day 1
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


## Everyone but these is asleep.
func _all_asleep_but(awake: Array) -> void:
	for pawn_id in w.people_ids():
		(w.people[pawn_id] as Pawn).asleep = not awake.has(pawn_id)


## An open spot in the hamlet, by its board.
func _square() -> Vector2i:
	return w.market.board_tile(w, "hamlet") + Vector2i(0, 3)


func _reeve() -> Pawn:
	return people["reeve"][0]


## A theft of the bakers' bread by the hamlet farmer, seen by the hunter: [thief, witness, record].
func _a_seen_theft() -> Array:
	var thief: Pawn = people["h_farmer"][0]
	var witness: Pawn = people["hunter"][0]
	_all_asleep_but([thief.id, witness.id])
	thief.tile = _square()
	witness.tile = thief.tile + Vector2i(2, 0)
	var bakers: Household = h["h_baker"]
	var rec := w.record_crime(thief, "theft", bakers.owner_key(), {"goods": {"bread": 2}})
	return [thief, witness, rec]


func _law() -> Law:
	return Law.new()


func test_a_witness_thinks_worse_of_the_thief_at_once() -> void:
	_village()
	var seen := _a_seen_theft()
	var thief: Pawn = seen[0]
	var witness: Pawn = seen[1]
	var rec: Dictionary = seen[2]
	assert_eq(rec["witnesses"], [witness.id])
	assert_eq(rec["reporters"], [witness.id])
	assert_eq(str(rec["victim"]), (h["h_baker"] as Household).owner_key())
	assert_eq(OpinionSystem.opinion(w, witness, thief), OpinionSystem.NEIGHBOR + OpinionSystem.THEFT_WITNESS, "-15")
	var baker: Pawn = people["h_baker"][0]
	assert_eq(OpinionSystem.opinion(w, baker, thief), OpinionSystem.NEIGHBOR, "the bakers don't know yet")
	assert_true((rec["reported"] as Dictionary).is_empty())
	assert_eq(w.unreported, [int(rec["id"])])
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), 0, "nothing until it's reported")


func test_the_witness_reports_on_meeting_the_reeve() -> void:
	_village()
	var seen := _a_seen_theft()
	var thief: Pawn = seen[0]
	var witness: Pawn = seen[1]
	var rec: Dictionary = seen[2]
	var reeve := _reeve()
	reeve.asleep = false
	reeve.tile = witness.tile + Vector2i(0, 6)
	_law().run(w, w.clock.tick)
	assert_true((rec["reported"] as Dictionary).is_empty(), "6 tiles off: they haven't met")
	reeve.tile = witness.tile + Vector2i(0, 3)
	_law().run(w, w.clock.tick)
	var rep: Dictionary = rec["reported"]
	assert_eq(int(rep.get("by", 0)), witness.id)
	assert_eq(int(rep.get("to", 0)), reeve.id)
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), -10, "theft: -10 with the Barony")
	for baker: Pawn in people["h_baker"]:
		assert_eq(OpinionSystem.opinion(w, baker, thief), OpinionSystem.NEIGHBOR + OpinionSystem.THEFT_VICTIM,
			"the robbed learn who did it: -40")
	assert_eq(OpinionSystem.opinion(w, witness, thief), OpinionSystem.NEIGHBOR + OpinionSystem.THEFT_WITNESS,
		"the witness only once")
	assert_eq(w.unreported.size(), 0)
	assert_eq(int(w.stats.get("reports", 0)), 1)
	_law().run(w, w.clock.tick)
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), -10, "reported once")
	var reports := 0
	for e in w.events:
		if e["type"] == "report":
			reports += 1
	assert_eq(reports, 1)


func test_meeting_needs_both_awake_and_nothing_between() -> void:
	_village()
	var seen := _a_seen_theft()
	var witness: Pawn = seen[1]
	var rec: Dictionary = seen[2]
	var reeve := _reeve()
	reeve.tile = witness.tile + Vector2i(0, 2)
	reeve.asleep = true
	_law().run(w, w.clock.tick)
	assert_true((rec["reported"] as Dictionary).is_empty(), "the reeve asleep")
	reeve.asleep = false
	witness.asleep = true
	_law().run(w, w.clock.tick)
	assert_true((rec["reported"] as Dictionary).is_empty(), "the witness asleep")
	witness.asleep = false
	var home: Household = h["reeve"]
	var cottage := w.building_at(home.home_tile)
	reeve.tile = cottage.door_inside
	witness.tile = cottage.door_outside + (cottage.door_outside - cottage.door_inside)  # 2 tiles off, outdoors
	check(w.space_at(witness.tile) != w.space_at(reeve.tile), "one in, one out")
	_law().run(w, w.clock.tick)
	assert_true((rec["reported"] as Dictionary).is_empty(), "a wall between them")
	witness.tile = home.home_tile
	_law().run(w, w.clock.tick)
	assert_false((rec["reported"] as Dictionary).is_empty(), "in the reeve's house")


func test_an_officer_who_sees_it_knows_at_once() -> void:
	_village()
	var thief: Pawn = people["h_farmer"][0]
	var reeve := _reeve()
	_all_asleep_but([thief.id, reeve.id])
	thief.tile = _square()
	reeve.tile = thief.tile + Vector2i(1, 0)
	var rec := w.record_crime(thief, "theft", (h["h_baker"] as Household).owner_key(), {"goods": {"bread": 2}})
	assert_eq(int((rec["reported"] as Dictionary).get("to", 0)), reeve.id)
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), -10)
	assert_eq(w.unreported.size(), 0)


func test_the_thiefs_own_household_never_reports() -> void:
	_village()
	var thief: Pawn = people["t_farm_a"][0]
	var family: Pawn = people["t_farm_a"][1]
	_all_asleep_but([thief.id, family.id])
	family.tile = thief.tile
	var rec := w.record_crime(thief, "theft", (h["inn"] as Household).owner_key(), {"goods": {"pottage": 1}})
	assert_eq(rec["witnesses"], [family.id], "seen")
	assert_eq((rec["reporters"] as Array).size(), 0, "but not by anyone who'd tell")
	assert_eq(Law.report_state(w, rec), "seen only by the household")
	assert_eq(w.unreported.size(), 0)
	assert_eq(int(family.opinion_deltas.get(thief.id, 0)), 0, "the household thinks no worse of them")


func test_poaching_reported_costs_15_and_the_lord_learns() -> void:
	_village()
	var thief: Pawn = people["h_farmer"][0]
	var witness: Pawn = people["hunter"][0]
	_all_asleep_but([thief.id, witness.id])
	thief.tile = _square()
	witness.tile = thief.tile + Vector2i(1, 0)
	var rec := w.record_crime(thief, "poaching", "lords_forest")
	assert_eq(str(rec["victim"]), Ownership.faction(StartingVillage.BARONY), "the lord's deer")
	var lord: Pawn = w.people[(w.factions[StartingVillage.BARONY] as Faction).leader_id]
	var steward: Pawn = null
	for p: Pawn in people["manor"]:
		if p.rank == "officer":
			steward = p
	assert_true(steward != null)
	steward.asleep = false
	steward.tile = witness.tile + Vector2i(0, 2)
	_law().run(w, w.clock.tick)
	assert_eq(int((rec["reported"] as Dictionary).get("to", 0)), steward.id, "the steward hears it too")
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), -15, "poaching: -15")
	assert_eq(int(lord.opinion_deltas.get(thief.id, 0)), OpinionSystem.THEFT_VICTIM, "the lord learns who took his deer")


func test_arson_is_reported_but_isnt_theft() -> void:
	_village()
	var seen := _a_seen_theft()
	var thief: Pawn = seen[0]
	var witness: Pawn = seen[1]
	var before := OpinionSystem.opinion(w, witness, thief)
	var rec := w.record_crime(thief, "arson", (h["h_baker"] as Household).owner_key())
	assert_eq(OpinionSystem.opinion(w, witness, thief), before, "no theft opinion for arson")
	var reeve := _reeve()
	reeve.asleep = false
	reeve.tile = witness.tile
	_law().run(w, w.clock.tick)
	assert_false((rec["reported"] as Dictionary).is_empty())
	assert_eq(Reputation.value(thief, StartingVillage.BARONY), -20, "the theft -10 and the arson -10")


func test_crimes_and_their_reports_survive_a_save() -> void:
	_village()
	var seen := _a_seen_theft()
	var rec: Dictionary = seen[2]
	var loaded := SaveManager.from_bytes(SaveManager.to_bytes(w))
	assert_eq(loaded["error"], "")
	assert_eq((loaded["warnings"] as PackedStringArray).size(), 0)
	var copy: WorldState = loaded["world"]
	assert_eq(copy.compute_hash(), w.compute_hash())
	assert_eq(copy.unreported, [int(rec["id"])], "worked out again on loading")
	assert_eq((copy.crimes[int(rec["id"])] as Dictionary)["reporters"], rec["reporters"])
	assert_true(SaveManager.to_bytes(copy) == SaveManager.to_bytes(w), "re-saved bytes are identical")
