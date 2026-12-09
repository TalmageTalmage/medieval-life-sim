extends SceneTree
## GDD §42's checks that don't need the player (PLAN step 15b), made in the real starting
## village. A scripted check sets up a cause (a theft, a felling, a strip of wheat left standing)
## in a copy of the running world and leaves the consequences to the sim; the others are read
## off the run itself. Each seed:
##   - The main run: --days days (default 16, a year), saved and loaded back every day at noon
##     and run on with the loaded world, beside a twin from the same seed that's never saved.
##       determinism   the twins' daily hashes are identical
##       saving        each save round trip (and each copy made for a scene) hashes the same,
##                     saves to the same bytes and loads without warnings
##       ledger        no unexplained changes, in the run, its twin or any scene
##       seasons: harvest by early autumn   every wheat tile sown in spring is reaped by the end
##                     of autumn's 2nd day (none left for the frost)
##       retail vs bulk   no lot bought on a board costs more than the same quantity at the
##                     cheapest counter in that settlement with that much to sell, in whole
##                     farthings as both are paid (goods no counter there sells, or none has enough
##                     of, aren't compared)
##       cart: schedule   every run leaves at its hour (GDD §24.1), at most half an hour late (a
##                     winter day with no straw for the mule excepted: the cart stays put)
##       cart: freight  it carries others' goods (the woodward's firewood)
##   - Scenes, in copies of the run:
##       cart: passengers (the 3rd day, 09:00): a hamlet farmer rides the cart's next run to town,
##         paying the 1f fare (the passengers who ride on their own are shown too).
##       rights (the 3rd day, 10:00): the hunter, who holds no cutting licence, fells one of the
##         lord's trees (the nearest the hamlet farm that the woodward isn't working) with a
##         neighbour watching: timber theft, seen (whether it's reported to the lord's officers in
##         the 2 days after is shown); the woodward felling the same tree, licensed, is no crime; the hunter
##         gathering deadwood (a bundle laid by the tree: it's gathered as fast as it falls), a
##         resident's right, is no crime.
##       light (spring's last night, 22:00, everyone abed): the hunter, starving, steals food
##         from a hamlet home while its head lies awake across the room. With the hearth out (in
##         the dark beyond any light) nobody sees it and it's never reported; with the hearth lit
##         (the same theft) the head sees it and the sim carries the report to the officers.
##       torch: how far off an observer sees someone in the open, with a lit torch and without,
##         by day (10:00) and by night (22:00): twice as far with one, or more (at night the
##         torch lights its bearer as well).
##       seasons (autumn's first day): the hamlet farm leaves a strip of its standing wheat
##         unreaped; it stands through autumn and the first winter night's frost kills it.
## The stability, planner and trade checks (60 days, 16 seeds) are the survey's (tools\survey.cmd).
##
## Usage: godot --headless --path game -s res://tests/acceptance.gd -- [options]
##   --seeds=1-4   seeds to run (a range "1-4", a list "1,3,7" or one seed; default 1-4)
##   --days=N      days of the main run (default 16; the scenes need 9 to run)
## Exit code 1 if any check fails, or can't be made, on any seed.

const HOUR := SimClock.TICKS_PER_HOUR
const DAY := SimClock.TICKS_PER_DAY
const BARONY := StartingVillage.BARONY
## How often the main run is looked at, in ticks (3 minutes); the fields are looked at hourly.
const SAMPLE_TICKS := 50
## When the scenes are set up (ticks from the start of day 1, which begins at midnight).
const RIDE_AT := 2 * DAY + 9 * HOUR
const RIGHTS_AT := 2 * DAY + 10 * HOUR
const LIGHT_AT := 3 * DAY + 22 * HOUR
const SEASONS_AT := 8 * DAY
## Days a scene runs on after its cause, for the reports to reach the officers.
const AFTER_DAYS := 2
## Wheat tiles the hamlet farm leaves standing in the seasons scene.
const STRIP := 20
## The harvest is in by the end of autumn's 2nd day ("early autumn").
const HARVEST_BY := 10 * DAY
const WINTER_AT := 12 * DAY
const CART_LATE_HOURS := 0.5
const CHECKS := ["determinism", "saving", "ledger", "light: dark theft unseen", "light: hearth theft reported",
	"light: torch doubles", "rights: felling is theft", "rights: deadwood allowed", "seasons: harvest by early autumn",
	"seasons: frost kills the unreaped", "retail vs bulk", "cart: schedule", "cart: passengers", "cart: freight"]

var _reload_path := ""


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	var seeds := _parse_seeds(str(args.get("seeds", "1-4")))
	var days := maxi(1, str(args.get("days", "16")).to_int())
	print("GDD §42's checks without the player: seeds %s, %d days each" % [", ".join(seeds.map(func(s): return str(s))), days])
	var started := Time.get_ticks_usec()
	var results: Array[Dictionary] = []
	for seed_value in seeds:
		var r := _run_seed(seed_value, days)
		results.append(r)
		_print_seed(r)
	print("")
	print("Summary: seeds passing each check, of %d" % results.size())
	var short := PackedStringArray()
	for name: String in CHECKS:
		var passed := 0
		var bad := PackedStringArray()
		for r in results:
			var c: Dictionary = (r["checks"] as Dictionary).get(name, {})
			if bool(c.get("pass", false)):
				passed += 1
			else:
				bad.append("%d%s" % [int(r["seed"]), "" if c.has("pass") else " (not made)"])
		print("  %-36s %d%s" % [name, passed, "" if bad.is_empty() else "  (not seeds %s)" % ", ".join(bad)])
		if passed < results.size():
			short.append(name)
	print("  the stability, planner and trade checks: tools\\survey.cmd (60 days, 16 seeds)")
	print("Verdict: %s. %.0f s in all." % ["PASS" if short.is_empty() else "FAIL (%s)" % ", ".join(short),
		(Time.get_ticks_usec() - started) / 1000000.0])
	quit(0 if short.is_empty() else 1)


# --- One seed -----------------------------------------------------------------------------

func _run_seed(seed_value: int, days: int) -> Dictionary:
	_reload_path = "user://acceptance-%d-%d%s" % [seed_value, OS.get_process_id(), SaveManager.EXTENSION]
	var t0 := Time.get_ticks_usec()
	var a := _make_world(seed_value)
	var twin := _make_world(seed_value)
	var checks := {}
	var notes := PackedStringArray()
	var diverged := PackedStringArray()
	var save_problems := PackedStringArray()
	var ledger := PackedStringArray()
	var cart := {"last": {}, "departures": {}, "unfed_days": {}, "trip": 0, "rides": {}, "freight": {}, "freight_runs": 0,
		"waits": {}}
	var bulk := {"seen": {}, "lots": 0, "judged": 0, "same": 0, "dearer": [], "unmatched": {}, "sold_out": {}}
	var fields := {"sown": {}, "gone": {}}
	var scenes: Array = [[RIDE_AT, "ride"], [RIGHTS_AT, "rights"], [LIGHT_AT, "light"], [SEASONS_AT, "seasons"]]
	var ride := {}
	for d in days:
		var day_end := a.clock.tick + a.ticks_until_next_day()
		var noon := d * DAY + 12 * HOUR
		var reloaded := false
		while a.clock.tick < day_end:
			while not scenes.is_empty() and int(scenes[0][0]) <= a.clock.tick:
				var scene: Array = scenes.pop_front()
				var copy_problem := _copy_problem(a)
				if copy_problem != "":
					save_problems.append(copy_problem)
				match str(scene[1]):
					"ride":
						ride = _ride_scene(a, ledger)
					"rights":
						_rights_scene(a, checks, ledger)
					"light":
						_light_scene(a, checks, ledger)
					"seasons":
						_seasons_scene(a, checks, ledger, fields)
			if not reloaded and a.clock.tick >= noon:
				a = _reload(a, save_problems)
				reloaded = true
			var until := day_end
			if not scenes.is_empty():
				until = mini(until, maxi(int(scenes[0][0]), a.clock.tick + 1))
			if not reloaded:
				until = mini(until, maxi(noon, a.clock.tick + 1))
			a.run_ticks(mini(SAMPLE_TICKS, until - a.clock.tick))
			_sample_cart(a, cart)
			_sample_deals(a, bulk)
			if a.clock.tick % HOUR < SAMPLE_TICKS:
				_sample_fields(a, fields)
		twin.run_ticks(twin.ticks_until_next_day())
		var h1: String = a.daily_hashes[a.daily_hashes.size() - 1]
		var h2: String = twin.daily_hashes[twin.daily_hashes.size() - 1]
		if h1 != h2:
			diverged.append(SimClock.date_string_for_day(d))
		_note_cart_day(a, cart, d)
	for problem in a.ledger_problems:
		ledger.append("the run: %s" % problem)
	for problem in twin.ledger_problems:
		ledger.append("the twin: %s" % problem)
	DirAccess.remove_absolute(_reload_path)
	DirAccess.remove_absolute(_reload_path + SaveManager.TEMP_SUFFIX)

	checks["determinism"] = _mark(diverged.is_empty(), "%d days, the twins' hashes %s" % [days,
		"identical" if diverged.is_empty() else "differ from %s" % diverged[0]])
	checks["saving"] = _mark(save_problems.is_empty(), "saved and loaded %d times, copied for %d scenes%s" % [days,
		4 - scenes.size(), "" if save_problems.is_empty() else ": " + "; ".join(save_problems)])
	checks["ledger"] = _mark(ledger.is_empty(), "clean" if ledger.is_empty() else "; ".join(ledger))
	if days * DAY >= HARVEST_BY:
		checks["seasons: harvest by early autumn"] = _harvest_check(fields)
	checks["retail vs bulk"] = _bulk_check(bulk)
	for name: String in ["cart: schedule", "cart: passengers", "cart: freight"]:
		checks[name] = _cart_check(cart, name, days)
	if not ride.is_empty():
		var npc: Dictionary = checks["cart: passengers"]
		checks["cart: passengers"] = _mark(bool(ride["pass"]), "%s; on their own, %s" % [ride["text"], npc["text"]])
	if not scenes.is_empty():
		notes.append("scenes not made (too few days): %s" % ", ".join(scenes.map(func(s: Array) -> String: return str(s[1]))))
	return {"seed": seed_value, "checks": checks, "notes": notes, "seconds": (Time.get_ticks_usec() - t0) / 1000000.0}


func _print_seed(r: Dictionary) -> void:
	print("")
	print("Seed %d (%.0f s)" % [int(r["seed"]), float(r["seconds"])])
	var checks: Dictionary = r["checks"]
	for name: String in CHECKS:
		if checks.has(name):
			var c: Dictionary = checks[name]
			print("  %-4s %s: %s" % ["ok" if bool(c["pass"]) else "FAIL", name, c["text"]])
		else:
			print("  --   %s: not made" % name)
	for note: String in r["notes"]:
		print("  " + note)


static func _mark(ok: bool, text: String) -> Dictionary:
	return {"pass": ok, "text": text}


func _make_world(seed_value: int) -> WorldState:
	var w := WorldState.new(seed_value)
	StartingPeople.populate(w, StartingVillage.build(w))
	return w


## A copy of the world as it stands, through its save state (nothing shared with it).
static func _copy(w: WorldState) -> WorldState:
	return WorldState.from_save_state(w.get_save_state().duplicate(true))


## Why a copy of the world isn't the world ("" if it is).
static func _copy_problem(w: WorldState) -> String:
	var c := _copy(w)
	if c.compute_hash() != w.compute_hash():
		return "%s %s: a copy hashes differently" % [w.clock.date_string(), w.clock.time_string()]
	return ""


## Saves the world to a file and loads it back (as tools\sim.cmd --reload does): the loaded
## world, which must hash the same, save to the same bytes and load without warnings.
func _reload(world: WorldState, problems: PackedStringArray) -> WorldState:
	var when := "%s %s" % [world.clock.date_string(), world.clock.time_string()]
	var error := SaveManager.save_world(world, _reload_path)
	if error != OK:
		problems.append("%s: saving failed (error %d)" % [when, error])
		return world
	var result := SaveManager.load_world(_reload_path)
	if result["world"] == null:
		problems.append("%s: loading failed: %s" % [when, result["error"]])
		return world
	var loaded: WorldState = result["world"]
	for warning in result["warnings"]:
		problems.append("%s: loading warned: %s" % [when, warning])
	if loaded.compute_hash() != world.compute_hash():
		problems.append("%s: the loaded world hashes differently" % when)
	elif SaveManager.to_bytes(loaded) != SaveManager.to_bytes(world):
		problems.append("%s: the loaded world saves to different bytes" % when)
	return loaded


# --- People in the scenes -------------------------------------------------------------------

static func _household(w: WorldState, role: String, settlement: String) -> Household:
	var ids := w.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = w.households[household_id]
		if h.role == role and h.settlement == settlement:
			return h
	return null


## The household's head (its first member still alive).
static func _head(w: WorldState, h: Household) -> Pawn:
	if h == null:
		return null
	for pawn_id in h.member_ids:
		var p: Pawn = w.people[pawn_id]
		if p.alive:
			return p
	return null


## Takes someone out of whatever they were doing and puts them, awake and without a torch, on a
## tile, with their own choices off until _free.
static func _place(w: WorldState, p: Pawn, tile: Vector2i) -> void:
	JobSystem.abort(w, p)
	for cart_id in w.carts:
		var c: Cart = w.carts[cart_id]
		c.passenger_ids.erase(p.id)
	p.actions = []
	p.ai_enabled = false
	p.asleep = false
	p.tile = tile
	p.move_next = tile
	p.move_progress = 0.0
	p.torch_until = 0


static func _free(people: Array) -> void:
	for p: Pawn in people:
		p.ai_enabled = true


## Runs the world until the person has done their scripted actions; their last failure ("" if none).
static func _act(w: WorldState, p: Pawn, actions: Array, limit: int = 3000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure if p.actions.is_empty() else "still at it after %d ticks" % limit


## The crimes recorded since `before` (the crime ids then).
static func _new_crimes(w: WorldState, before: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := w.crimes.keys()
	ids.sort()
	for crime_id in ids:
		if not before.has(crime_id):
			out.append(w.crimes[crime_id])
	return out


static func _name(w: WorldState, pawn_id: int) -> String:
	var p: Pawn = w.people.get(pawn_id)
	return p.full_name() if p != null else "#%d" % pawn_id


## An outdoor, walkable tile without a tree, between lo and hi tiles from `at` with a clear line to
## it (the first found, row by row); Vector2i(-1, -1) if none.
static func _spot_near(w: WorldState, at: Vector2i, lo: float, hi: float) -> Vector2i:
	var r := ceili(hi)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := at + Vector2i(dx, dy)
			var d := Vector2(at).distance_to(Vector2(t))
			if d < lo or d > hi or w.space_at(t) != 0 or not w.pathfinder().is_walkable(t) or w.trees.has(t):
				continue
			if Sight.clear_line(w, at, t):
				return t
	return Vector2i(-1, -1)


# --- A passenger on the cart -----------------------------------------------------------------

## A hamlet farmer, with a farthing for the fare, rides the cart's next run from the hamlet to
## Hale Market (waiting for it to come in if it hasn't yet): pays the carter 1f, rides, gets down in
## town. {"pass", "text"}.
func _ride_scene(a: WorldState, ledger: PackedStringArray) -> Dictionary:
	var w := _copy(a)
	var cart: Cart = null
	for cart_id in w.carts:
		cart = w.carts[cart_id]
	var rider := _head(w, _household(w, "farmer", "hamlet"))
	if cart == null or rider == null:
		return _mark(false, "no cart or hamlet farmer")
	for i in 3 * HOUR:
		var next := cart.next_departure()
		if cart.at == "hamlet" and not next.is_empty() and str(next[0]) == "hale_market":
			break
		w.step()
	var departure := cart.next_departure()
	if cart.at != "hamlet" or departure.is_empty():
		return _mark(false, "the cart didn't stand at the hamlet for a run to town by %s" % w.clock.time_string())
	var spot := _spot_near(w, cart.tile, 1.0, 1.5)
	if spot.x < 0:
		return _mark(false, "nowhere to stand by the cart")
	_place(w, rider, spot)
	var key := rider.owner_key()
	w.create_items(rider.inventory, "coin", Cart.FARE_F, key, "script")
	var coin := rider.inventory.count("coin", key)
	var carter_coin := cart.inventory.count("coin", cart.owner_key())
	var paid := 0
	var left_at := -1.0
	rider.last_failure = ""
	rider.actions = [{"type": "ride", "cart": cart.id, "to": "hale_market"}]
	for i in 6 * HOUR:
		w.step()
		if paid == 0 and cart.passenger_ids.has(rider.id):
			paid = coin - rider.inventory.count("coin", key)
			paid = mini(paid, cart.inventory.count("coin", cart.owner_key()) - carter_coin)
		if left_at < 0.0 and cart.at == "" and cart.came_from != "" and cart.passenger_ids.has(rider.id):
			left_at = w.clock.hour_of_day()
		if rider.actions.is_empty():
			break
	_free([rider])
	for problem in w.ledger_problems:
		ledger.append("ride: %s" % problem)
	var arrived := rider.actions.is_empty() and rider.last_failure == "" and w.settlement_at(rider.tile) == "hale_market"
	return _mark(arrived and paid == Cart.FARE_F and left_at >= 0.0,
		"%s boards the %s run at the hamlet, pays the carter %df, leaves at %s and gets down in town at %s%s" % [
			rider.full_name(), _clock_text(float(departure[1])), paid, _clock_text(left_at) if left_at >= 0.0 else "-",
			w.clock.time_string(), "" if rider.last_failure == "" else " (%s)" % rider.last_failure])


# --- Rights: felling without a licence, and deadwood ----------------------------------------

func _rights_scene(a: WorldState, checks: Dictionary, ledger: PackedStringArray) -> void:
	var tree := _quiet_tree(a)
	if tree.x < 0:
		checks["rights: felling is theft"] = _mark(false, "no mature tree away from the woodward's work")
		return
	var unlicensed := _felling(_copy(a), "hunter", tree, ledger)
	var licensed := _felling(_copy(a), "woodward", tree, ledger)
	var problem := str(unlicensed.get("problem", "")) + str(licensed.get("problem", ""))
	if problem != "":
		checks["rights: felling is theft"] = _mark(false, problem)
	else:
		var crime: Dictionary = unlicensed["crime"]
		var reported: Dictionary = crime.get("reported", {}) if not crime.is_empty() else {}
		# GDD §42: it counts as theft if witnessed. Whether a witness meets an officer to report it
		# in the days after (and the thief's name falls) is shown, not judged.
		var ok: bool = str(crime.get("crime", "")) == "timber_theft" and (crime.get("reporters", []) as Array).has(int(unlicensed["witness"])) \
			and str(unlicensed["logs_owner"]) == Ownership.faction(BARONY) \
			and (licensed["crime"] as Dictionary).is_empty() and str(licensed["logs_owner"]) != Ownership.faction(BARONY)
		checks["rights: felling is theft"] = _mark(ok, "the hunter fells the lord's tree at %s, %s watching %.0f tiles off: %s; %s; the logs %s; the hunter's name with the Barony %+d. The woodward, licensed: %s, the logs %s" % [
			tree, _name(a, int(unlicensed["witness"])), float(unlicensed["distance"]),
			str(crime.get("crime", "no crime")) + (" seen by %d" % (crime.get("reporters", []) as Array).size() if not crime.is_empty() else ""),
			"reported to %s %.1f hours later" % [_name(a, int(reported["to"])), (int(reported["tick"]) - int(crime["tick"])) / float(HOUR)] if not reported.is_empty() else "not reported in %d days" % AFTER_DAYS,
			unlicensed["logs_owner"], int(unlicensed["rep_change"]),
			"no crime" if (licensed["crime"] as Dictionary).is_empty() else str(licensed["crime"]["crime"]), licensed["logs_owner"]])
	checks["rights: deadwood allowed"] = _deadwood(_copy(a), tree, ledger)
	var torch := _torch_distances(_copy(a))
	checks["light: torch doubles"] = torch  # the night's measure is added by the light scene


## The mature tree nearest the hamlet farm that the woodward isn't about to fell: not on anyone's
## job, and over 12 tiles from his yard and from him.
static func _quiet_tree(w: WorldState) -> Vector2i:
	var farm := _household(w, "farmer", "hamlet")
	var woodward := _household(w, "woodward", "hamlet")
	var cutter := _head(w, woodward)
	if farm == null or woodward == null or cutter == null:
		return Vector2i(-1, -1)
	var taken := {}
	for pawn_id in w.people_ids():
		for site: Variant in (w.people[pawn_id] as Pawn).job_sites:
			taken[site] = true
	var best := Vector2i(-1, -1)
	var best_d := INF
	var tiles := w.trees.keys()
	tiles.sort()
	for tile: Vector2i in tiles:
		if w.trees[tile]["stage"] != "mature" or taken.has(tile) \
				or Vector2(tile).distance_to(Vector2(woodward.home_tile)) <= 12.0 or Vector2(tile).distance_to(Vector2(cutter.tile)) <= 12.0:
			continue
		var d := Vector2(tile).distance_squared_to(Vector2(farm.home_tile))
		if d < best_d:
			best_d = d
			best = tile
	return best


## Someone of `role` fells the tree, a hamlet farmer watching from 5-7 tiles off; the days after
## run on when it's a crime. {"crime": the record or {}, "witness", "distance", "logs_owner",
## "rep_change"} or {"problem"}.
func _felling(w: WorldState, role: String, tree: Vector2i, ledger: PackedStringArray) -> Dictionary:
	var feller := _head(w, _household(w, role, "hamlet"))
	var witness := _head(w, _household(w, "farmer", "hamlet"))
	if feller == null or witness == null:
		return {"problem": "no %s or hamlet farmer" % role}
	var stand := _spot_near(w, tree, 1.0, 1.5)
	var spot := _spot_near(w, stand, 5.0, 7.0)
	if stand.x < 0 or spot.x < 0:
		return {"problem": "no place to stand or watch by the tree at %s" % tree}
	_place(w, feller, stand)
	_place(w, witness, spot)
	if feller.inventory.count("axe") == 0:
		w.create_items(feller.inventory, "axe", 1, (w.households[feller.household_id] as Household).owner_key(), "script")
	var rep := Reputation.value(feller, BARONY)
	var before := w.crimes.keys()
	var failure := _act(w, feller, [{"type": "work", "recipe": "fell_tree", "station": 0, "site": tree}])
	_free([feller, witness])
	if failure != "":
		return {"problem": "the %s couldn't fell the tree: %s" % [role, failure]}
	var crimes := _new_crimes(w, before)
	var logs_owner := "none"
	var ground := w.place_inventory(WorldState.ground_ref(feller.tile))
	for inv: Inventory in [feller.inventory, ground]:
		if inv != null:
			for s in inv.stacks:
				if s.item_id == "log":
					logs_owner = s.owner
	if not crimes.is_empty():
		w.run_ticks(AFTER_DAYS * DAY)
	for problem in w.ledger_problems:
		ledger.append("felling (%s): %s" % [role, problem])
	return {"crime": crimes[0] if not crimes.is_empty() else {}, "witness": witness.id,
		"distance": Vector2(stand).distance_to(Vector2(spot)), "logs_owner": logs_owner,
		"rep_change": Reputation.value(feller, BARONY) - rep}


## The hunter gathers a bundle of deadwood laid near the tree, the hamlet farmer watching: no
## crime, and the firewood is his household's.
func _deadwood(w: WorldState, near_tile: Vector2i, ledger: PackedStringArray) -> Dictionary:
	var hunter := _head(w, _household(w, "hunter", "hamlet"))
	var witness := _head(w, _household(w, "farmer", "hamlet"))
	# Deadwood is gathered as fast as it falls: a bundle is laid down beside the tree (scripted).
	var site := _spot_near(w, near_tile, 2.0, 3.0)
	if hunter == null or witness == null or site.x < 0:
		return _mark(false, "no hunter, farmer or place for deadwood")
	w.deadwood[site] = int(w.deadwood.get(site, 0)) + 1
	var stand := site if w.pathfinder().is_walkable(site) and not w.trees.has(site) else _spot_near(w, site, 1.0, 1.5)
	var spot := _spot_near(w, stand, 3.0, 6.0)
	if stand.x < 0 or spot.x < 0:
		return _mark(false, "no place to stand or watch by the deadwood at %s" % site)
	_place(w, hunter, stand)
	_place(w, witness, spot)
	var key := (w.households[hunter.household_id] as Household).owner_key()
	var had := hunter.inventory.count("firewood", key)
	var before := w.crimes.keys()
	var failure := _act(w, hunter, [{"type": "work", "recipe": "gather_deadwood", "station": 0, "site": site}])
	_free([hunter, witness])
	var crimes := _new_crimes(w, before)
	var got := hunter.inventory.count("firewood", key) - had
	for problem in w.ledger_problems:
		ledger.append("deadwood: %s" % problem)
	var seen := Sight.sees_pawn(w, witness, hunter)
	return _mark(failure == "" and crimes.is_empty() and got > 0 and seen,
		"the hunter gathers deadwood at %s, %s watching%s: %s, %d firewood his household's" % [site, _name(w, witness.id),
			"" if seen else " (but can't see him)", "failed: " + failure if failure != "" else ("no crime" if crimes.is_empty() else str(crimes[0]["crime"])), got])


# --- Light: a theft in the dark and the same theft by a hearth ------------------------------

func _light_scene(a: WorldState, checks: Dictionary, ledger: PackedStringArray) -> void:
	var dark := _theft(_copy(a), false, ledger)
	var lit := _theft(_copy(a), true, ledger)
	if dark.has("problem") or lit.has("problem"):
		var why := str(dark.get("problem", lit.get("problem", "")))
		checks["light: dark theft unseen"] = _mark(false, why)
		checks["light: hearth theft reported"] = _mark(false, why)
	else:
		var dc: Dictionary = dark["crime"]
		var lc: Dictionary = lit["crime"]
		var reported: Dictionary = lc.get("reported", {})
		var lit_seen: Array = lc.get("reporters", [])
		checks["light: dark theft unseen"] = _mark(not dc.is_empty() and (dc["witnesses"] as Array).is_empty() and (dc["reported"] as Dictionary).is_empty(),
			"%s takes %s from the %ss' home, its head %.1f tiles off and awake, the hearth out (light %.2f; he sees %.1f tiles): %s, %s after %d days" % [
				_name(a, int(dark["thief"])), _goods(dc), dark["victims"], float(dark["distance"]), float(dark["light"]), float(dark["range"]),
				"seen by %d" % (dc["witnesses"] as Array).size() if not dc.is_empty() else "no crime recorded",
				"never reported" if dc.is_empty() or (dc["reported"] as Dictionary).is_empty() else "reported", AFTER_DAYS])
		var rep_drop := int(lit["rep_change"]) - int(dark["rep_change"])
		var opinion_drop := float(lit["opinion"]) - float(dark["opinion"])
		checks["light: hearth theft reported"] = _mark(lit_seen.has(int(lit["witness"])) and not reported.is_empty()
			and rep_drop <= -10 and opinion_drop <= -30.0,
			"the same theft, the hearth lit (light %.2f; he sees %.1f tiles): seen by %d; %s; the thief's name with the Barony %+d, and the household thinks %+.0f of him on average, against the dark" % [
				float(lit["light"]), float(lit["range"]), (lc.get("witnesses", []) as Array).size(),
				"reported to %s %.1f hours later" % [_name(a, int(reported["to"])), (int(reported["tick"]) - int(lc["tick"])) / float(HOUR)] if not reported.is_empty() else "not reported in %d days" % AFTER_DAYS,
				rep_drop, opinion_drop])
	var night := _torch_distances(_copy(a))
	var day: Dictionary = checks.get("light: torch doubles", {})
	if day.is_empty():
		checks["light: torch doubles"] = night
	else:
		checks["light: torch doubles"] = _mark(bool(day["pass"]) and bool(night["pass"]), "by day %s; by night %s" % [day["text"], night["text"]])


## The hunter, starving, takes a day's food from the hamlet home with the most of it, standing at
## its stores, while its head lies awake at the far side of the room, the hearth lit or out; then
## the days after run on. {"crime", "thief", "witness", "victims", "distance", "light", "range",
## "rep_change", "opinion" (the household's mean opinion of him after)} or {"problem"}.
func _theft(w: WorldState, hearth_lit: bool, ledger: PackedStringArray) -> Dictionary:
	var thief_h := _household(w, "hunter", "hamlet")
	var thief := _head(w, thief_h)
	if thief == null:
		return {"problem": "no hunter"}
	var victim: Household = null
	var items := {}
	var most := 0.0
	var ids := w.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = w.households[household_id]
		if h == thief_h or h.settlement != "hamlet" or h.role == "reeve" or h.home_tile.x < 0 or _head(w, h) == null:
			continue
		var wanted := Theft.wanted_from(w, thief, thief_h, h.stores)
		var meals := Theft.meals_in(w, wanted)
		if meals > most:
			most = meals
			victim = h
			items = wanted
	if victim == null:
		return {"problem": "no hamlet home with food to steal"}
	var witness := _head(w, victim)
	var b := w.building_at(victim.home_tile)
	var hearth := JobScripts.household_station(w, victim.id, "hearth")
	if b == null or hearth == null:
		return {"problem": "the %ss' home has no hearth" % victim.name}
	var at := victim.home_tile
	var far := at
	for y in range(b.rect.position.y, b.rect.end.y):
		for x in range(b.rect.position.x, b.rect.end.x):
			var t := Vector2i(x, y)
			if Vector2(t).distance_to(Vector2(at)) > Vector2(far).distance_to(Vector2(at)) + 0.001:
				far = t
	_place(w, thief, at)
	_place(w, witness, far)
	thief.hunger = minf(thief.hunger, Theft.DESPERATE_AT)
	hearth.fuel_hours = maxf(hearth.fuel_hours, 4.0) if hearth_lit else 0.0
	var light := Light.at(w, at, w.clock.tick)
	var sight := Sight.range_for(witness.attribute(Attributes.Id.PERCEPTION), light, false)
	var rep := Reputation.value(thief, BARONY)
	var before := w.crimes.keys()
	var failure := _act(w, thief, [{"type": "steal", "place": "home:%d" % victim.id, "items": items}], 50)
	_free([thief, witness])
	if failure != "":
		return {"problem": "the theft failed: %s" % failure}
	var crimes := _new_crimes(w, before)
	w.run_ticks(AFTER_DAYS * DAY)
	for problem in w.ledger_problems:
		ledger.append("theft (hearth %s): %s" % ["lit" if hearth_lit else "out", problem])
	var opinion := 0.0
	var n := 0
	for pawn_id in victim.member_ids:
		var p: Pawn = w.people[pawn_id]
		if p.alive:
			opinion += OpinionSystem.opinion(w, p, thief)
			n += 1
	return {"crime": crimes[0] if not crimes.is_empty() else {}, "thief": thief.id, "witness": witness.id, "victims": victim.name,
		"distance": Vector2(at).distance_to(Vector2(far)), "light": light, "range": sight,
		"rep_change": Reputation.value(thief, BARONY) - rep, "opinion": opinion / maxf(n, 1.0)}


static func _goods(crime: Dictionary) -> String:
	if crime.is_empty():
		return "food"
	var goods: Dictionary = crime.get("goods", {})
	var parts := PackedStringArray()
	for item_id: String in goods:
		parts.append("%d %s" % [int(goods[item_id]), item_id])
	return ", ".join(parts)


## How far off the hamlet farmer sees the hunter standing at the farm's door, in the open along
## the clearest line from it, without a torch and with one lit: twice as far, or more.
func _torch_distances(w: WorldState) -> Dictionary:
	var farm := _household(w, "farmer", "hamlet")
	var observer := _head(w, farm)
	var target := _head(w, _household(w, "hunter", "hamlet"))
	var b := w.building_at(farm.home_tile) if farm != null else null
	if observer == null or target == null or b == null:
		return _mark(false, "no farmer, hunter or farm")
	var at := b.door_outside
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var best_dir := Vector2i(1, 0)
	var longest := 0
	for dir: Vector2i in dirs:
		var n := 0
		while n < 60 and w.space_at(at + dir * (n + 1)) == 0 and Sight.clear_line(w, at, at + dir * (n + 1)):
			n += 1
		if n > longest:
			longest = n
			best_dir = dir
	_place(w, target, at)
	_place(w, observer, at + best_dir)
	var plain_light := Light.at(w, at, w.clock.tick)
	var plain := _furthest_seen(w, observer, target, at, best_dir, longest)
	target.torch_until = w.clock.tick + HOUR
	var lit_light := Light.at(w, at, w.clock.tick)
	var lit := _furthest_seen(w, observer, target, at, best_dir, longest)
	var step := Vector2(best_dir).length()
	var ok := plain > 0.0 and lit + step >= minf(2.0 * plain, longest * step) - 0.001
	return _mark(ok, "%s, seen from %.1f tiles (light %.2f), %.1f with a torch (light %.2f)" % [w.clock.time_string(), plain,
		plain_light, lit, lit_light])


## The furthest the observer, moved out along the line, sees the target (tiles; 0 if not even
## beside it).
static func _furthest_seen(w: WorldState, observer: Pawn, target: Pawn, at: Vector2i, dir: Vector2i, longest: int) -> float:
	var out := 0.0
	for n in range(1, longest + 1):
		observer.tile = at + dir * n
		if Sight.sees_pawn(w, observer, target):
			out = Vector2(observer.tile).distance_to(Vector2(at))
	return out


# --- Seasons ----------------------------------------------------------------------------------

## Hourly: the wheat sown in spring, and when each tile left the field.
static func _sample_fields(w: WorldState, fields: Dictionary) -> void:
	var sown: Dictionary = fields["sown"]
	var gone: Dictionary = fields["gone"]
	if w.clock.tick < 4 * DAY + HOUR:
		for tile: Vector2i in w.crops:
			var crop: Dictionary = w.crops[tile]
			if str(crop["plant"]) == "wheat" and int(crop["sown_day"]) < 4:
				sown[tile] = int(crop["sown_day"])
	for tile: Vector2i in sown:
		if not gone.has(tile) and not w.crops.has(tile):
			gone[tile] = w.clock.tick


static func _harvest_check(fields: Dictionary) -> Dictionary:
	var sown: Dictionary = fields["sown"]
	var gone: Dictionary = fields["gone"]
	var last := 0
	var late := 0
	var standing := 0
	for tile: Vector2i in sown:
		if not gone.has(tile):
			standing += 1
			continue
		last = maxi(last, int(gone[tile]))
		if int(gone[tile]) > HARVEST_BY:
			late += 1
	var ok := not sown.is_empty() and late == 0 and standing == 0
	return _mark(ok, "%d tiles of wheat sown in spring; the last reaped %s; %d after autumn's 2nd day, %d still standing" % [
		sown.size(), "%s %s" % [SimClock.date_string_for_day(last / DAY), _hour_text(last)] if last > 0 else "-", late, standing])


## The hamlet farm leaves a strip of its standing wheat unreaped from autumn's first day: it must
## stand to the end of autumn and die in the first winter night's frost.
func _seasons_scene(a: WorldState, checks: Dictionary, ledger: PackedStringArray, fields: Dictionary) -> void:
	var w := _copy(a)
	var farm := _household(w, "farmer", "hamlet")
	if farm == null:
		checks["seasons: frost kills the unreaped"] = _mark(false, "no hamlet farm")
		return
	var strip: Array[Vector2i] = []
	for tile in farm.field_tiles:
		if strip.size() < STRIP and w.crops.has(tile) and str(w.crops[tile]["plant"]) == "wheat":
			strip.append(tile)
	if strip.is_empty():
		checks["seasons: frost kills the unreaped"] = _mark(false, "the hamlet farm has no wheat standing on autumn's first day")
		return
	for tile in strip:
		farm.field_tiles.erase(tile)
	w.run_ticks(WINTER_AT - w.clock.tick)
	var at_winter := 0
	for tile in strip:
		if w.crops.has(tile):
			at_winter += 1
	w.run_ticks(6 * HOUR)
	var after := 0
	for tile in strip:
		if w.crops.has(tile):
			after += 1
	var frost := 0
	for e in w.events:
		if e["type"] == "frost" and int(e["tick"]) >= WINTER_AT:
			frost += int(e["tiles"])
	for problem in w.ledger_problems:
		ledger.append("seasons: %s" % problem)
	fields["strip"] = strip
	checks["seasons: frost kills the unreaped"] = _mark(at_winter == strip.size() and after == 0 and frost >= strip.size(),
		"the hamlet farm leaves %d tiles of its wheat unreaped from autumn's first day: %d standing as winter begins, %d by its first morning (the frost killed %d tiles)" % [
			strip.size(), at_winter, after, frost])


static func _hour_text(tick: int) -> String:
	return "%02d:%02d" % [(tick % DAY) / HOUR, (tick % HOUR) * 60 / HOUR]


# --- Retail vs. bulk ------------------------------------------------------------------------

## Each new deal on a board: what the lot cost against the same quantity at the cheapest counter
## in that settlement that has that much to sell (its counter price for nobody in particular), in
## whole farthings as both are paid. Goods no counter there sells, or none has enough of, aren't
## compared.
static func _sample_deals(w: WorldState, bulk: Dictionary) -> void:
	var seen: Dictionary = bulk["seen"]
	for deal_id: int in w.market.deals:
		if seen.has(deal_id):
			continue
		seen[deal_id] = true
		var deal: Dictionary = w.market.deals[deal_id]
		var item_id := str(deal["item"])
		var settlement := str(deal["settlement"])
		var qty := int(deal["qty"])
		bulk["lots"] = int(bulk["lots"]) + 1
		var counter := INF
		var sold_here := false
		var ids := w.households.keys()
		ids.sort()
		for household_id in ids:
			var h: Household = w.households[household_id]
			if h.settlement == settlement and Shops.sells(h, item_id):
				sold_here = true
				if Shops.for_sale(w, h, item_id) >= qty:
					counter = minf(counter, Shops.unit_price(w, h, null, item_id))
		if counter == INF:
			var unmatched: Dictionary = bulk["sold_out" if sold_here else "unmatched"]
			unmatched[item_id] = int(unmatched.get(item_id, 0)) + 1
			continue
		bulk["judged"] = int(bulk["judged"]) + 1
		var at_counter := maxi(roundi(qty * counter), 1)
		var on_board := int(deal["total_f"])
		if on_board == at_counter:
			bulk["same"] = int(bulk["same"]) + 1
		elif on_board > at_counter:
			(bulk["dearer"] as Array).append("%s %s %d %s: %df on the board, %df at the counter (%.3ff a unit)" % [
				SimClock.date_string_for_day(int(deal["day"])), settlement, qty, item_id, on_board, at_counter, counter])


static func _bulk_check(bulk: Dictionary) -> Dictionary:
	var dearer: Array = bulk["dearer"]
	var judged := int(bulk["judged"])
	var same := int(bulk["same"])
	return _mark(judged > 0 and dearer.is_empty(), "%d lots bought on the boards, %d compared: %d cheaper than the same at a counter, %d the same in whole farthings, %d dearer%s; a counter there sold out %s; no counter there sells %s" % [
		int(bulk["lots"]), judged, judged - same - dearer.size(), same, dearer.size(),
		"" if dearer.is_empty() else " (%s)" % "; ".join(dearer), _counts_text(bulk["sold_out"]), _counts_text(bulk["unmatched"])])


static func _counts_text(counts: Dictionary) -> String:
	var parts := PackedStringArray()
	var keys := counts.keys()
	keys.sort()
	for item_id: String in keys:
		parts.append("%s %d" % [item_id, int(counts[item_id])])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


# --- The cart ---------------------------------------------------------------------------------

## Every sample: each run's departure (by its scheduled hour, from a stop or a door: the cart
## notes the hour of the run it last left on), its passengers, the freight it carries for others,
## and, once a run's hour has passed with the cart still standing, what its household is doing.
static func _sample_cart(w: WorldState, cart: Dictionary) -> void:
	var last: Dictionary = cart["last"]
	var ids := w.carts.keys()
	ids.sort()
	for cart_id in ids:
		var c: Cart = w.carts[cart_id]
		var was: Dictionary = last.get(cart_id, {"hour": -1.0, "left": 0})
		var day := w.clock.day_index()
		if c.last_departure_hour >= 0.0 and c.last_departure_hour != float(was["hour"]):
			cart["trip"] = int(cart["trip"]) + 1
			(cart["departures"] as Dictionary)["%d|%.1f" % [day, c.last_departure_hour]] = w.clock.hour_of_day()
			var carried := false
			for s in c.inventory.stacks:
				if s.owner != c.owner_key() and s.item_id != "coin":
					var freight: Dictionary = cart["freight"]
					freight[s.item_id] = int(freight.get(s.item_id, 0)) + s.quantity
					carried = true
			if carried:
				cart["freight_runs"] = int(cart["freight_runs"]) + 1
		was["hour"] = c.last_departure_hour
		if c.at == "" and c.came_from != "":
			for pawn_id in c.passenger_ids:
				(cart["rides"] as Dictionary)["%d|%d" % [int(cart["trip"]), pawn_id]] = true
		var next := c.next_departure()
		var waits: Dictionary = cart["waits"]
		if not next.is_empty() and w.clock.hour_of_day() >= float(next[1]) + CART_LATE_HOURS:
			var key := "%d|%.1f" % [day, float(next[1])]
			if not waits.has(key):
				var doing := PackedStringArray()
				var h: Household = w.households.get(c.household_id)
				for pawn_id in (h.member_ids if h != null else PackedInt64Array()):
					var p: Pawn = w.people[pawn_id]
					doing.append("%s %s at %s" % [p.given_name, p.job if p.job != "" else "idle", w.settlement_at(p.tile)])
				waits[key] = ", ".join(doing)
		last[cart_id] = was


## At each day's end: whether the mule went unfed (the cart stood, by design).
static func _note_cart_day(w: WorldState, cart: Dictionary, day: int) -> void:
	for cart_id in w.carts:
		if not (w.carts[cart_id] as Cart).mule_fed:
			(cart["unfed_days"] as Dictionary)[day] = true


static func _cart_check(cart: Dictionary, name: String, days: int) -> Dictionary:
	match name:
		"cart: schedule":
			var departures: Dictionary = cart["departures"]
			var unfed: Dictionary = cart["unfed_days"]
			var waits: Dictionary = cart["waits"]
			var missed := PackedStringArray()
			var late := PackedStringArray()
			var worst := 0.0
			var due := 0
			for d in days:
				if unfed.has(d):
					continue
				for entry: Array in Cart.SCHEDULE:
					var key := "%d|%.1f" % [d, float(entry[1])]
					due += 1
					var why := " (%s)" % str(waits[key]) if waits.has(key) else ""
					if not departures.has(key):
						missed.append("%s %s from %s%s" % [SimClock.date_string_for_day(d), _clock_text(float(entry[1])), entry[0], why])
						continue
					var behind := float(departures[key]) - float(entry[1])
					worst = maxf(worst, behind)
					if behind > CART_LATE_HOURS:
						late.append("%s %s from %s +%.0f min%s" % [SimClock.date_string_for_day(d), _clock_text(float(entry[1])), entry[0],
							behind * 60.0, why])
			var listed := late.duplicate()
			listed.append_array(missed)
			return _mark(due > 0 and missed.is_empty() and late.is_empty(), "%d runs due, %d left, the latest %.0f min behind its hour; %d days the mule had no straw%s" % [
				due, due - missed.size(), worst * 60.0, unfed.size(),
				"" if listed.is_empty() else "; %d late and %d missed: %s" % [late.size(), missed.size(), "; ".join(listed)]])
		"cart: passengers":
			var rides: Dictionary = cart["rides"]
			var riders := {}
			for key: String in rides:
				riders[key.get_slice("|", 1)] = true
			return _mark(not rides.is_empty(), "%d rides by %d people in %d runs" % [rides.size(), riders.size(), int(cart["trip"])])
		"cart: freight":
			var freight: Dictionary = cart["freight"]
			var parts := PackedStringArray()
			var keys := freight.keys()
			keys.sort()
			for item_id: String in keys:
				parts.append("%d %s" % [int(freight[item_id]), item_id])
			return _mark(int(cart["freight_runs"]) > 0, "%d runs carried others' goods: %s" % [int(cart["freight_runs"]),
				", ".join(parts) if not parts.is_empty() else "nothing"])
	return {}


static func _clock_text(hour: float) -> String:
	return "%02d:%02d" % [floori(hour), roundi((hour - floori(hour)) * 60.0)]


func _parse_seeds(text: String) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(",", false):
		if part.contains("-"):
			for s in range(part.get_slice("-", 0).to_int(), part.get_slice("-", 1).to_int() + 1):
				out.append(s)
		else:
			out.append(part.to_int())
	return out
