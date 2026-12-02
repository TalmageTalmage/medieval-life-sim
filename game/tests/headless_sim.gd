extends SceneTree
## Headless simulation runner (GDD dev tools): simulates N days from a seed,
## prints each day's state hash, optionally writes CSV stats, and fails if a
## rule is broken.
##
## Usage: Godot_console.exe --headless --path game -s res://tests/headless_sim.gd -- [options]
##   --seed=N     world seed (default 1)
##   --days=N     days to simulate (default 3)
##   --twin       also run a second world from the same seed and compare daily hashes
##   --churn      add a test system that changes random tiles every in-game hour
##   --empty      skip the starting village (households, stations, trees, stores)
##   --csv=path   write one row of stats per day
##   --no-theft   NPCs never steal food (they do when starving by default since 14e3, D50)
##   --no-pots    pottage needs no pot (it does by default since 14e, D50)
##   --no-wants   households keep Phase 1's comforts, not §C3's wants (on by default since 14e2, D50)
##   --credit-opinion=N  the opinion a lender needs of a borrower (default 20 since step 13a, D64)
##   --no-labour  nobody hires (to compare with and without the labour board)
##   --reload     save the world to a file and load it back halfway through every day, then go on
##                with the loaded world (with --twin, the twin runs on unsaved: a saving check)
## Exit code 1 if the ledger finds unexplained changes, the twin worlds diverge or a reload
## doesn't give back the same state.

const TileChurnSystem := preload("res://tests/support/tile_churn_system.gd")

## The --reload save file: one per run (seed and process), removed at the end, so runs side
## by side don't load each other's worlds.
var _reload_path := ""
var _theft := true
var _pots := true
var _wants := true


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	var seed_value := str(args.get("seed", "1")).to_int()
	var days := str(args.get("days", "3")).to_int()
	var twin := args.has("twin")
	var churn := args.has("churn")
	var empty := args.has("empty")
	var csv_path := str(args.get("csv", ""))
	var reload := args.has("reload")
	_theft = not args.has("no-theft")
	_pots = not args.has("no-pots")
	_wants = not args.has("no-wants")
	Labour.enabled = not args.has("no-labour")
	if args.has("credit-opinion"):
		Credit.min_opinion = str(args["credit-opinion"]).to_int()
	_reload_path = "user://headless_reload-%d-%d%s" % [seed_value, OS.get_process_id(), SaveManager.EXTENSION]

	var worlds: Array[WorldState] = [_make_world(seed_value, churn, empty)]
	if twin:
		worlds.append(_make_world(seed_value, churn, empty))
	print("Headless sim: seed %d, %d days%s%s%s" % [seed_value, days, ", twin check" if twin else "",
		", tile churn" if churn else "", ", saved and reloaded every day" if reload else ""])

	var failures := PackedStringArray()
	var deaths := PackedStringArray()
	var dead := {}
	var alms := {}  # household role -> grams given
	var fire_starts := {}  # cause -> count
	var burned_buildings := PackedStringArray()
	var winters := PackedStringArray()
	var rows := PackedStringArray(["day,date,end_tick,hash,sim_ms,ticks_per_sec,modified_tiles,chunks_generated,ledger_problems"])
	var started := Time.get_ticks_usec()
	for d in days:
		var ticks := worlds[0].ticks_until_next_day()
		var t0 := Time.get_ticks_usec()
		var reload_note := ""
		if reload:
			worlds[0].run_ticks(ticks / 2)
			var reloaded := _reload(worlds[0], churn, failures)
			reload_note = "  " + str(reloaded["note"])
			worlds[0] = reloaded["world"]
			worlds[0].run_ticks(ticks - ticks / 2)
		else:
			worlds[0].run_ticks(ticks)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var world := worlds[0]
		var day := world.clock.day_index() - 1
		var day_hash := world.daily_hashes[world.daily_hashes.size() - 1]
		var note := ""
		if twin:
			worlds[1].run_ticks(ticks)
			var other_hash := worlds[1].daily_hashes[worlds[1].daily_hashes.size() - 1]
			if other_hash != day_hash:
				failures.append("%s: twin worlds diverged (%s vs %s)" % [SimClock.date_string_for_day(day), day_hash, other_hash])
				note = "  TWIN MISMATCH"
			else:
				note = "  twin ok"
		var per_sec := ticks / maxf(ms / 1000.0, 0.000001)
		print("  %-24s hash %s  %7.1f ms  (%.0f ticks/s)%s%s" % [SimClock.date_string_for_day(day), StateHash.short(day_hash), ms, per_sec,
			note, reload_note])
		if not world.people.is_empty():
			print("      " + _village_line(world))
			if world.clock.season() == SimClock.Season.WINTER and world.clock.day_of_season() == 1:
				var ready := "Winter readiness, year %d: %s" % [world.clock.year(),
					HouseholdPlanner.winter_readiness_text(HouseholdPlanner.winter_readiness(world))]
				winters.append(ready)
				print("      " + ready)
			for e in world.events:
				if int(e["tick"]) < day * SimClock.TICKS_PER_DAY:
					continue
				if e["type"] == "fire":
					fire_starts[e["cause"]] = int(fire_starts.get(e["cause"], 0)) + 1
					print("      FIRE: %s at %s (%s)" % [e["cause"], e["tile"], e["kind"]])
				elif e["type"] == "burned":
					var b: Building = world.buildings[int(e["building"])]
					var owner: Household = world.households.get(b.household_id)
					burned_buildings.append("day %d the %s%s" % [day + 1, b.def_id, (" of the " + owner.name + "s") if owner != null else ""])
				if e["type"] == "alms" and int(e["tick"]) >= (day * SimClock.TICKS_PER_DAY):
					var role := (world.households[int(e["household"])] as Household).role
					alms[role] = int(alms.get(role, 0)) + int(e["grain_g"])
			for pawn_id in world.people_ids():
				var p: Pawn = world.people[pawn_id]
				if not p.alive and not dead.has(pawn_id):
					dead[pawn_id] = true
					var h: Household = world.households.get(p.household_id)
					deaths.append("day %d %s (%s, %s, household coin %d)" % [day + 1, p.full_name(), h.role if h != null else "-",
						p.death_cause, Market.coin_held(world, h.owner_key()) if h != null else 0])
		rows.append("%d,\"%s\",%d,%s,%.2f,%.0f,%d,%d,%d" % [day + 1, SimClock.date_string_for_day(day), world.clock.tick, day_hash, ms,
			per_sec, world.map.modified_tile_count(), world.map.generated_count(), world.ledger_problems.size()])

	for problem in worlds[0].ledger_problems:
		failures.append("ledger: %s" % problem)
	if not worlds[0].people.is_empty():
		print("Jobs taken: %s" % _top(worlds[0].ai.job_counts, 30))
		print("Jobs that failed: %s" % _top(worlds[0].ai.failure_counts, 12))
		var all_days := []
		for entry in worlds[0].ledger.history:
			all_days.append(entry["flows"])
		var spoiled := _spoiled_text(worlds[0], all_days)
		print("Spoiled in all: %s" % ("nothing" if spoiled == "" else spoiled))
		print("Crimes: %s" % _crimes_text(worlds[0]))
		print("Credit: %s" % _credit_text(worlds[0]))
		print("Labour: %d hires (%s), %df paid in wages, %df owed for wages unpaid" % [int(worlds[0].stats.get("hires", 0)),
			_top(worlds[0].stats.get("hires_by_task", {}), 3), int(worlds[0].stats.get("wages_f", 0)), int(worlds[0].stats.get("wages_owed_f", 0))])
		print("Deer: %s" % _deer_summary(worlds[0]))
		print("Died: %s" % ("nobody" if deaths.is_empty() else "; ".join(deaths)))
		var given := PackedStringArray()
		for role in alms:
			given.append("%s %.0f kg" % [role, int(alms[role]) / 1000.0])
		print("Alms of the lord's grain: %s" % ("none" if given.is_empty() else ", ".join(given)))
		print("Dark: %d rounds of work begun in the dark, %d torches lit" % [int(worlds[0].stats.get("dark_work_rounds", 0)),
			int(worlds[0].stats.get("torches_lit", 0))])
		print("Fire: %s" % _fire_summary(worlds[0], fire_starts, burned_buildings))
		for line in winters:
			print(line)

	if csv_path != "":
		var file := FileAccess.open(csv_path, FileAccess.WRITE)
		if file == null:
			failures.append("could not write CSV to %s (error %d)" % [csv_path, FileAccess.get_open_error()])
		else:
			file.store_string("\n".join(rows) + "\n")
			file.close()
			print("CSV written: %s" % csv_path)

	if reload:
		DirAccess.remove_absolute(_reload_path)
		DirAccess.remove_absolute(_reload_path + SaveManager.TEMP_SUFFIX)
	var seconds := (Time.get_ticks_usec() - started) / 1000000.0
	if failures.is_empty():
		print("PASS: %d days in %.1f s. Ledger clean%s." % [days, seconds, ", twin hashes identical" if twin else ""])
		quit(0)
	else:
		for failure in failures:
			print("FAIL: %s" % failure)
		quit(1)


## Saves the world to a file and loads it back: {"world": the loaded world (or the same one if
## loading failed), "note": the save's size and time}. A loaded world must hash the same, save
## to the same bytes and load without warnings. With --churn the loaded world gets the churn
## system back before its state goes in.
func _reload(world: WorldState, churn: bool, failures: PackedStringArray) -> Dictionary:
	var when := "%s %s" % [world.clock.date_string(), world.clock.time_string()]
	var t0 := Time.get_ticks_usec()
	var error := SaveManager.save_world(world, _reload_path)
	var save_ms := (Time.get_ticks_usec() - t0) / 1000.0
	if error != OK:
		failures.append("%s: saving failed (error %d)" % [when, error])
		return {"world": world, "note": "SAVE FAILED"}
	var size_kb := FileAccess.get_file_as_bytes(_reload_path).size() / 1024.0
	t0 = Time.get_ticks_usec()
	var result := SaveManager.load_world(_reload_path, _add_churn if churn else Callable())
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	if result["world"] == null:
		failures.append("%s: loading failed: %s" % [when, result["error"]])
		return {"world": world, "note": "LOAD FAILED"}
	var loaded: WorldState = result["world"]
	var note := "save %.0f KB, %.0f ms, load %.0f ms" % [size_kb, save_ms, load_ms]
	for warning in result["warnings"]:
		failures.append("%s: loading warned: %s" % [when, warning])
		note += "  LOAD WARNING"
	if loaded.compute_hash() != world.compute_hash():
		failures.append("%s: the loaded world hashes differently" % when)
		note += "  RELOAD MISMATCH"
	elif SaveManager.to_bytes(loaded) != SaveManager.to_bytes(world):
		failures.append("%s: the loaded world saves to different bytes" % when)
		note += "  RELOAD BYTES DIFFER"
	return {"world": loaded, "note": note}


func _make_world(seed_value: int, churn: bool, empty: bool) -> WorldState:
	var world := WorldState.new(seed_value)
	# The switches first: the households make their first plan as the world is made.
	world.npc_theft = _theft
	world.pots_needed = _pots
	world.wants = _wants
	if not empty:
		StartingPeople.populate(world, StartingVillage.build(world))
	if churn:
		_add_churn(world)
	return world


func _add_churn(world: WorldState) -> void:
	world.add_system(TileChurnSystem.new(), SimClock.TICKS_PER_HOUR)


## Fires started (by cause), tiles that caught and burned out, the alarms and bucket lines,
## buildings burned, goods lost and people killed by fire.
func _fire_summary(world: WorldState, starts: Dictionary, burned: PackedStringArray) -> String:
	if starts.is_empty():
		return "none"
	var parts := PackedStringArray()
	parts.append("started: %s" % _top(starts, 6))
	parts.append("%d tiles caught, %d burned out" % [int(world.stats.get("tiles_caught", 0)), int(world.stats.get("tiles_burned", 0))])
	parts.append("%d alarms, %d buckets thrown, %d tiles put out" % [int(world.stats.get("alarms", 0)),
		int(world.stats.get("buckets_thrown", 0)), int(world.stats.get("put_out", 0))])
	if not burned.is_empty():
		parts.append("burned: " + ", ".join(burned))
	var lost := {}
	for entry in world.ledger.history:
		var flows: Dictionary = entry["flows"]
		for key in flows:
			var bits := str(key).split("|")
			if bits[1] == Ledger.DESTROYED and bits[2] == FireSystem.CAUSE:
				lost[bits[0]] = int(lost.get(bits[0], 0)) + int(flows[key])
	if not lost.is_empty():
		var goods := PackedStringArray()
		for item_id in lost:
			goods.append("%s %s" % [world.content.item(str(item_id)).format_quantity(int(lost[item_id])), item_id])
		parts.append("goods lost: " + ", ".join(goods))
	var killed := 0
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).death_cause == "fire":
			killed += 1
	if killed > 0:
		parts.append("%d killed by fire" % killed)
	return "; ".join(parts)


## The herd at the end, and the kills and births so far (the last 500 events).
func _deer_summary(world: WorldState) -> String:
	var killed := 0
	var born := 0
	for e in world.events:
		if e["type"] == "kill":
			killed += 1
		elif e["type"] == "births":
			born += int(e["count"])
	var meals := 0.0
	for entry in world.ledger.history:
		var flows: Dictionary = entry["flows"]
		for item_id in ["venison_smoked", "venison_salted", "venison_roast"]:
			meals += world.content.item(item_id).meals_in(int(flows.get("%s|%s|eaten" % [item_id, Ledger.CONSUMED], 0)))
	return "%d left, %d killed, %d born; %.0f meals of venison eaten" % [world.herd("deer").size(), killed, born, meals]


## Crimes so far, how many anyone outside the criminal's household saw, and how many of those
## were reported to the lord's officers.
func _crimes_text(world: WorldState) -> String:
	var counts := {}
	var seen := 0
	var reported := 0
	for crime_id in world.crimes:
		var c: Dictionary = world.crimes[crime_id]
		counts[c["crime"]] = int(counts.get(c["crime"], 0)) + 1
		if not (c["reporters"] as Array).is_empty():
			seen += 1
		if not (c["reported"] as Dictionary).is_empty():
			reported += 1
	if world.crimes.is_empty():
		return "none"
	return "%s; %d of %d witnessed, %d reported" % [_top(counts, 5), seen, world.crimes.size(), reported]


## Loans made, coin lent and repaid, and what's owed now (overdue too), by borrower's trade.
func _credit_text(world: WorldState) -> String:
	if world.loans.is_empty():
		return "no loans"
	var day := world.clock.day_index()
	var by_trade := {}
	var owed := 0
	var overdue := 0
	for loan_id in world.loans:
		var loan: Dictionary = world.loans[loan_id]
		var b: Household = world.households.get(int(loan["borrower"]))
		var trade := b.role if b != null else "?"
		by_trade[trade] = int(by_trade.get(trade, 0)) + 1
		var left := int(loan["amount_f"]) - int(loan["repaid_f"])
		owed += left
		if left > 0 and day > int(loan["due_day"]):
			overdue += left
	return "%d loans (%s), %df lent, %df repaid; owed now %df, %df of it overdue" % [world.loans.size(),
		_top(by_trade, 6), int(world.stats.get("lent_f", 0)), int(world.stats.get("repaid_f", 0)), owed, overdue]


## "name x count" for the largest entries of a count table.
func _top(counts: Dictionary, n: int) -> String:
	var pairs := []
	for k in counts:
		pairs.append([k, counts[k]])
	pairs.sort_custom(func(a, b): return a[1] > b[1])
	var parts := PackedStringArray()
	for i in mini(n, pairs.size()):
		parts.append("%s x%d" % [pairs[i][0], pairs[i][1]])
	return "none" if parts.is_empty() else ", ".join(parts)


## One line about the people: who's alive, how fed and rested, and what got done.
func _village_line(world: WorldState) -> String:
	var alive := 0
	var min_hunger := 100.0
	var min_rest := 100.0
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive:
			alive += 1
			min_hunger = minf(min_hunger, p.hunger)
			min_rest = minf(min_rest, p.rest)
	var lit := 0
	var hearths := world.stations_of("hearth")
	for s in hearths:
		if s.fuel_hours > 0.0:
			lit += 1
	var firewood := 0
	var bread := 0
	for household_id in world.households:
		var h: Household = world.households[household_id]
		firewood += h.stores.count("firewood")
		bread += h.stores.count("bread")
	var line := "alive %d/%d  lowest hunger %.0f  lowest rest %.0f  hearths lit %d/%d  sown %d/%d  trees %d  firewood at home %d  bread %d" % [
		alive, world.people.size(), min_hunger, min_rest, lit, hearths.size(), world.crops.size(), world.fields.size(), world.trees.size(), firewood, bread]
	return line + "\n      " + _weather_line(world) + "\n      " + _market_line(world) + "\n      " + _deer_line(world) \
		+ _spoiled_line(world)


## The lord's deer and the hunter: the herd, the day's kills and births, the hunter's
## venison and arrows, and smoked venison's price on each board (per kg).
func _deer_line(world: WorldState) -> String:
	var day_start := (world.clock.day_index() - 1) * SimClock.TICKS_PER_DAY
	var killed := 0
	var born := 0
	for e in world.events:
		if int(e["tick"]) < day_start:
			continue
		if e["type"] == "kill":
			killed += 1
		elif e["type"] == "births":
			born += int(e["count"])
	var text := "deer %d" % world.herd("deer").size()
	if killed > 0 or born > 0:
		text += " (killed %d, born %d)" % [killed, born]
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.role != "hunter":
			continue
		var key := h.owner_key()
		var arrows := 0
		var living := 0
		for pawn_id in h.member_ids:
			arrows += (world.people[pawn_id] as Pawn).inventory.count("arrow", key)
			living += 1 if (world.people[pawn_id] as Pawn).alive else 0
		if living == 0:
			text += "  hunter: dead"
			continue
		arrows += h.stores.count("arrow", key)
		text += "  hunter: smoked %.1f kg, raw %.1f kg, arrows %d, coin %d" % [
			HouseholdPlanner.trade_stock(world, h, "venison_smoked") / 1000.0,
			HouseholdPlanner.trade_stock(world, h, "venison_raw") / 1000.0, arrows, Market.coin_held(world, key)]
	var prices := PackedStringArray()
	for settlement in world.market.settlements():
		prices.append("%s %.2f" % [settlement, world.market.ref_price(settlement, "venison_smoked") * 1000.0])
	return text + "  smoked venison: " + ", ".join(prices)


## The day just ended: its weather, and the state of the wheat.
func _weather_line(world: WorldState) -> String:
	var w := world.weather
	var noon := w.day * SimClock.TICKS_PER_DAY + 12 * SimClock.TICKS_PER_HOUR
	var text := "weather: %s" % w.describe(noon).get_slice(", wind", 0)
	var yields := 0.0
	for tile in world.crops:
		yields += FloraSystem.crop_yield(world.crops[tile])
	if not world.crops.is_empty():
		text += "  wheat yield %.0f%%" % (yields / world.crops.size() * 100.0)
	for e in world.events:
		if e["type"] == "frost" and int(e["tick"]) >= w.day * SimClock.TICKS_PER_DAY:
			text += "  frost killed %d tiles" % int(e["tiles"])
	return text


## What spoiled in the day just ended (from the ledger), if anything.
func _spoiled_line(world: WorldState) -> String:
	if world.ledger.history.is_empty():
		return ""
	var flows: Dictionary = world.ledger.history[world.ledger.history.size() - 1]["flows"]
	return "" if _spoiled_text(world, [flows]) == "" else "\n      spoiled: " + _spoiled_text(world, [flows])


## "1.5 kg grain, 3 bread" for the spoilage in some days' ledger flows.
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


## The boards: deals so far, and reference prices of the staples (per kg or piece) in each settlement.
func _market_line(world: WorldState) -> String:
	var m := world.market
	if m.boards.is_empty():
		return "no boards"
	var parts := PackedStringArray()
	parts.append("deals open %d, done %d, lapsed %d" % [m.deals.size(), m.completed, m.lapsed])
	for settlement in m.settlements():
		var prices := PackedStringArray()
		for item_id in ["grain", "bread", "firewood", "charcoal"]:
			prices.append("%s %.2f" % [item_id, m.ref_price(settlement, item_id) * world.content.item(item_id).units_per_display_unit()])
		var traded := 0
		for entry in m.boards[settlement]["history"]:
			for item_id in entry["traded"]:
				traded += 1
		parts.append("%s: %s" % [settlement, ", ".join(prices)])
	var trips := 0
	for household_id in world.households:
		if not (world.households[household_id] as Household).plan.get("trip", {}).is_empty():
			trips += 1
	parts.append("trips planned today %d" % trips)
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		var carter: Household = world.households[cart.household_id]
		parts.append("cart at %s, carter's coin %d" % [cart.at if cart.at != "" else "(on the road)",
			Market.coin_held(world, carter.owner_key())])
	return "  ".join(parts)
