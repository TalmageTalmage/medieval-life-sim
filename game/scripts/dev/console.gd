class_name DevConsole
extends RefCounted
## The dev console's commands (PLAN dev tools; step 8b): time, teleport, reputation, fire,
## drought, item spawns and a few more. run() takes one typed line and returns
## {"ok": bool, "text": String, "ui": Dictionary}; "ui" asks the game to move the camera,
## open the inspector, follow someone or change the speed ({"look": Vector2i, "inspect": ref,
## "follow": pawn id, "speed": index, "pause": bool}).
##
## Commands that change the world go through its own rules (the ledger for items, FireSystem
## for fire, JobSystem for stopping work) and are recorded: an event {"type": "dev", "command"}
## and the dev count stats["dev_commands"]. Items spawned are created with the ledger cause
## "dev_spawn". A world changed from the console no longer matches its twin, by design.
##
## Naming people: "this" (the person in the inspector), an id ("12" or "pawn:12"), a given
## name or a full name ("Ralph", "ralph carter"). Naming places: "x,y", "here" (the camera),
## "this" (what the inspector shows), a person, a household ("Baxter"), "hamlet" or "town".

const SPAWN_CAUSE := "dev_spawn"
const FIRE_CAUSE := "dev"
## `advance` runs on the game's thread, about 3 s a day of game time: longer runs belong to
## the headless sim.
const MAX_ADVANCE_DAYS := 10

const HELP := {
	"help": "help [command]: the commands, or one in full",
	"advance": "advance N[m|h|d]: run the world on N minutes, hours (the default) or days, now (up to 10 days; the window waits, about 3 s a day)",
	"until": "until hh:mm: run the world on to the next hh:mm",
	"pause": "pause: pause or unpause",
	"speed": "speed 1-100: run at 1x, 2x, 5x, 10x, 25x, 50x or 100x",
	"tp": "tp <who> <where>: move someone there at once, indoors or out (they drop what they were doing; not a carter driving on the road)",
	"look": "look <where>: point the camera there",
	"follow": "follow <who>: follow someone with the camera",
	"inspect": "inspect <who|where|ref>: open the inspector (e.g. inspect item:grain)",
	"rep": "rep <who> [faction] <N|+N|-N>: set or change someone's reputation (default: their own faction)",
	"fire": "fire <where>: set it alight; fire out [where]: put out one fire, or every fire",
	"drought": "drought <days>: no rain for that many days from today, and a dry spell at once; drought off: rain again from tomorrow",
	"spawn": "spawn <item> [amount] [to <who|household|where>]: create goods (in kg or pieces; default 1) in someone's hands, a household's stores, a station's pile or on the ground (default: what the inspector shows, else the ground under the camera). The ledger records them as dev_spawn",
	"kill": "kill <who>: they die (cause: dev)",
	"heal": "heal <who>: hunger, rest and health back to 100",
	"set": "set <who> hunger|rest|health <0-100> (health 0 kills, as kill does)",
	"overlay": "overlay <fertility|ownership|fire|light|paths|reputation|off>: show a map overlay (F4 steps through them)",
	"dashboard": "dashboard [hamlet|town]: open or close the economy dashboard (F6), or open it on a settlement",
	"hash": "hash: the world's state hash now",
	"theft": "theft [on|off]: whether NPCs steal food when starving (GDD §17; off until the balance pass, D28)",
	"pots": "pots [on|off]: whether pottage needs a pot (D39; on since the balance pass, D50)",
	"wants": "wants [on|off]: whether households keep §C3's wants (D30; on since the balance pass, D50) or Phase 1's comforts",
}


## Runs one command line. `context`: {"selected": the inspector's reference ("" if shut),
## "camera": the camera's tile}.
static func run(world: WorldState, line: String, context: Dictionary = {}) -> Dictionary:
	var words := _split(line.strip_edges())
	if words.is_empty():
		return _ok("")
	var command := words[0].to_lower()
	var args := words.slice(1)
	match command:
		"help", "?":
			return _help(args)
		"advance":
			return _advance(world, args)
		"until":
			return _until(world, args)
		"pause":
			return {"ok": true, "text": "", "ui": {"pause": true}}
		"speed":
			return _speed(args)
		"tp", "teleport":
			return _teleport(world, args, context)
		"look", "goto":
			return _look(world, args, context)
		"follow":
			return _follow(world, args, context)
		"inspect":
			return _inspect(world, args, context)
		"rep", "reputation":
			return _reputation(world, args, context)
		"fire":
			return _fire(world, args, context)
		"drought":
			return _drought(world, args, line)
		"spawn":
			return _spawn(world, args, context, line)
		"kill":
			return _kill(world, args, context, line)
		"heal":
			return _heal(world, args, context, line)
		"set":
			return _set_need(world, args, context, line)
		"overlay":
			if args.size() != 1 or not MapOverlay.MODES.has(args[0].to_lower()):
				return _usage("overlay")
			return {"ok": true, "text": "Overlay: %s" % args[0].to_lower(), "ui": {"overlay": args[0].to_lower()}}
		"dashboard":
			if args.is_empty():
				return {"ok": true, "text": "", "ui": {"dashboard": ""}}
			var which := args[0].to_lower()
			which = "hale_market" if which in ["town", "hale", "hale_market"] else which
			if not Inspector.settlements(world).has(which):
				return _usage("dashboard")
			return {"ok": true, "text": "", "ui": {"dashboard": which}}
		"theft":
			if args.is_empty():
				return _ok("NPC food theft is %s." % ("on" if world.npc_theft else "off"))
			if args.size() != 1 or not args[0].to_lower() in ["on", "off"]:
				return _usage("theft")
			world.npc_theft = args[0].to_lower() == "on"
			return _ok("NPC food theft %s." % ("on" if world.npc_theft else "off"))
		"pots":
			if args.is_empty():
				return _ok("Pots needed: %s." % ("on" if world.pots_needed else "off"))
			if args.size() != 1 or not args[0].to_lower() in ["on", "off"]:
				return _usage("pots")
			world.pots_needed = args[0].to_lower() == "on"
			return _ok("Pots needed: %s." % ("on" if world.pots_needed else "off"))
		"wants":
			if args.is_empty():
				return _ok("Wants: %s." % ("on" if world.wants else "off (the comforts)"))
			if args.size() != 1 or not args[0].to_lower() in ["on", "off"]:
				return _usage("wants")
			world.wants = args[0].to_lower() == "on"
			return _ok("Wants: %s." % ("on" if world.wants else "off (the comforts)"))
		"hash":
			return _ok("State hash %s at %s %s" % [StateHash.short(world.compute_hash()), world.clock.date_string(), world.clock.time_string()])
	return _fail("No command '%s'. Type help for the list." % command)


# --- Time ---------------------------------------------------------------------------------

static func _advance(world: WorldState, args: PackedStringArray) -> Dictionary:
	if args.size() != 1:
		return _usage("advance")
	var text := args[0].to_lower()
	var unit := "h"
	if text.ends_with("m") or text.ends_with("h") or text.ends_with("d"):
		unit = text.right(1)
		text = text.left(text.length() - 1)
	if not text.is_valid_float() or text.to_float() <= 0.0:
		return _usage("advance")
	var hours: float = text.to_float() * float({"m": 1.0 / 60.0, "h": 1.0, "d": 24.0}[unit])
	if hours > MAX_ADVANCE_DAYS * 24.0:
		return _fail("At most %d days at a time." % MAX_ADVANCE_DAYS)
	return _run_on(world, SimClock.hours_to_ticks(hours))


static func _until(world: WorldState, args: PackedStringArray) -> Dictionary:
	var parts := args[0].split(":") if args.size() == 1 else PackedStringArray()
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return _usage("until")
	var target := (parts[0].to_int() * 60 + parts[1].to_int()) * SimClock.TICKS_PER_HOUR / 60
	if target < 0 or target >= SimClock.TICKS_PER_DAY:
		return _usage("until")
	var ticks := posmod(target - world.clock.tick_of_day(), SimClock.TICKS_PER_DAY)
	return _run_on(world, ticks if ticks > 0 else SimClock.TICKS_PER_DAY)


static func _run_on(world: WorldState, ticks: int) -> Dictionary:
	var started := Time.get_ticks_msec()
	world.run_ticks(ticks)
	return _ok("Ran on %s to %s %s (%.1f s)" % [_duration(ticks), world.clock.date_string(), world.clock.time_string(),
		(Time.get_ticks_msec() - started) / 1000.0])


static func _speed(args: PackedStringArray) -> Dictionary:
	var wanted := args[0].trim_suffix("x").to_float() if args.size() == 1 else 0.0
	var index := SimRunner.SPEEDS.find(wanted)
	if index < 0:
		return _usage("speed")
	return {"ok": true, "text": "Speed %dx" % int(wanted), "ui": {"speed": index}}


# --- People and places -------------------------------------------------------------------

static func _teleport(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.size() < 2:
		return _usage("tp")
	var who := find_person(world, args[0], context)
	if who.has("error"):
		return _fail(who["error"])
	var where := find_place(world, " ".join(args.slice(1)), context)
	if where.has("error"):
		return _fail(where["error"])
	var p: Pawn = who["pawn"]
	var tile: Vector2i = where["tile"]
	if not p.alive:
		return _fail("%s is dead." % p.full_name())
	if not can_stand(world, tile):
		return _fail("Nobody can stand at %s." % _tile_text(tile))
	# A passenger gets off where the cart is (stopping the ride does that); the driver can't
	# leave the cart on the road.
	var cart := CartSystem.riding(world, p)
	if cart != null and cart.driver_id == p.id and cart.at == "":
		return _fail("%s is driving the cart on the road; try again once it stops." % p.full_name())
	JobSystem.abort(world, p)
	p.tile = tile
	p.move_next = tile
	p.move_progress = 0.0
	_record(world, "tp %s %s" % [p.id, _tile_text(tile)])
	return {"ok": true, "text": "%s is now at %s" % [p.full_name(), _tile_text(tile)], "ui": {"look": tile}}


## Whether a person can stand on a tile: one that can be walked outdoors, or any floor tile
## inside a building (the outdoor pathfinder counts buildings as solid).
static func can_stand(world: WorldState, tile: Vector2i) -> bool:
	return world.map.tile_in_bounds(tile) and (world.pathfinder().is_walkable(tile) or world.building_at(tile) != null)


static func _look(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.is_empty():
		return _usage("look")
	var where := find_place(world, " ".join(args), context)
	if where.has("error"):
		return _fail(where["error"])
	return {"ok": true, "text": "Looking at %s" % _tile_text(where["tile"]), "ui": {"look": where["tile"]}}


static func _follow(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.size() != 1 and args.size() != 2:
		return _usage("follow")
	var who := find_person(world, " ".join(args), context)
	if who.has("error"):
		return _fail(who["error"])
	var p: Pawn = who["pawn"]
	return {"ok": true, "text": "Following %s" % p.full_name(), "ui": {"follow": p.id}}


static func _inspect(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.is_empty():
		return _usage("inspect")
	var text := " ".join(args)
	if text.contains(":") and not Inspector.inspect(world, text).begins_with("Nothing is called"):
		return {"ok": true, "text": "", "ui": {"inspect": text}}
	var who := find_person(world, text, context)
	if not who.has("error"):
		return {"ok": true, "text": "", "ui": {"inspect": "pawn:%d" % (who["pawn"] as Pawn).id}}
	var where := find_place(world, text, context)
	if where.has("error"):
		return _fail(where["error"])
	var found := Inspector.targets_at(world, where["tile"])
	if found.is_empty():
		return _fail("Nothing to inspect there.")
	return {"ok": true, "text": "", "ui": {"inspect": found[0]}}


static func _reputation(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.size() < 2 or args.size() > 3:
		return _usage("rep")
	var who := find_person(world, args[0], context)
	if who.has("error"):
		return _fail(who["error"])
	var p: Pawn = who["pawn"]
	var faction_id := args[1] if args.size() == 3 else p.faction_id
	if not world.factions.has(faction_id):
		return _fail("No faction '%s' (there is: %s)." % [faction_id, ", ".join(PackedStringArray(world.factions.keys()))])
	var amount := args[args.size() - 1]
	if not amount.is_valid_int():
		return _usage("rep")
	var before := int(p.faction_rep.get(faction_id, 0))
	var after := before + amount.to_int() if amount.begins_with("+") or amount.begins_with("-") else amount.to_int()
	after = clampi(after, -100, 100)
	p.faction_rep[faction_id] = after
	_record(world, "rep %d %s %d" % [p.id, faction_id, after])
	return _ok("%s's reputation with %s: %d -> %d" % [p.full_name(), (world.factions[faction_id] as Faction).display_name, before, after])


static func _kill(world: WorldState, args: PackedStringArray, context: Dictionary, line: String) -> Dictionary:
	if args.is_empty():
		return _usage("kill")
	var who := find_person(world, " ".join(args), context)
	if who.has("error"):
		return _fail(who["error"])
	var p: Pawn = who["pawn"]
	if not p.alive:
		return _fail("%s is already dead." % p.full_name())
	JobSystem.abort(world, p)
	world.kill(p, "dev")
	_record(world, line)
	return _ok("%s is dead." % p.full_name())


static func _heal(world: WorldState, args: PackedStringArray, context: Dictionary, line: String) -> Dictionary:
	if args.is_empty():
		return _usage("heal")
	var who := find_person(world, " ".join(args), context)
	if who.has("error"):
		return _fail(who["error"])
	var p: Pawn = who["pawn"]
	if not p.alive:
		return _fail("%s is dead." % p.full_name())
	p.hunger = 100.0
	p.rest = 100.0
	p.health = 100.0
	_record(world, line)
	return _ok("%s: hunger, rest and health 100" % p.full_name())


static func _set_need(world: WorldState, args: PackedStringArray, context: Dictionary, line: String) -> Dictionary:
	if args.size() != 3 or not args[1].to_lower() in ["hunger", "rest", "health"] or not args[2].is_valid_float():
		return _usage("set")
	var who := find_person(world, args[0], context)
	if who.has("error"):
		return _fail(who["error"])
	var p: Pawn = who["pawn"]
	if not p.alive:
		return _fail("%s is dead." % p.full_name())
	var value := clampf(args[2].to_float(), 0.0, 100.0)
	if args[1].to_lower() == "health" and value <= 0.0:
		return _kill(world, PackedStringArray([str(p.id)]), context, line)
	p.set(args[1].to_lower(), value)
	_record(world, line)
	return _ok("%s: %s %.0f" % [p.full_name(), args[1].to_lower(), value])


# --- Fire and weather ----------------------------------------------------------------------

static func _fire(world: WorldState, args: PackedStringArray, context: Dictionary) -> Dictionary:
	if args.is_empty():
		return _usage("fire")
	if args[0].to_lower() == "out":
		var tiles: Array = world.fires.keys()
		if args.size() > 1:
			var where := find_place(world, " ".join(args.slice(1)), context)
			if where.has("error"):
				return _fail(where["error"])
			tiles = [where["tile"]] if world.fires.has(where["tile"]) else []
		if tiles.is_empty():
			return _fail("Nothing is burning there." if args.size() > 1 else "Nothing is burning.")
		for tile: Vector2i in tiles:
			FireSystem.douse(world, tile, INF)
		_record(world, "fire out %s" % (" ".join(args.slice(1)) if args.size() > 1 else "all"))
		return _ok("Put out %d burning tile%s" % [tiles.size(), "" if tiles.size() == 1 else "s"])
	var at := find_place(world, " ".join(args), context)
	if at.has("error"):
		return _fail(at["error"])
	var tile: Vector2i = at["tile"]
	if world.fires.has(tile):
		return _fail("%s is already burning." % _tile_text(tile))
	if not FireSystem.ignite(world, tile, FIRE_CAUSE):
		return _fail("Nothing at %s would burn." % _tile_text(tile))
	_record(world, "fire %s" % _tile_text(tile))
	return {"ok": true, "text": "Set %s alight (%s)" % [_tile_text(tile), (world.fires[tile] as Dictionary)["kind"]], "ui": {"look": tile}}


static func _drought(world: WorldState, args: PackedStringArray, line: String) -> Dictionary:
	if args.size() != 1:
		return _usage("drought")
	var days := 0
	if args[0].to_lower() != "off":
		if not args[0].is_valid_int() or args[0].to_int() <= 0:
			return _usage("drought")
		days = args[0].to_int()
	world.weather.start_drought(world.clock.tick, days)
	_record(world, line)
	if days == 0:
		return _ok("The drought ends: rain can come again from tomorrow.")
	return _ok("No rain before day %d; the dry spell starts now (dry day %d)." % [world.weather.drought_until + 1, world.weather.dry_days])


# --- Items ---------------------------------------------------------------------------------

static func _spawn(world: WorldState, args: PackedStringArray, context: Dictionary, line: String) -> Dictionary:
	if args.is_empty():
		return _usage("spawn")
	var d := world.content.item(args[0].to_lower())
	if d == null:
		return _fail("No item '%s'. Items: %s" % [args[0], ", ".join(_item_ids(world))])
	var rest := args.slice(1)
	var amount := 1.0
	var unit_scale := d.units_per_display_unit()
	if not rest.is_empty() and rest[0].to_lower() != "to":
		var text := rest[0].to_lower()
		if text.ends_with("kg"):
			text = text.trim_suffix("kg")
		elif text.ends_with("g") and unit_scale > 1.0:
			text = text.trim_suffix("g")
			unit_scale = 1.0
		if not text.is_valid_float() or text.to_float() <= 0.0:
			return _usage("spawn")
		amount = text.to_float()
		rest = rest.slice(1)
	var qty := roundi(amount * unit_scale)
	if qty <= 0:
		return _fail("That's less than one %s." % ("gram" if d.units_per_display_unit() > 1.0 else "piece"))
	var target := {}
	if not rest.is_empty():
		if rest[0].to_lower() != "to" or rest.size() < 2:
			return _usage("spawn")
		target = _receiver(world, " ".join(rest.slice(1)), context)
	else:
		target = _receiver(world, "this", context) if str(context.get("selected", "")) != "" else {}
		if target.is_empty() or target.has("error"):
			target = _receiver(world, "here", context)
	if target.has("error"):
		return _fail(target["error"])
	var inv: Inventory = target["inventory"]
	world.create_items(inv, d.id, qty, str(target["owner"]), SPAWN_CAUSE)
	_record(world, line)
	return _ok("Spawned %s %s, owned by %s, in %s (ledger: %s)" % [d.format_quantity(qty), d.display_name.to_lower(),
		Inspector.owner_name(world, str(target["owner"])), target["label"], SPAWN_CAUSE])


## Where spawned goods go, and whose they are: {"inventory", "owner", "label"} or {"error"}.
static func _receiver(world: WorldState, text: String, context: Dictionary) -> Dictionary:
	var lowered := text.to_lower()
	if lowered == "this":
		var ref := str(context.get("selected", ""))
		var kind := ref.get_slice(":", 0)
		var id := ref.get_slice(":", 1).to_int()
		if kind == "household" and world.households.has(id):
			var h: Household = world.households[id]
			return {"inventory": h.stores, "owner": h.owner_key(), "label": "the %s household's stores" % h.name}
		if kind == "station" and world.stations.has(id):
			var s: Station = world.stations[id]
			return {"inventory": s.pile, "owner": world.ownership.owner_of(s.subject()),
				"label": "the %s's pile" % world.content.workstation(s.def_id).display_name.to_lower()}
		if kind == "cart" and world.carts.has(id):
			var c: Cart = world.carts[id]
			return {"inventory": c.inventory, "owner": Ownership.household(c.household_id), "label": "the cart"}
	var who := find_person(world, text, context)
	if not who.has("error"):
		var p: Pawn = who["pawn"]
		return {"inventory": p.inventory, "owner": p.owner_key(), "label": "%s's hands" % p.full_name()}
	var h := _household_named(world, lowered)
	if h != null:
		return {"inventory": h.stores, "owner": h.owner_key(), "label": "the %s household's stores" % h.name}
	var where := find_place(world, text, context)
	if where.has("error"):
		return where
	var tile: Vector2i = where["tile"]
	var s := world.station_at(tile)
	if s != null:
		return {"inventory": s.pile, "owner": world.ownership.owner_of(s.subject()),
			"label": "the %s's pile" % world.content.workstation(s.def_id).display_name.to_lower()}
	if not world.map.tile_in_bounds(tile):
		return {"error": "%s is off the map." % _tile_text(tile)}
	return {"inventory": world.ground_at(tile, true), "owner": Ownership.NOBODY, "label": "the ground at %s" % _tile_text(tile)}


# --- Finding people and places -------------------------------------------------------------

## A person from what was typed: {"pawn"} or {"error"}.
static func find_person(world: WorldState, text: String, context: Dictionary = {}) -> Dictionary:
	var lowered := text.strip_edges().to_lower()
	if lowered == "this" or lowered == "it":
		var ref := str(context.get("selected", ""))
		if ref.begins_with("pawn:") and world.people.has(ref.get_slice(":", 1).to_int()):
			return {"pawn": world.people[ref.get_slice(":", 1).to_int()]}
		return {"error": "The inspector isn't showing a person."}
	var id_text := lowered.trim_prefix("pawn:")
	if id_text.is_valid_int():
		var p: Pawn = world.people.get(id_text.to_int())
		return {"pawn": p} if p != null else {"error": "Nobody has the id %s." % id_text}
	var found: Array[Pawn] = []
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.full_name().to_lower() == lowered or p.given_name.to_lower() == lowered:
			found.append(p)
	if found.size() == 1:
		return {"pawn": found[0]}
	if found.is_empty():
		return {"error": "Nobody called '%s'." % text}
	var names := PackedStringArray()
	for p in found:
		names.append("%s (%d)" % [p.full_name(), p.id])
	return {"error": "Several are called '%s': %s. Use the full name or the id." % [text, ", ".join(names)]}


## A tile from what was typed: {"tile"} or {"error"}.
static func find_place(world: WorldState, text: String, context: Dictionary = {}) -> Dictionary:
	var lowered := text.strip_edges().to_lower()
	var parts := lowered.replace(" ", "").split(",")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		var tile := Vector2i(parts[0].to_int(), parts[1].to_int())
		return {"tile": tile} if world.map.tile_in_bounds(tile) else {"error": "%s is off the map." % _tile_text(tile)}
	match lowered:
		"here":
			var camera: Vector2 = context.get("camera", Vector2(world.plan.hamlet_center))
			return {"tile": Vector2i(roundi(camera.x), roundi(camera.y))}
		"this":
			var ref := str(context.get("selected", ""))
			var id := ref.get_slice(":", 1).to_int()
			if ref.begins_with("household:") and world.households.has(id):
				return {"tile": (world.households[id] as Household).home_tile}
			if ref.begins_with("building:") and world.buildings.has(id):
				return {"tile": (world.buildings[id] as Building).door_inside}
			var area := Inspector.area_of(world, ref)
			if area.size == Vector2i.ZERO:
				return {"error": "The inspector isn't showing a place."}
			return {"tile": area.position}
		"hamlet":
			return {"tile": world.plan.hamlet_center}
		"town", "hale_market", "hale market":
			return {"tile": world.plan.town_square.get_center()}
	var who := find_person(world, lowered, context)
	if not who.has("error"):
		return {"tile": (who["pawn"] as Pawn).tile}
	var h := _household_named(world, lowered)
	if h != null:
		return {"tile": h.home_tile}
	return {"error": "No place '%s' (try x,y, here, this, hamlet, town, a person or a household)." % text}


static func _household_named(world: WorldState, lowered: String) -> Household:
	var wanted := lowered.trim_prefix("the ").trim_suffix(" household").trim_suffix("s")
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.name.to_lower() == wanted or h.name.to_lower() == lowered:
			return h
	return null


# --- Helpers --------------------------------------------------------------------------------

## Records a command that changed the world: an event and the dev count.
static func _record(world: WorldState, command: String) -> void:
	world.record_event({"type": "dev", "command": command})
	world.stats["dev_commands"] = int(world.stats.get("dev_commands", 0)) + 1


static func _help(args: PackedStringArray) -> Dictionary:
	if args.size() == 1 and HELP.has(args[0].to_lower()):
		return _ok(str(HELP[args[0].to_lower()]))
	var names := PackedStringArray(HELP.keys())
	return _ok("Commands: %s. help <command> for one in full. People: this, an id or a name; places: x,y, here, this, hamlet, town, a person or a household." % ", ".join(names))


static func _usage(command: String) -> Dictionary:
	return _fail("Usage: " + str(HELP[command]))


static func _item_ids(world: WorldState) -> PackedStringArray:
	var out := PackedStringArray(world.content.items.keys())
	out.sort()
	return out


static func _duration(ticks: int) -> String:
	var minutes := roundi(ticks * SimClock.GAME_SECONDS_PER_TICK / 60.0)
	if minutes < 60:
		return "%d min" % minutes
	if minutes % (24 * 60) == 0:
		return "%d days" % (minutes / (24 * 60))
	return "%.1f h" % (minutes / 60.0)


static func _tile_text(tile: Vector2i) -> String:
	return "%d,%d" % [tile.x, tile.y]


## Words, with "quoted parts" kept together.
static func _split(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var current := ""
	var quoted := false
	for ch in line:
		if ch == "\"":
			quoted = not quoted
		elif ch == " " and not quoted:
			if current != "":
				out.append(current)
			current = ""
		else:
			current += ch
	if current != "":
		out.append(current)
	return out


static func _ok(text: String) -> Dictionary:
	return {"ok": true, "text": text, "ui": {}}


static func _fail(text: String) -> Dictionary:
	return {"ok": false, "text": text, "ui": {}}
