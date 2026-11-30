extends TestCase
## The NPC food theft rule (GDD §17, §37; step 9a): who steals, when, what and from where,
## who sees it, and what the witnesses think of it.

const KG := 1000
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR  # 10:00 on day 1, in daylight
	w.npc_theft = true  # on by default since the balance pass's 14e3 (D50)
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


## Empties a household of food and coin, at home and on its people.
func _strip(household: Household) -> void:
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for s in w.stations_of("barn"):
		inventories.append(s.pile)
	for inv in inventories:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.owner == household.owner_key() and (stack.item_id in ["coin", "grain", "flour", "dough", "venison_raw"]
					or HouseholdPlanner.READY_FOOD.has(stack.item_id)):
				w.destroy_items(inv, stack, stack.quantity, "test")


## Everyone but these is asleep: nobody else can see anything.
func _all_asleep_but(awake: Array) -> void:
	for pawn_id in w.people_ids():
		(w.people[pawn_id] as Pawn).asleep = not awake.has(pawn_id)


func _run(p: Pawn, actions: Array, limit: int = 4000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func _crimes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in w.events:
		if e["type"] == "crime":
			out.append(e)
	return out


func test_the_rule_needs_hunger_no_food_no_alms_and_no_coin() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	assert_false(Theft.wants_to_steal(w, edmund), "not hungry enough: Hunger %.0f" % edmund.hunger)
	edmund.hunger = 15.0
	assert_eq(Theft.why_not(w, edmund, smith), "", "no food, no alms (the lord has no grain in the town barn yet), no coin")
	assert_true(Theft.wants_to_steal(w, edmund), "at the threshold of 15")
	# Coin enough for the cheapest meal for sale: they buy instead.
	w.create_items(smith.stores, "coin", 10, smith.owner_key(), "test")
	assert_eq(Theft.why_not(w, edmund, smith), "can buy food")
	for stack: ItemStack in smith.stores.stacks.duplicate():
		if stack.item_id == "coin":
			w.destroy_items(smith.stores, stack, stack.quantity, "test")
	# Grain at home is food while the household can cook it, not when it can't.
	w.create_items(smith.stores, "grain", 2 * KG, smith.owner_key(), "test")
	assert_true(Theft.can_cook(w, smith), "the hearth is lit or has fuel")
	assert_eq(Theft.why_not(w, edmund, smith), "has food")
	var hearth := JobScripts.household_station(w, smith.id, "hearth")
	hearth.fuel_hours = 0.0
	for inv: Inventory in [smith.stores, hearth.pile]:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.item_id == "firewood":
				w.destroy_items(inv, stack, stack.quantity, "test")
	assert_false(Theft.can_cook(w, smith), "no fire and no firewood")
	assert_eq(Theft.why_not(w, edmund, smith), "", "grain it can't cook is no meal")
	assert_eq(w.ledger_problems.size(), 0)


func test_alms_come_before_theft_even_after_dawn() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	assert_eq(int(smith.plan["alms"]), 0, "the smith had food at dawn")
	_strip(smith)
	edmund.hunger = 12.0
	var barn := HouseholdPlanner.settlement_barn(w, smith.settlement)
	w.create_items(barn.pile, "grain", 20 * KG, Ownership.faction(StartingVillage.BARONY), "test")
	assert_eq(HouseholdPlanner.alms_due(w, smith), 3000, "run short since dawn: a day's grain for three, now")
	assert_eq(Theft.why_not(w, edmund, smith), "alms to ask for")
	var MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
	var offer := MarketJobs.Alms.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "someone goes to ask for them")
	assert_eq(_run(edmund, offer["actions"]), "")
	assert_eq(HouseholdPlanner.alms_due(w, smith), 0, "once a day")
	assert_eq(Theft.why_not(w, edmund, smith), "has food", "the alms grain")


func test_a_starving_smith_steals_a_days_food_unseen_and_carries_it_home() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	edmund.hunger = 14.0
	_all_asleep_but([edmund.id])
	var offer := NeedsJobs.Steal.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty(), "the rule sends him stealing")
	assert_eq(float(offer["score"]), 95.0)
	var steal: Dictionary = {}
	for a: Dictionary in offer["actions"]:
		if a["type"] == "steal":
			steal = a
	var items: Dictionary = steal["items"]
	var meals := Theft.meals_in(w, items)
	check(meals >= 1.0 and meals <= 6.0 + 1.0, "about a day's food for three: %s" % str(items))
	var victim := w.place_inventory(str(steal["place"]))
	var before := {}
	for item_id: String in items:
		before[item_id] = victim.count(item_id)
	assert_eq(_run(edmund, offer["actions"]), "")
	var key := smith.owner_key()
	for item_id: String in items:
		assert_eq(smith.stores.count(item_id, key), int(items[item_id]), "%s carried home, now the household's" % item_id)
		assert_eq(victim.count(item_id), int(before[item_id]) - int(items[item_id]), "%s gone from where it was" % item_id)
	var crimes := _crimes()
	assert_eq(crimes.size(), 1)
	assert_eq(crimes[0]["crime"], "theft")
	assert_eq(int(crimes[0]["pawn"]), edmund.id)
	assert_eq((crimes[0]["witnesses"] as Array).size(), 0, "everyone else asleep: unseen")
	assert_eq(str(crimes[0]["place"]), str(steal["place"]))
	assert_eq(int(w.stats.get("thefts", 0)), 1)
	assert_false(Theft.wants_to_steal(w, edmund), "the household has food now")
	assert_eq(w.ledger_problems.size(), 0, "stealing creates and destroys nothing")


func test_thieves_go_for_the_bigger_store_not_a_neighbours_last_meal() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	edmund.hunger = 12.0
	# The shop next door has one meal of pottage and nothing else to eat.
	var shop: Household = h["shop"]
	_strip(shop)
	w.create_items(shop.stores, "pottage", 1, shop.owner_key(), "test")
	var where := Theft.target(w, edmund, smith)
	assert_ne(str(where["place"]), "home:%d" % shop.id, "not the neighbour's last meal")
	var got := Theft.meals_in(w, where["items"])
	for household_id in w.households:
		var other: Household = w.households[household_id]
		if other != smith and other.settlement == smith.settlement:
			check(Theft.meals_in(w, Theft.wanted_from(w, edmund, smith, other.stores)) <= got + 0.001,
				"%s has no more to take than %s" % [other.name, where["place"]])
	check(got >= 2.0, "a good part of a day's food: %.1f meals" % got)


func test_a_watched_thief_waits_unless_desperate() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	edmund.hunger = 12.0
	var where := Theft.target(w, edmund, smith)
	assert_false(where.is_empty())
	var place := str(where["place"])
	# Someone of the household robbed stands beside him, awake; a stranger further off too.
	var robbed: Array[int] = Law.victims(w, w.place_inventory(place).stacks[0].owner)
	var watcher: Pawn = null
	for pawn_id in robbed:
		if (w.people[pawn_id] as Pawn).alive:
			watcher = w.people[pawn_id]
			break
	if watcher == null:
		watcher = people["shop"][0]
	_all_asleep_but([edmund.id, watcher.id])
	edmund.tile = where["tile"]
	watcher.tile = where["tile"]
	assert_false(Theft.believes_unseen(w, edmund))
	assert_eq(Theft.steal(w, edmund, place, where["items"]), "watched", "not desperate yet: he waits")
	assert_eq(_crimes().size(), 0)
	var before := OpinionSystem.opinion(w, watcher, edmund)
	edmund.hunger = 5.0
	assert_eq(Theft.steal(w, edmund, place, where["items"]), "", "desperate at 5: he steals even when watched")
	var crimes := _crimes()
	assert_false(crimes.is_empty())
	var seen := false
	for e in crimes:
		seen = seen or (e["witnesses"] as Array).has(watcher.id)
	assert_true(seen, "the watcher is recorded as a witness")
	var drop := OpinionSystem.THEFT_VICTIM if robbed.has(watcher.id) else OpinionSystem.THEFT_WITNESS
	assert_eq(OpinionSystem.opinion(w, watcher, edmund), clampi(before + drop, -100, 100), "what the witness thinks of him")


func test_the_household_seeing_its_own_thief_isnt_a_watcher() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	var family: Pawn = people["smith"][1]
	_all_asleep_but([edmund.id, family.id])
	family.tile = edmund.tile
	assert_true(Sight.sees_pawn(w, edmund, family))
	assert_true(Theft.believes_unseen(w, edmund), "his own household won't give him away")
	assert_eq(smith.id, family.household_id)


func test_a_thief_keeps_to_the_dark() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	edmund.hunger = 10.0
	w.clock.tick = 2 * SimClock.TICKS_PER_DAY + 23 * SimClock.TICKS_PER_HOUR  # a dark night
	edmund.torch_until = w.clock.tick + SimClock.TICKS_PER_HOUR
	_all_asleep_but([edmund.id])
	var offer := NeedsJobs.Steal.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	assert_eq(str((offer["actions"] as Array)[0]["type"]), "douse_torch", "puts out the torch first")
	edmund.ai_enabled = true
	w.ai.run(w, w.clock.tick)
	assert_eq(edmund.job_kind, "steal", "stealing beats sleep when starving")
	for a: Dictionary in edmund.actions:
		assert_ne(str(a["type"]), "light_torch", "no torch lit for a theft")


func test_the_threshold_is_saved() -> void:
	_village()
	var edmund: Pawn = people["smith"][0]
	edmund.theft_threshold = 22.0
	assert_eq(Pawn.from_state(edmund.get_state()).theft_threshold, 22.0)
	var old := edmund.get_state()
	old.erase("theft_threshold")
	assert_eq(Pawn.from_state(old).theft_threshold, Theft.THRESHOLD, "a save from before 9a: 15")


func test_switched_off_nobody_steals_and_the_switch_is_saved() -> void:
	_village()
	var smith: Household = h["smith"]
	var edmund: Pawn = people["smith"][0]
	_strip(smith)
	edmund.hunger = 4.0
	assert_true(Theft.wants_to_steal(w, edmund))
	w.npc_theft = false
	assert_false(Theft.wants_to_steal(w, edmund), "switched off: not even when desperate")
	assert_true(NeedsJobs.Steal.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {})).is_empty())
	assert_true(WorldState.new(2).npc_theft, "on in a new world (D50)")
	var loaded := SaveManager.from_bytes(SaveManager.to_bytes(w))
	assert_false((loaded["world"] as WorldState).npc_theft, "kept in the save")
	w.npc_theft = true
	loaded = SaveManager.from_bytes(SaveManager.to_bytes(w))
	assert_true((loaded["world"] as WorldState).npc_theft)
	var old := w.get_save_state()
	old.erase("npc_theft")
	assert_true(WorldState.from_save_state(old).npc_theft, "a save from before 9a: on, as in a new world")
