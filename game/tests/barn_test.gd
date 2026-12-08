extends SceneTree
## The success test without the player (GDD §42, PLAN step 15): burning the hamlet's barn. Each
## seed is run twice in step, alike but for one thing: at noon on --burn-day the hamlet's barn
## burns down in one of them (every tile of it burns out, and everything in it with them,
## FireSystem.burn_out). Nothing else is scripted. Over the days after, the two are compared:
##   1. local grain and bread prices spike (the hamlet's highest grain or bread price at least
##      SPIKE times the other world's);
##   2. households with coin buy from Hale Market (the hamlet's households buy more food in town
##      than in the other world), which drains their coin (those that bought food there end with
##      less coin, against their own in the other world);
##   3. households that can't pay ration, eat their seed and steal (more of each than in the
##      other world, counted for the whole barony);
##   4. the town's price rises too (Hale Market's highest grain or bread price above the other's).
## Also shown: the hamlet farm's field sown the next spring (its seed was in the barn).
##
## The verdict (D67 a): the test passes when each of the CORE checks holds on PASS_SHARE of the
## seeds run or more (12 of 16): the hamlet buys food in town, rationing rises, the hamlet's and
## the town's prices rise above the world without the fire (grain or bread), and the buyers'
## coin drains. A 1.5x spike, thefts and seed corn eaten are shown but not judged: they count
## where hunger bites (a winter burn), and the seed burning with the barn is the longer
## consequence (a smaller sowing the next spring). D67 judged the autumn burn on seeds 1-16.
##
## Usage: godot --headless --path game -s res://tests/barn_test.gd -- [options]
##   --seeds=1-4      seeds to run (a range "1-4", a list "1,3,7" or one seed; default 1-4)
##   --burn-day=N     the day the barn burns, at noon, as a day index from 0 (default 9: the 10th day,
##                    the 2nd of the first autumn, the harvest in; 10 is Harvest home, a feast day)
##   --days=N         days to run in all (default 24: through to the next harvest)
## Exit code 1 if any seed's ledger finds unexplained changes or the verdict fails.

const SPIKE := 1.5
## The checks the verdict judges (D67 a), and the share of seeds each must hold on.
const CORE := ["the hamlet buys in town", "rationing", "the hamlet's price rises", "the town's price rises", "its coin drains"]
const SHOWN := ["local prices spike", "thefts", "seed eaten"]
const PASS_SHARE := 0.75
const FOOD := ["grain", "bread", "venison_smoked", "flour"]
const HAMLET := "hamlet"
const TOWN := "hale_market"


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	var seeds := _parse_seeds(str(args.get("seeds", "1-4")))
	var burn_day := str(args.get("burn-day", "9")).to_int()
	var days := str(args.get("days", "24")).to_int()
	print("The burned-barn test: seeds %s; the hamlet's barn burns at noon on day %d; %d days in all" % [
		", ".join(seeds.map(func(s): return str(s))), burn_day + 1, days])
	var results: Array[Dictionary] = []
	var failed := false
	for seed_value in seeds:
		var r := _run_seed(seed_value, burn_day, days)
		results.append(r)
		_print_seed(r)
		failed = failed or not (r["ledger"] as Array).is_empty()
	print("")
	print("Summary: seeds passing each check, of %d" % results.size())
	var needed := ceili(PASS_SHARE * results.size())
	var short := PackedStringArray()
	print("  judged (D67 a: each on %d seeds or more)" % needed)
	for name: String in CORE:
		var passed := _print_check(results, name)
		if passed < needed:
			short.append(name)
	print("  shown, not judged")
	for name: String in SHOWN:
		_print_check(results, name)
	var all_pass := 0
	for r in results:
		var ok := true
		for name: String in CORE:
			ok = ok and bool(r["pass"][name])
		all_pass += 1 if ok else 0
	print("  every judged check on %d seeds of %d" % [all_pass, results.size()])
	print("Verdict: %s" % ("PASS" if short.is_empty() else "FAIL (short: %s)" % ", ".join(short)))
	failed = failed or not short.is_empty()
	quit(1 if failed else 0)


## Prints how many seeds pass one check, and which don't; returns how many pass.
static func _print_check(results: Array[Dictionary], name: String) -> int:
	var bad := PackedStringArray()
	for r in results:
		if not bool(r["pass"][name]):
			bad.append(str(r["seed"]))
	print("    %-26s %d%s" % [name, results.size() - bad.size(), "" if bad.is_empty() else " (not seeds %s)" % ", ".join(bad)])
	return results.size() - bad.size()


static func _world(seed_value: int) -> WorldState:
	var w := WorldState.new(seed_value)
	StartingPeople.populate(w, StartingVillage.build(w))
	return w


## The hamlet's barn: the lord's barn by its board, and the building it stands in.
static func barn_tiles(world: WorldState) -> Array[Vector2i]:
	var barn := HouseholdPlanner.settlement_barn(world, HAMLET)
	var out: Array[Vector2i] = []
	var b := world.building_at(barn.tile)
	if b == null:
		out.append(barn.tile)
		return out
	for y in range(b.rect.position.y, b.rect.end.y):
		for x in range(b.rect.position.x, b.rect.end.x):
			out.append(Vector2i(x, y))
	return out


## Burns the hamlet's barn down: every tile of it burns out, with everything in it. Returns the
## grain lost (grams).
static func burn_barn(world: WorldState) -> int:
	var barn := HouseholdPlanner.settlement_barn(world, HAMLET)
	var grain := barn.pile.count("grain")
	for tile in barn_tiles(world):
		FireSystem.burn_out(world, tile)
	world.record_event({"type": "fire", "cause": "the burned-barn test", "tile": barn.tile, "kind": "barn"})
	return grain


func _run_seed(seed_value: int, burn_day: int, days: int) -> Dictionary:
	var calm := _world(seed_value)
	var fire := _world(seed_value)
	var burn_tick := burn_day * SimClock.TICKS_PER_DAY + SimClock.hours_to_ticks(12.0)
	calm.run_ticks(burn_tick - calm.clock.tick)
	fire.run_ticks(burn_tick - fire.clock.tick)
	var at_burn := {"calm": _snapshot(calm), "fire": _snapshot(fire)}
	var lost := burn_barn(fire)
	var watch := {"calm": _watch_start(), "fire": _watch_start()}
	while calm.clock.day_index() < days:
		calm.run_ticks(calm.ticks_until_next_day())
		fire.run_ticks(fire.ticks_until_next_day())
		_watch_day(calm, watch["calm"])
		_watch_day(fire, watch["fire"])
	var at_end := {"calm": _snapshot(calm), "fire": _snapshot(fire)}
	var c: Dictionary = watch["calm"]
	var f: Dictionary = watch["fire"]
	# The hamlet's households that bought food in town after the fire, and their coin, there and in
	# the world without it.
	var buyers: Array = []
	var buyers_coin := {"calm": 0, "fire": 0}
	var fb: Dictionary = at_burn["fire"]["each"]
	var fe: Dictionary = at_end["fire"]["each"]
	for household_id in fe:
		if int(fe[household_id][1]) > int(fb[household_id][1]):
			buyers.append(household_id)
			for key in ["calm", "fire"]:
				buyers_coin[key] = int(buyers_coin[key]) + int(at_end[key]["each"][household_id][0]) - int(at_burn[key]["each"][household_id][0])
	var bought := {}
	var coin_change := {}
	var delta := {}
	for key in ["calm", "fire"]:
		var a: Dictionary = at_burn[key]
		var b: Dictionary = at_end[key]
		bought[key] = int(b["food_to_hamlet"]) - int(a["food_to_hamlet"])
		coin_change[key] = int(b["hamlet_coin"]) - int(a["hamlet_coin"])
		delta[key] = {}
		for stat in ["thefts", "seed_eaten_g", "alms"]:
			(delta[key] as Dictionary)[stat] = int(b[stat]) - int(a[stat])
	var dc: Dictionary = delta["calm"]
	var df: Dictionary = delta["fire"]
	var marks := {
		"local prices spike": float(f["hamlet_grain"]) >= SPIKE * float(c["hamlet_grain"]) or float(f["hamlet_bread"]) >= SPIKE * float(c["hamlet_bread"]),
		"the hamlet buys in town": int(bought["fire"]) > int(bought["calm"]),
		"its coin drains": not buyers.is_empty() and int(buyers_coin["fire"]) < int(buyers_coin["calm"]),
		"rationing": int(f["rationing"]) > int(c["rationing"]),
		"seed eaten": int(df["seed_eaten_g"]) > int(dc["seed_eaten_g"]),
		"thefts": int(df["thefts"]) > int(dc["thefts"]),
		"the hamlet's price rises": float(f["hamlet_grain"]) > float(c["hamlet_grain"]) or float(f["hamlet_bread"]) > float(c["hamlet_bread"]),
		"the town's price rises": float(f["town_grain"]) > float(c["town_grain"]) or float(f["town_bread"]) > float(c["town_bread"]),
	}
	var problems := fire.ledger_problems.duplicate()
	problems.append_array(calm.ledger_problems)
	return {"seed": seed_value, "lost_g": lost, "calm": c, "fire": f, "bought": bought, "coin": coin_change, "delta": delta,
		"buyers": buyers.size(), "buyers_coin": buyers_coin,
		"alive": [int(at_end["calm"]["alive"]), int(at_end["fire"]["alive"])], "pass": marks, "ledger": problems}


static func _snapshot(world: WorldState) -> Dictionary:
	var coin := 0
	var alive := 0
	var each := {}  # household id -> [coin, food meals bought in the other settlement]
	var away: Dictionary = world.stats.get("bought_away", {})
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.settlement == HAMLET:
			coin += Market.coin_held(world, h.owner_key())
			each[h.id] = [Market.coin_held(world, h.owner_key()), _meals(world, away.get(str(h.id), {}))]
	for pawn_id in world.people_ids():
		alive += 1 if (world.people[pawn_id] as Pawn).alive else 0
	var food := _meals(world, (world.stats.get("between", {}) as Dictionary).get("%s>%s" % [TOWN, HAMLET], {}))
	return {"hamlet_coin": coin, "each": each, "alive": alive, "food_to_hamlet": food, "thefts": int(world.stats.get("thefts", 0)),
		"seed_eaten_g": int(world.stats.get("seed_eaten_g", 0)), "alms": int(world.stats.get("alms", 0))}


## Meals in some food (item -> base units): ready food as it's eaten, grain as pottage.
static func _meals(world: WorldState, items: Dictionary) -> int:
	var food := 0.0
	for item_id: String in FOOD:
		var d := world.content.item(item_id)
		if d.meals > 0.0:
			food += d.meals_in(int(items.get(item_id, 0)))
	food += int(items.get("grain", 0)) / 1000.0 * HouseholdPlanner.GRAIN_MEALS_PER_KG
	return roundi(food)


static func _watch_start() -> Dictionary:
	return {"hamlet_grain": 0.0, "hamlet_bread": 0.0, "town_grain": 0.0, "town_bread": 0.0, "rationing": 0, "sown": -1}


## Each day after the fire: the highest prices so far, and the household-days rationing food.
static func _watch_day(world: WorldState, w: Dictionary) -> void:
	for pair in [["hamlet_grain", HAMLET, "grain"], ["hamlet_bread", HAMLET, "bread"], ["town_grain", TOWN, "grain"], ["town_bread", TOWN, "bread"]]:
		var price := world.market.ref_price(str(pair[1]), str(pair[2])) * world.content.item(str(pair[2])).units_per_display_unit()
		w[pair[0]] = maxf(float(w[pair[0]]), price)
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if not h.plan.is_empty() and h.plan.has("food") and str(h.plan["food"]["ration"]) != "normal":
			w["rationing"] = int(w["rationing"]) + 1
	# The hamlet farm's field as the next summer begins (sowing done).
	if int(w["sown"]) < 0 and world.clock.season() == SimClock.Season.SUMMER:
		var sown := 0
		for household_id in world.households:
			var h: Household = world.households[household_id]
			if h.role == "farmer" and h.settlement == HAMLET:
				for tile in h.field_tiles:
					sown += 1 if world.crops.has(tile) else 0
		w["sown"] = sown


func _print_seed(r: Dictionary) -> void:
	var c: Dictionary = r["calm"]
	var f: Dictionary = r["fire"]
	var dc: Dictionary = r["delta"]["calm"]
	var df: Dictionary = r["delta"]["fire"]
	print("")
	print("Seed %d: the barn burned with %.0f kg of grain in it; alive at the end %d without the fire, %d with it" % [
		r["seed"], int(r["lost_g"]) / 1000.0, int(r["alive"][0]), int(r["alive"][1])])
	print("  highest prices after (without / with the fire): hamlet grain %.2f / %.2f, bread %.2f / %.2f; town grain %.2f / %.2f, bread %.2f / %.2f" % [
		c["hamlet_grain"], f["hamlet_grain"], c["hamlet_bread"], f["hamlet_bread"], c["town_grain"], f["town_grain"], c["town_bread"], f["town_bread"]])
	print("  the hamlet's food bought in town (meals): %d / %d; the hamlet's coin changed %+d / %+d; the %d households that bought it: %+d / %+d" % [
		int(r["bought"]["calm"]), int(r["bought"]["fire"]), int(r["coin"]["calm"]), int(r["coin"]["fire"]), int(r["buyers"]),
		int(r["buyers_coin"]["calm"]), int(r["buyers_coin"]["fire"])])
	print("  household-days rationing food: %d / %d; seed corn eaten: %.1f / %.1f kg; thefts: %d / %d; alms: %d / %d; the hamlet farm's field sown the next spring: %s / %s tiles" % [
		int(c["rationing"]), int(f["rationing"]), int(dc["seed_eaten_g"]) / 1000.0, int(df["seed_eaten_g"]) / 1000.0,
		int(dc["thefts"]), int(df["thefts"]), int(dc["alms"]), int(df["alms"]),
		"-" if int(c["sown"]) < 0 else str(c["sown"]), "-" if int(f["sown"]) < 0 else str(f["sown"])])
	var marks := PackedStringArray()
	for name: String in r["pass"]:
		marks.append("%s %s" % [name, "yes" if bool(r["pass"][name]) else "NO"])
	print("  " + "; ".join(marks))
	for problem in r["ledger"]:
		print("  LEDGER: %s" % problem)


## "1-4" -> [1, 2, 3, 4]; "1,3,7" -> [1, 3, 7]; "5" -> [5].
func _parse_seeds(text: String) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(",", false):
		if part.contains("-"):
			for s in range(part.get_slice("-", 0).to_int(), part.get_slice("-", 1).to_int() + 1):
				out.append(s)
		else:
			out.append(part.to_int())
	return out
