extends SceneTree
## Balance survey: runs several seeds for N days each and prints one comparable
## summary: how many are alive along the way, who died when and why, the range of
## the staple prices, what spoiled and where the coin ended up.
##
## Usage: godot --headless --path game -s res://tests/survey.gd -- [options]
##   --seeds=1-4       seeds to run: a range "1-4", a list "1,3,7" or one seed (default 1-4)
##   --days=N          days per seed (default 60)
##   --every=N         print the alive count every N days (default 10)
##   --no-dry-loss     summer dry spells cost the wheat nothing (for comparing with and without)
##   --deaths          list every death (default: the first 6 of each seed)
##   --no-theft        NPCs never steal food (they do when starving by default since 14e3, D50)
##   --no-pots         pottage needs no pot (it does by default since 14e, D50)
##   --no-wants        households keep Phase 1's comforts, not §C3's wants (on by default since 14e2, D50)
##   --credit-opinion=N  the opinion a lender needs of a borrower (default 20 since step 13a, D64)
##   --no-labour       nobody hires (to compare with and without the labour board)
## Exit code 1 if any seed's ledger finds unexplained changes.

const STAPLES := ["grain", "bread", "firewood"]
## GDD §42's checks the survey makes, and their thresholds.
const CHECK_NAMES := ["both settle", "grain within 1.3x", "coin within 30%", "deer above 4", "forest", "never at the cap",
	"hamlet grain to town", "tools to hamlet"]
const GRAIN_RATIO := 1.3
const GRAIN_RATIO_DAYS_OUT := 3  # "about": up to 3 days of 60 outside
const COIN_DRIFT := 0.3
const DEER_ABOVE := 4
const FOREST_KEPT := 0.5  # "not cut bare": at least half the mature trees standing all along (a stump's sapling isn't one, D72)
const TOOLS := ["axe", "sickle", "knife", "flail", "pot"]
const DEATHS_SHOWN := 6

var _theft := true
var _pots := true
var _wants := true


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	var seeds := _parse_seeds(str(args.get("seeds", "1-4")))
	var days := str(args.get("days", "60")).to_int()
	var every := maxi(1, str(args.get("every", "10")).to_int())
	var all_deaths := args.has("deaths")
	_theft = not args.has("no-theft")
	_pots = not args.has("no-pots")
	_wants = not args.has("no-wants")
	Labour.enabled = not args.has("no-labour")
	if args.has("credit-opinion"):
		Credit.min_opinion = str(args["credit-opinion"]).to_int()
	if args.has("no-dry-loss"):
		for plant_id in ContentDB.shared().plants:
			(ContentDB.shared().plant(str(plant_id)) as PlantDef).dry_spell_yield_loss = 0.0

	print("Survey: seeds %s, %d days each%s%s%s, credit at opinion %d+" % [", ".join(seeds.map(func(s): return str(s))), days,
		", no dry-spell losses" if args.has("no-dry-loss") else "", ", no NPC theft" if not _theft else "",
		", pottage needs no pot" if not _pots else "", Credit.min_opinion])
	if not _wants:
		print("  households keep the comforts, not wants")
	var started := Time.get_ticks_usec()
	var results: Array[Dictionary] = []
	for seed_value in seeds:
		var r := _run_seed(seed_value, days, every)
		results.append(r)
		_print_seed(r, all_deaths)

	print("")
	print("Summary (%d days)" % days)
	# The winter marks go last: their width grows with the number of winters run.
	print("  seed  alive  first death  hamlet grain  town grain  town bread  alms  thefts  loans  lent  hires  wages  ledger    ready each winter")
	var failed := false
	for r in results:
		var first: String = "-" if (r["deaths"] as Array).is_empty() else "day %d" % int(r["deaths"][0]["day"])
		print("  %4d  %2d/%2d  %-11s  %-12s  %-10s  %-10s  %4d  %6s  %5d  %4d  %5d  %5d  %-8s  %s" % [r["seed"], r["alive"], r["people"], first,
			_range_text(r["prices"], "hamlet", "grain"), _range_text(r["prices"], "hale_market", "grain"),
			_range_text(r["prices"], "hale_market", "bread"), r["alms"], "%d/%d" % [r["thefts_seen"], r["thefts"]], r["loans"], r["lent_f"],
			r["hires"], r["wages_f"],
			"clean" if (r["ledger"] as Array).is_empty() else "PROBLEMS",
			" ".join(r["winter_marks"])])
		if not (r["ledger"] as Array).is_empty():
			failed = true
	var all_hires: Array = []
	var fuel_short := {}
	var cold := [0, 0]
	for r in results:
		cold = [int(cold[0]) + int(r["cold"][0]), int(cold[1]) + int(r["cold"][1])]
		all_hires.append_array(r["hire_rows"] as Array)
		for label: String in r["fuel_short"]:
			var mine: Array = r["fuel_short"][label]
			var tally: Array = fuel_short.get(label, [0, 0])
			fuel_short[label] = [int(tally[0]) + int(mine[0]), int(tally[1]) + int(mine[1])]
	if not all_hires.is_empty():
		print("  hires over all seeds:")
		for line in _hires_text(all_hires):
			print("    " + line)
	print("  " + _fuel_short_text(fuel_short))
	var passes := {}
	for r in results:
		var marks: Dictionary = r["check"]["pass"]
		for name: String in marks:
			var row: Array = passes.get(name, [0, PackedStringArray()])
			if bool(marks[name]):
				row[0] = int(row[0]) + 1
			else:
				(row[1] as PackedStringArray).append(str(r["seed"]))
			passes[name] = row
	var pass_parts := PackedStringArray()
	for name: String in CHECK_NAMES:
		if passes.has(name):
			var row: Array = passes[name]
			pass_parts.append("%s %d of %d%s" % [name, int(row[0]), results.size(),
				"" if (row[1] as PackedStringArray).is_empty() else " (not seeds %s)" % ", ".join(row[1])])
	print("  GDD §42: " + "; ".join(pass_parts))
	print("  winter days rationing fuel: %d of %d household-days" % [int(cold[0]), int(cold[1])])
	var alive_total := 0
	for r in results:
		alive_total += int(r["alive"])
	print("  mean alive %.1f of %d. %.0f s in all." % [float(alive_total) / maxf(1.0, results.size()),
		int(results[0]["people"]) if not results.is_empty() else 0, (Time.get_ticks_usec() - started) / 1000000.0])
	quit(1 if failed else 0)


## One seed's run, gathered into a dictionary for printing.
func _run_seed(seed_value: int, days: int, every: int) -> Dictionary:
	var world := WorldState.new(seed_value)
	# The switches first: the households make their first plan as the world is made.
	world.npc_theft = _theft
	world.pots_needed = _pots
	world.wants = _wants
	StartingPeople.populate(world, StartingVillage.build(world))
	var t0 := Time.get_ticks_usec()
	var alive_by_day := PackedInt32Array()
	var deaths: Array[Dictionary] = []
	var known_dead := {}
	var prices := {}  # "settlement|item" -> [min, max] per display unit
	var winters := PackedStringArray()  # the planner's check at the start of each winter
	var winter_marks := PackedStringArray()  # households ready, each winter
	var fuel_short := {}  # household -> [winters short of fuel, winters checked]
	var hires: Array[Dictionary] = []  # each day's hires, as they stood at the day's end
	var cold := [0, 0]  # household-days in winter rationing fuel (the hearth let go out between meals), of all
	# GDD §42's stability and trade checks.
	var coin_start := _coin_by_settlement(world)
	var trees_start := _mature_trees(world)
	var check := {"trees_low": trees_start, "deer_low": world.herd("deer").size(), "ratio_out": 0, "ratio_max": 1.0,
		"at_cap": {}}
	for d in days:
		var winter_day := world.clock.season() == SimClock.Season.WINTER
		world.run_ticks(world.ticks_until_next_day())
		if winter_day:
			for household_id in world.households:
				var h: Household = world.households[household_id]
				if not h.plan.is_empty() and h.plan.has("fuel") and _living(world, h):
					cold[1] = int(cold[1]) + 1
					if bool(h.plan["fuel"]["ration"]):
						cold[0] = int(cold[0]) + 1
		var hire_ids := world.hires.keys()
		hire_ids.sort()
		for hire_id in hire_ids:
			var hire: Dictionary = world.hires[hire_id]
			if int(hire["day"]) == d:
				var worker: Pawn = world.people.get(int(hire["worker"]))
				hires.append({"task": str(hire["task"]), "employer": _label(world.households.get(int(hire["employer"]))),
					"worker": _label(world.households.get(worker.household_id) if worker != null else null),
					"wage_f": int(hire["wage_f"]), "worked": bool(hire["worked"]), "paid": bool(hire["paid"])})
		check["trees_low"] = mini(int(check["trees_low"]), _mature_trees(world))
		check["deer_low"] = mini(int(check["deer_low"]), world.herd("deer").size())
		var grain_prices: Array[float] = []
		for settlement in world.market.settlements():
			grain_prices.append(world.market.ref_price(str(settlement), "grain"))
			for item_id in STAPLES:
				var cap := world.content.item(item_id).base_price_per_unit() * Market.MAX_MULT
				if world.market.ref_price(str(settlement), item_id) >= cap - 0.000001:
					var k := "%s %s" % [settlement, item_id]
					(check["at_cap"] as Dictionary)[k] = int((check["at_cap"] as Dictionary).get(k, 0)) + 1
		if grain_prices.size() == 2:
			var ratio := maxf(grain_prices[0], grain_prices[1]) / maxf(minf(grain_prices[0], grain_prices[1]), 0.000001)
			check["ratio_max"] = maxf(float(check["ratio_max"]), ratio)
			if ratio > GRAIN_RATIO + 0.000001:
				check["ratio_out"] = int(check["ratio_out"]) + 1
		var alive := 0
		for pawn_id in world.people_ids():
			var p: Pawn = world.people[pawn_id]
			if p.alive:
				alive += 1
			elif not known_dead.has(pawn_id):
				known_dead[pawn_id] = true
				var h: Household = world.households.get(p.household_id)
				deaths.append({"day": d + 1, "name": p.full_name(), "cause": p.death_cause,
					"role": h.role if h != null else "?", "settlement": h.settlement if h != null else "?"})
		if world.clock.season() == SimClock.Season.WINTER and world.clock.day_of_season() == 1:
			var rows := HouseholdPlanner.winter_readiness(world)
			winters.append("year %d: %s" % [world.clock.year(), HouseholdPlanner.winter_readiness_text(rows)])
			var ready := 0
			for row in rows:
				if int(row["seed_g"]) >= int(row["seed_need_g"]) and float(row["fuel"]) >= float(row["fuel_need"]):
					ready += 1
				var label := "%s (%s)" % [row["name"], row["role"]] if str(row["name"]) != "" else str(row["role"])
				var tally: Array = fuel_short.get(label, [0, 0])
				fuel_short[label] = [int(tally[0]) + (1 if float(row["fuel"]) < float(row["fuel_need"]) else 0), int(tally[1]) + 1]
			winter_marks.append("%d/%d" % [ready, rows.size()])
		if (d + 1) % every == 0 or d == days - 1:
			alive_by_day.append(alive)
		for settlement in world.market.settlements():
			for item_id in STAPLES:
				var key := "%s|%s" % [settlement, item_id]
				var price := world.market.ref_price(str(settlement), item_id) * world.content.item(item_id).units_per_display_unit()
				var span: Array = prices.get(key, [price, price])
				prices[key] = [minf(float(span[0]), price), maxf(float(span[1]), price)]

	var all_days := []
	for entry in world.ledger.history:
		all_days.append(entry["flows"])
	var coin := []
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if _living(world, h):
			coin.append([h.name if h.name != "" else h.role, Market.coin_held(world, h.owner_key())])
	coin.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and str(a[0]) < str(b[0])))
	var alive_now := 0
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).alive:
			alive_now += 1
	return {"seed": seed_value, "days": days, "every": every, "people": world.people.size(), "alive": alive_now,
		"alive_by_day": alive_by_day, "deaths": deaths, "winters": winters, "winter_marks": winter_marks, "prices": prices, "coin": coin,
		"spoiled": _spoiled_text(world, all_days), "ledger": world.ledger_problems.duplicate(),
		"made": _made(all_days, {"leather": "recipe:tan_hide", "shoes": "recipe:make_shoes", "pack": "recipe:make_pack", "bark": "recipe:fell_tree",
			"flax_fibre": "recipe:scutch_flax", "linen": "recipe:weave_linen", "tunic": "recipe:sew_tunic", "hood": "recipe:sew_hoods",
			"pot": "recipe:fire_pots"}),
		"pots_broken": _flow(all_days, "pot|%s|broken" % Ledger.DESTROYED),
		"thefts": int(world.stats.get("thefts", 0)), "thefts_seen": int(world.stats.get("thefts_seen", 0)),
		"alms": int(world.stats.get("alms", 0)), "reported": _reported_thefts(world),
		"loans": world.loans.size(), "lent_f": int(world.stats.get("lent_f", 0)), "repaid_f": int(world.stats.get("repaid_f", 0)),
		"overdue_f": _overdue_f(world), "hires": int(world.stats.get("hires", 0)), "wages_f": int(world.stats.get("wages_f", 0)),
		"hires_by_task": world.stats.get("hires_by_task", {}),
		"wages_owed_f": int(world.stats.get("wages_owed_f", 0)),
		"hire_rows": hires, "fuel_short": fuel_short, "cold": cold,
		"check": _checks(world, check, coin_start, trees_start, days),
		"evenings": int(world.stats.get("evenings", 0)), "friends": _friends(world),
		"feast_meals": int(world.stats.get("feast_meals", 0)), "feast_grain_g": int(world.stats.get("feast_grain_g", 0)),
		"sales": world.stats.get("counter_sales", {}),
		"seconds": (Time.get_ticks_usec() - t0) / 1000000.0}


func _print_seed(r: Dictionary, all_deaths: bool) -> void:
	print("")
	print("Seed %d: %d of %d alive after %d days (%.0f s)" % [r["seed"], r["alive"], r["people"], r["days"], r["seconds"]])
	var marks := PackedStringArray()
	var by_day: PackedInt32Array = r["alive_by_day"]
	for i in by_day.size():
		var day := mini((i + 1) * int(r["every"]), int(r["days"]))
		marks.append("d%d %d" % [day, by_day[i]])
	print("  alive: " + "  ".join(marks))
	var deaths: Array = r["deaths"]
	var shown := deaths.size() if all_deaths else mini(DEATHS_SHOWN, deaths.size())
	for i in shown:
		var e: Dictionary = deaths[i]
		print("  died day %d: %s (%s, %s), %s" % [e["day"], e["name"], e["role"], e["settlement"], e["cause"]])
	if shown < deaths.size():
		print("  ... and %d more (--deaths lists them all)" % (deaths.size() - shown))
	var price_parts := PackedStringArray()
	var keys: Array = (r["prices"] as Dictionary).keys()
	keys.sort()
	for key in keys:
		var parts := str(key).split("|")
		price_parts.append("%s %s %s" % [parts[0], parts[1], _range_text(r["prices"], parts[0], parts[1])])
	print("  prices: " + ", ".join(price_parts))
	for line in r["winters"]:
		print("  winter " + str(line))
	print("  winter days rationing fuel: %d of %d household-days" % [int(r["cold"][0]), int(r["cold"][1])])
	for line in (r["check"]["lines"] as PackedStringArray):
		print("  " + line)
	print("  spoiled: " + ("nothing" if str(r["spoiled"]) == "" else str(r["spoiled"])))
	print("  alms given %d times; food thefts %d (%d seen, %d reported)" % [r["alms"], r["thefts"], r["thefts_seen"], r["reported"]])
	print("  credit: %d loans, %df lent, %df repaid, %df overdue at the end" % [r["loans"], r["lent_f"], r["repaid_f"], r["overdue_f"]])
	print("  evenings: %d spent together; household heads at +%d or more of a neighbouring head at the end: %d of %d" % [
		r["evenings"], Credit.min_opinion, int(r["friends"][0]), int(r["friends"][1])])
	print("  feasts: %d bowls served at the manor, %.0f kg of grain bought for them on the eves" % [r["feast_meals"], r["feast_grain_g"] / 1000.0])
	print("  labour: %d hires %s, %df paid in wages, %df owed unpaid" % [r["hires"], str(r["hires_by_task"]), r["wages_f"], r["wages_owed_f"]])
	for line in _hires_text(r["hire_rows"] as Array):
		print("    " + line)
	var made: Dictionary = r["made"]
	print("  leather: %d tanned, %d pairs of shoes and %d packs made, %.0f kg of bark stripped" % [int(made.get("leather", 0)),
		int(made.get("shoes", 0)), int(made.get("pack", 0)), int(made.get("bark", 0)) / 1000.0])
	print("  linen: %.1f kg of flax fibre scutched, %d bolts woven, %d tunics and %d hoods sewn" % [int(made.get("flax_fibre", 0)) / 1000.0,
		int(made.get("linen", 0)), int(made.get("tunic", 0)), int(made.get("hood", 0))])
	print("  pots: %d fired, %d broken" % [int(made.get("pot", 0)), int(r["pots_broken"])])
	print("  " + _sales_text(r["sales"]))
	var coin_parts := PackedStringArray()
	var coin: Array = r["coin"]
	for i in mini(5, coin.size()):
		coin_parts.append("%s %d" % [coin[i][0], coin[i][1]])
	print("  most coin: " + ", ".join(coin_parts))
	var least := PackedStringArray()
	for i in range(coin.size() - 1, maxi(coin.size() - 5, -1), -1):
		least.append("%s %d" % [coin[i][0], coin[i][1]])
	print("  least coin: " + ", ".join(least))
	for problem in r["ledger"]:
		print("  LEDGER: %s" % problem)


## What the counters sold and the inn served (Shops.count_sale): the tools, the clothes, the
## repairs and the inn's meals, where the comforts or wants spend.
const SALES_SHOWN := {"tools": ["axe", "sickle", "knife", "flail", "pot"], "clothes": ["tunic", "hood", "shoes", "cloak", "pack"]}


static func _sales_text(sales: Dictionary) -> String:
	var parts := PackedStringArray()
	for group: String in SALES_SHOWN:
		var bits := PackedStringArray()
		for item_id: String in SALES_SHOWN[group]:
			if int(sales.get(item_id, 0)) > 0:
				bits.append("%d %s" % [int(sales[item_id]), item_id])
		parts.append("%s %s" % [group, ", ".join(bits) if not bits.is_empty() else "none"])
	return "counters: %s; %d repairs, %d tools taken back unmended; %d inn meals" % ["; ".join(parts), int(sales.get("repair", 0)),
		int(sales.get("repair_taken_back", 0)), int(sales.get("inn_meal", 0))]


## The forest's mature trees (saplings, a felled tree's coppice among them, aren't counted).
static func _mature_trees(world: WorldState) -> int:
	var n := 0
	for tile: Vector2i in world.trees:
		if str(world.trees[tile]["stage"]) == "mature":
			n += 1
	return n


## Each settlement's households' coin.
static func _coin_by_settlement(world: WorldState) -> Dictionary:
	var out := {}
	for household_id in world.households:
		var h: Household = world.households[household_id]
		out[h.settlement] = int(out.get(h.settlement, 0)) + Market.coin_held(world, h.owner_key())
	return out


## GDD §42's stability and trade checks over a run: {"lines": what to print, "pass": name -> bool}.
## The settlements' coin is their households' (the lord's own is apart).
static func _checks(world: WorldState, check: Dictionary, coin_start: Dictionary, trees_start: int, days: int) -> Dictionary:
	var lines := PackedStringArray()
	var marks := {}
	var alive_by := {}
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		var h: Household = world.households.get(p.household_id)
		if h != null and p.alive:
			alive_by[h.settlement] = int(alive_by.get(h.settlement, 0)) + 1
	var coin_end := _coin_by_settlement(world)
	var settlements := coin_start.keys()
	settlements.sort()
	var coin_parts := PackedStringArray()
	var coin_ok := true
	var settled := true
	for settlement: String in settlements:
		var a := int(coin_start[settlement])
		var b := int(coin_end.get(settlement, 0))
		var drift := float(b - a) / maxf(a, 1.0)
		coin_ok = coin_ok and absf(drift) <= COIN_DRIFT
		settled = settled and int(alive_by.get(settlement, 0)) > 0
		coin_parts.append("%s %d → %df (%+.0f%%), %d alive" % [settlement, a, b, drift * 100.0, int(alive_by.get(settlement, 0))])
	marks["both settle"] = settled
	marks["coin within 30%"] = coin_ok
	lines.append("§42 settlements: " + "; ".join(coin_parts))
	marks["grain within 1.3x"] = int(check["ratio_out"]) <= GRAIN_RATIO_DAYS_OUT
	marks["deer above 4"] = int(check["deer_low"]) > DEER_ABOVE
	marks["forest"] = int(check["trees_low"]) >= trees_start * FOREST_KEPT
	var cap_parts := PackedStringArray()
	var at_cap: Dictionary = check["at_cap"]
	var cap_keys := at_cap.keys()
	cap_keys.sort()
	for k: String in cap_keys:
		cap_parts.append("%s %d" % [k, int(at_cap[k])])
	marks["never at the cap"] = at_cap.is_empty()
	lines.append("§42 prices: grain on the two boards beyond 1.3x of each other on %d of %d days (widest %.2fx); days at the 4x cap: %s" % [
		int(check["ratio_out"]), days, float(check["ratio_max"]), ", ".join(cap_parts) if not cap_parts.is_empty() else "none"])
	lines.append("§42 nature: deer at least %d; mature trees at least %d of %d (%.0f%%)" % [int(check["deer_low"]), int(check["trees_low"]),
		trees_start, 100.0 * int(check["trees_low"]) / maxf(trees_start, 1.0)])
	var between: Dictionary = world.stats.get("between", {})
	var to_town: Dictionary = between.get("hamlet>hale_market", {})
	var to_hamlet: Dictionary = between.get("hale_market>hamlet", {})
	var tools := 0
	for item_id: String in TOOLS:
		tools += int(to_hamlet.get(item_id, 0))
	marks["hamlet grain to town"] = int(to_town.get("grain", 0)) > 0
	marks["tools to hamlet"] = tools > 0  # salt is left out until Phase 4 (D61)
	lines.append("§42 trade: the town bought %s at the hamlet; the hamlet bought %s in town" % [_between_text(world, to_town),
		_between_text(world, to_hamlet)])
	return {"lines": lines, "pass": marks}


## "120.0 kg grain, 3 axe" for goods bought across the settlements.
static func _between_text(world: WorldState, items: Dictionary) -> String:
	var ids := items.keys()
	ids.sort()
	var parts := PackedStringArray()
	for item_id: String in ids:
		parts.append("%s %s" % [world.content.item(item_id).format_quantity(int(items[item_id])), item_id])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


static func _living(world: WorldState, h: Household) -> bool:
	for pawn_id in h.member_ids:
		if (world.people[pawn_id] as Pawn).alive:
			return true
	return false


## [heads at Credit.min_opinion or more of another head in their settlement, pairs] among the
## living households' heads (each way counted).
static func _friends(world: WorldState) -> Array:
	var heads: Array[Pawn] = []
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		var head := Market.head(world, h.owner_key())
		if head != null and head.alive:
			heads.append(head)
	var good := 0
	var pairs := 0
	for a in heads:
		for b in heads:
			if a == b or (world.households[a.household_id] as Household).settlement != (world.households[b.household_id] as Household).settlement:
				continue
			pairs += 1
			if OpinionSystem.opinion(world, a, b) >= Credit.min_opinion:
				good += 1
	return [good, pairs]


## A household's name for the survey's tables: "Bond (farmer)", or its role.
static func _label(h: Household) -> String:
	if h == null:
		return "?"
	return "%s (%s)" % [h.name, h.role] if h.name != "" else h.role


## The hires, by employer and by worker: who took on hands (for which tasks, and the wages they
## paid) and whose people worked for others (and what they earned), with the days never started
## and the days worked but not paid by the day's end.
static func _hires_text(rows: Array) -> PackedStringArray:
	var by_employer := {}
	var by_worker := {}
	var idle := 0
	var unpaid := 0
	for row: Dictionary in rows:
		var e: Dictionary = by_employer.get(row["employer"], {"n": 0, "f": 0, "tasks": {}})
		e["n"] = int(e["n"]) + 1
		(e["tasks"] as Dictionary)[row["task"]] = int((e["tasks"] as Dictionary).get(row["task"], 0)) + 1
		var wk: Dictionary = by_worker.get(row["worker"], {"n": 0, "f": 0, "tasks": {}})
		wk["n"] = int(wk["n"]) + 1
		(wk["tasks"] as Dictionary)[row["task"]] = int((wk["tasks"] as Dictionary).get(row["task"], 0)) + 1
		if bool(row["paid"]) and bool(row["worked"]):
			e["f"] = int(e["f"]) + int(row["wage_f"])
			wk["f"] = int(wk["f"]) + int(row["wage_f"])
		if not bool(row["worked"]):
			idle += 1
		elif not bool(row["paid"]):
			unpaid += 1
		by_employer[row["employer"]] = e
		by_worker[row["worker"]] = wk
	var wages := {}  # task -> the day's wages
	for row: Dictionary in rows:
		var list: Array = wages.get(row["task"], [])
		list.append(int(row["wage_f"]))
		wages[row["task"]] = list
	var tasks := wages.keys()
	tasks.sort()
	var spans := PackedStringArray()
	for task: String in tasks:
		var list: Array = wages[task]
		list.sort()
		spans.append("%s %d-%df (median %d)" % [task, int(list[0]), int(list[-1]), int(list[list.size() / 2])])
	return PackedStringArray(["took on hands: " + _tally_text(by_employer), "worked for others: " + _tally_text(by_worker),
		"a day's wage: " + (", ".join(spans) if not spans.is_empty() else "none"),
		"%d hired days never started, %d worked but unpaid at the day's end" % [idle, unpaid]])


## "Bond (farmer) 5 (farm 4, haul 1) 21f, ..." most hires first.
static func _tally_text(tally: Dictionary) -> String:
	var labels := tally.keys()
	labels.sort_custom(func(a: String, b: String) -> bool:
		return int(tally[a]["n"]) > int(tally[b]["n"]) or (int(tally[a]["n"]) == int(tally[b]["n"]) and a < b))
	var parts := PackedStringArray()
	for label: String in labels:
		var t: Dictionary = tally[label]
		var tasks := PackedStringArray()
		var names := (t["tasks"] as Dictionary).keys()
		names.sort()
		for task: String in names:
			tasks.append("%s %d" % [task, int(t["tasks"][task])])
		parts.append("%s %d (%s) %df" % [label, int(t["n"]), ", ".join(tasks), int(t["f"])])
	return ", ".join(parts) if not parts.is_empty() else "none"


## Winter fuel (GDD §42) over every winter checked: the share in, and who was short how often.
static func _fuel_short_text(tally: Dictionary) -> String:
	var short := 0
	var total := 0
	var labels := tally.keys()
	labels.sort_custom(func(a: String, b: String) -> bool:
		return int(tally[a][0]) > int(tally[b][0]) or (int(tally[a][0]) == int(tally[b][0]) and a < b))
	var parts := PackedStringArray()
	for label: String in labels:
		short += int(tally[label][0])
		total += int(tally[label][1])
		if int(tally[label][0]) > 0:
			parts.append("%s %d of %d" % [label, int(tally[label][0]), int(tally[label][1])])
	if total == 0:
		return "winter fuel: no winter checked"
	return "winter fuel in for %d of %d household-winters (%.0f%%); short: %s" % [total - short, total,
		100.0 * (total - short) / total, ", ".join(parts) if not parts.is_empty() else "none"]


## Coin owed on loans past their due day.
static func _overdue_f(world: WorldState) -> int:
	var day := world.clock.day_index()
	var total := 0
	for loan_id in world.loans:
		var loan: Dictionary = world.loans[loan_id]
		if day > int(loan["due_day"]):
			total += int(loan["amount_f"]) - int(loan["repaid_f"])
	return total


## Food thefts reported to the lord's officers (a theft that robbed two owners counts once).
static func _reported_thefts(world: WorldState) -> int:
	var by_deed := {}
	for crime_id in world.crimes:
		var c: Dictionary = world.crimes[crime_id]
		if c.has("goods") and not (c["reported"] as Dictionary).is_empty():
			by_deed["%d|%d" % [int(c["pawn"]), int(c["tick"])]] = true
	return by_deed.size()


## "1.06-3.80" for a staple's lowest and highest reference price over the run.
func _range_text(prices: Dictionary, settlement: String, item_id: String) -> String:
	var span: Array = prices.get("%s|%s" % [settlement, item_id], [])
	if span.is_empty():
		return "-"
	return "%.2f-%.2f" % [float(span[0]), float(span[1])]


## "1-4" -> [1, 2, 3, 4]; "1,3,7" -> [1, 3, 7]; "5" -> [5].
func _parse_seeds(text: String) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(",", false):
		if part.contains("-"):
			var a := part.get_slice("-", 0).to_int()
			var b := part.get_slice("-", 1).to_int()
			for s in range(a, b + 1):
				out.append(s)
		else:
			out.append(part.to_int())
	return out


## "1.5 kg grain, 3 bread" for the spoilage in some days' ledger flows.
## What some recipes made over the run ({item: units}), from the ledger's flows.
## The total of one ledger flow ("item|kind|cause") over the days.
static func _flow(days: Array, key: String) -> int:
	var total := 0
	for flows in days:
		total += int((flows as Dictionary).get(key, 0))
	return total


static func _made(days: Array, made_by: Dictionary) -> Dictionary:
	var out := {}
	for flows in days:
		for item_id: String in made_by:
			var key := "%s|%s|%s" % [item_id, Ledger.CREATED, made_by[item_id]]
			out[item_id] = int(out.get(item_id, 0)) + int((flows as Dictionary).get(key, 0))
	return out


static func _spoiled_text(world: WorldState, days: Array) -> String:
	var totals := {}
	for flows in days:
		for key in flows:
			var parts := str(key).split("|")
			if parts[1] == Ledger.DESTROYED and parts[2] == SpoilageSystem.CAUSE:
				totals[parts[0]] = int(totals.get(parts[0], 0)) + int(flows[key])
	var ids := totals.keys()
	ids.sort()
	var out := PackedStringArray()
	for item_id in ids:
		var d := world.content.item(str(item_id))
		out.append("%s %s" % [d.format_quantity(int(totals[item_id])), d.display_name.to_lower()])
	return ", ".join(out)
