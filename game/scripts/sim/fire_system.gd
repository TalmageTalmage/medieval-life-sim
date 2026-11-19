class_name FireSystem
extends SimSystem
## Fire (GDD §39), a step every STEP_TICKS (36 in-game seconds).
##
##   What burns (flammability): a building's thatch roof 0.9 (every building but the manor,
##     whose roof is slate and walls stone); a straw pile 1.0; grain lying in the open 0.5;
##     grass, meadow, pasture, a field with a crop and forest floor 0.6 when dry, 0.1 when
##     wet (rain today or yesterday). Yards, roads, the square, ploughed fields and water
##     don't burn, nor a tile that burned out in the last BURNT_DAYS days.
##   Burning: a tile catches at intensity 0.3, grows by 0.15 a step to 1, and burns its
##     fuel down (thatch 40 minutes, straw 10, grain 30, a tree 60, grass 5); with a quarter
##     of its fuel left it dies down. Rain lowers intensity by 0.25 a step, more than it grows.
##   Spread: each step a burning tile may set each of its 8 neighbors alight, with chance
##     flammability x intensity x wind bias x (1 - wetness) x SPREAD (x0.7 diagonally).
##     The wind bias is 1 + its strength downwind, 1 - half its strength upwind; wetness is
##     0.8 while it rains.
##   Burned out: the goods on the tile burn (its ground, the piles of stations on it, and a
##     household's stores kept there), all but coin and metal (the ledger's cause "fire");
##     its crop, tree and deadwood are gone. A building with most of its tiles burned out
##     is burned (it stays so until Phase 3).
##   People: someone on a burning tile is hurt (FIRE_DAMAGE x intensity a step) and dies
##     of it at 0 health.
##   How fires start: a spark from a lit hearth, oven or forge (0.02% an hour each, x3 in a
##     dry spell, x(1 + wind strength)) sets its tile alight; a lightning strike (storm days)
##     hits a random tile; a lit torch dropped on the ground (its carrier collapses or dies)
##     sets its tile alight with a 25% chance each in-game minute; and someone can set a tile
##     alight with a lit torch (the set_alight action).
## Fires are visited in tile order and draw from their own random stream.

const STEP_TICKS := 10
const IGNITE_INTENSITY := 0.3
const GROW_PER_STEP := 0.15
const DIE_DOWN := 0.8
const RAIN_DOUSE := 0.25
const OUT_BELOW := 0.05
const SPREAD := 0.06
const DIAGONAL_SPREAD := 0.7
const RAIN_WETNESS := 0.8
const FIRE_DAMAGE := 3.0
const BURNT_DAYS := 4
## A building with this share of its tiles burned out is burned.
const BURNED_SHARE := 0.6
const SPARK_PER_HOUR := 0.0002
const DRY_SPELL_SPARKS := 3.0
## A dropped torch lights its tile with this chance each in-game minute.
const DROPPED_TORCH_PER_MINUTE := 0.25
## Flammability and minutes of fuel of what burns.
const KINDS := {
	"thatch": {"flammability": 0.9, "minutes": 40.0},
	"straw": {"flammability": 1.0, "minutes": 10.0},
	"grain": {"flammability": 0.5, "minutes": 30.0},
	"tree": {"flammability": 0.6, "minutes": 60.0},
	"grass": {"flammability": 0.6, "minutes": 5.0},
}
const WET_GRASS := 0.1
const ROOF_FLAMMABILITY := {"thatch": 0.9, "slate": 0.0}
const WALL_FLAMMABILITY := {"timber": 0.5, "stone": 0.0}
## Goods a fire leaves: coin and metal.
const FIREPROOF := ["coin", "iron_bar", "axe", "sickle", "knife"]
const CAUSE := "fire"
const NEIGHBORS := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]


func get_id() -> StringName:
	return &"fire"


func run(world: WorldState, tick: int) -> void:
	_lightning(world, tick)
	if tick % SimClock.TICKS_PER_HOUR == 0:
		_sparks(world)
		dry_out(world, tick)
	if not world.dropped_torches.is_empty():
		_dropped_torches(world, tick)
	if not world.fires.is_empty():
		step(world, tick)
		raise_alarms(world, tick)
	if not world.alarms.is_empty():
		_end_alarms(world)


# --- What burns --------------------------------------------------------------------------

## What would burn on a tile now ("thatch", "straw", "grain", "tree", "grass"), or "".
static func kind_at(world: WorldState, tile: Vector2i) -> String:
	if world.burnt.has(tile) and world.clock.day_index() - int(world.burnt[tile]) < BURNT_DAYS:
		return ""
	var b := world.building_at(tile)
	if b != null:
		if b.burned:
			return ""
		var def := world.content.building(b.def_id)
		var f := maxf(float(ROOF_FLAMMABILITY.get(def.roof_material, 0.0)), float(WALL_FLAMMABILITY.get(def.wall_material, 0.0)))
		return "thatch" if f > 0.0 else ""
	if _pile_has(world, tile, "straw"):
		return "straw"
	if _pile_has(world, tile, "grain"):
		return "grain"
	if world.trees.has(tile):
		return "tree"
	match world.map.get_terrain(tile):
		Terrain.GRASS, Terrain.MEADOW, Terrain.PASTURE, Terrain.FOREST:
			return "grass"
		Terrain.FIELD:
			return "grass" if world.crops.has(tile) else ""
	return ""


## How readily a tile catches (0-1); grass and the like burn far less when wet.
static func flammability(world: WorldState, tile: Vector2i) -> float:
	var kind := kind_at(world, tile)
	if kind == "":
		return 0.0
	var f := float(KINDS[kind]["flammability"])
	if kind == "grass" and _ground_wet(world):
		f = WET_GRASS
	if world.soaked.has(tile) and int(world.soaked[tile]) > world.clock.tick:
		f = minf(f, WET_GRASS)
	return f


## Wet ground: rain today (once it has begun) or yesterday.
static func _ground_wet(world: WorldState) -> bool:
	var w := world.weather
	return (w.rains_today() and world.clock.tick >= w.rain_from) or w.dry_days == 1


## Tiles soaked by the bucket line dry out after SOAKED_HOURS, and a burned-out tile is
## forgotten once it can burn again (BURNT_DAYS).
static func dry_out(world: WorldState, tick: int) -> void:
	for tile: Vector2i in world.soaked.keys():
		if int(world.soaked[tile]) <= tick:
			world.soaked.erase(tile)
	var day := world.clock.day_index()
	for tile: Vector2i in world.burnt.keys():
		if day - int(world.burnt[tile]) >= BURNT_DAYS:
			world.burnt.erase(tile)


static func _pile_has(world: WorldState, tile: Vector2i, item_id: String) -> bool:
	var g := world.ground_at(tile)
	if g != null and g.count(item_id) > 0:
		return true
	var s := world.station_at(tile)
	return s != null and s.pile.count(item_id) > 0


static func is_burning(world: WorldState, tile: Vector2i) -> bool:
	return world.fires.has(tile)


## Sets a tile alight if anything on it burns. Returns whether it caught.
static func ignite(world: WorldState, tile: Vector2i, cause: String = "") -> bool:
	if world.fires.has(tile):
		return false
	var kind := kind_at(world, tile)
	if kind == "":
		return false
	var steps := maxi(roundi(float(KINDS[kind]["minutes"]) * 60.0 / SimClock.GAME_SECONDS_PER_TICK / STEP_TICKS), 1)
	world.fires[tile] = {"kind": kind, "intensity": IGNITE_INTENSITY, "fuel": steps, "full": steps}
	if cause != "":
		world.record_event({"type": "fire", "cause": cause, "tile": tile, "kind": kind})
	world.stats["tiles_caught"] = int(world.stats.get("tiles_caught", 0)) + 1
	return true


# --- Burning -------------------------------------------------------------------------------

## One fire step: every burning tile burns down, may spread, and hurts whoever stands on it.
static func step(world: WorldState, tick: int) -> void:
	var rng := world.rng.stream("fire")
	var raining := world.weather.is_raining(tick)
	var wetness := RAIN_WETNESS if raining else 0.0
	var toward := Vector2(world.weather.wind_toward()).normalized()
	var wind := world.weather.wind_strength
	var tiles := world.fires.keys()
	tiles.sort()
	var catching: Array[Vector2i] = []
	var out: Array[Vector2i] = []
	for tile: Vector2i in tiles:
		var f: Dictionary = world.fires[tile]
		var intensity := float(f["intensity"])
		f["fuel"] = int(f["fuel"]) - 1
		if int(f["fuel"]) * 4 > int(f["full"]):
			intensity = minf(intensity + GROW_PER_STEP, 1.0)
		else:
			intensity *= DIE_DOWN
		if raining:
			intensity -= RAIN_DOUSE
		f["intensity"] = intensity
		if int(f["fuel"]) <= 0 or intensity < OUT_BELOW:
			out.append(tile)
			continue
		for d: Vector2i in NEIGHBORS:
			var n: Vector2i = tile + d
			if world.fires.has(n) or not world.map.tile_in_bounds(n):
				continue
			var fl := flammability(world, n)
			if fl > 0.0 and rng.randf() < spread_chance(fl, intensity, d, toward, wind, wetness):
				catching.append(n)
		for pawn_id in world.people_ids():
			var p: Pawn = world.people[pawn_id]
			if p.alive and p.tile == tile:
				p.health -= FIRE_DAMAGE * intensity
				if p.health <= 0.0:
					drop_torch(world, p)
					world.kill(p, "fire")
	for tile in out:
		var f: Dictionary = world.fires[tile]
		world.fires.erase(tile)
		# Put out (by rain) with most of its fuel left, it can burn again; otherwise it's burned out.
		if int(f["fuel"]) <= 0 or int(f["fuel"]) * 2 < int(f["full"]):
			burn_out(world, tile)
	for tile in catching:
		ignite(world, tile)


## The chance a tile burning at `intensity` sets its neighbor `d` away alight in a step:
## flammability x intensity x wind bias x (1 - wetness) x SPREAD (x0.7 diagonally). The wind
## bias is 1 + its strength straight downwind and 1 - half its strength straight upwind.
static func spread_chance(fl: float, intensity: float, d: Vector2i, toward: Vector2, wind: float, wetness: float) -> float:
	var bias := 1.0
	if wind > 0.0:
		var along := Vector2(d).normalized().dot(toward)
		bias = 1.0 + wind * along if along >= 0.0 else 1.0 + 0.5 * wind * along
	return fl * intensity * bias * (1.0 - wetness) * SPREAD * (DIAGONAL_SPREAD if d.x != 0 and d.y != 0 else 1.0)


## What a burned-out tile loses: the goods there, its crop, tree and deadwood; and its
## building, once most of it has burned.
static func burn_out(world: WorldState, tile: Vector2i) -> void:
	world.burnt[tile] = world.clock.day_index()
	world.stats["tiles_burned"] = int(world.stats.get("tiles_burned", 0)) + 1
	var g := world.ground_at(tile)
	if g != null:
		_burn_goods(world, g)
		if g.stacks.is_empty():
			world.ground.erase(tile)
	var s := world.station_at(tile)
	if s != null:
		_burn_goods(world, s.pile)
		s.batch = {}
	var household_ids := world.households.keys()
	household_ids.sort()
	for household_id in household_ids:
		var h: Household = world.households[household_id]
		if h.home_tile == tile:
			_burn_goods(world, h.stores)
	world.crops.erase(tile)
	world.trees.erase(tile)
	world.deadwood.erase(tile)
	var b := world.building_at(tile)
	if b != null and not b.burned:
		var burned := 0
		for y in range(b.rect.position.y, b.rect.end.y):
			for x in range(b.rect.position.x, b.rect.end.x):
				if world.burnt.has(Vector2i(x, y)):
					burned += 1
		if burned >= ceili(b.rect.get_area() * BURNED_SHARE):
			b.burned = true
			world.record_event({"type": "burned", "building": b.id, "def": b.def_id})


static func _burn_goods(world: WorldState, inv: Inventory) -> void:
	for stack in inv.stacks.duplicate():
		if not FIREPROOF.has(stack.item_id):
			world.destroy_items(inv, stack, stack.quantity, CAUSE)


# --- How fires start -------------------------------------------------------------------------

static func _sparks(world: WorldState) -> void:
	var rng := world.rng.stream("fire")
	var chance := SPARK_PER_HOUR * (DRY_SPELL_SPARKS if world.weather.is_dry_spell() else 1.0) \
		* (1.0 + world.weather.wind_strength)
	for def_id in world.content.light_stations():
		var def := world.content.workstation(def_id)
		for s in world.stations_of(def_id):
			if s.is_lit(def) and rng.randf() < chance:
				ignite(world, s.tile, "spark from the %s" % def.display_name.to_lower())


static func _lightning(world: WorldState, tick: int) -> void:
	for strike in world.weather.strikes:
		if strike > tick - STEP_TICKS and strike <= tick:
			var rng := world.rng.stream("fire")
			var tile := Vector2i(rng.randi_range(0, world.plan.width - 1), rng.randi_range(0, world.plan.height - 1))
			world.record_event({"type": "lightning", "tile": tile})
			var wet := RAIN_WETNESS if world.weather.is_raining(tick) else 0.0
			if rng.randf() < flammability(world, tile) * (1.0 - wet):
				ignite(world, tile, "lightning")


static func _dropped_torches(world: WorldState, tick: int) -> void:
	var rng := world.rng.stream("fire")
	var minutes := STEP_TICKS * SimClock.GAME_SECONDS_PER_TICK / 60.0
	var chance := 1.0 - pow(1.0 - DROPPED_TORCH_PER_MINUTE, minutes)
	var tiles := world.dropped_torches.keys()
	tiles.sort()
	for tile: Vector2i in tiles:
		if tick >= int(world.dropped_torches[tile]):
			world.dropped_torches.erase(tile)
		elif rng.randf() < chance and ignite(world, tile, "dropped torch"):
			world.dropped_torches.erase(tile)


## A lit torch falls from the hand (its carrier collapses or dies) and lies burning where it fell.
static func drop_torch(world: WorldState, p: Pawn) -> void:
	if not p.has_lit_torch(world.clock.tick):
		return
	world.dropped_torches[p.tile] = maxi(int(world.dropped_torches.get(p.tile, 0)), p.torch_until)
	p.torch_until = 0


## Someone sets a tile alight with the lit torch in their hand. "" or why not. Burning a
## building or a field not their own is arson, recorded with whoever saw it.
static func set_alight(world: WorldState, p: Pawn, tile: Vector2i) -> String:
	if not p.has_lit_torch(world.clock.tick):
		return "no lit torch"
	if not JobSystem.near(p.tile, tile):
		return "not next to it"
	var owner := ""
	var b := world.building_at(tile)
	if b != null:
		owner = world.ownership.owner_of(b.subject())
	elif world.fields.has(tile):
		owner = str(world.fields[tile])
	if not ignite(world, tile, "set alight"):
		return "nothing there burns"
	if owner != "" and not world.ownership.belongs_to(p, owner):
		world.record_crime(p, "arson", owner)
	return ""


## The burning tiles' light (GDD §38: a burning tile lights 4 tiles round).
const LIGHT_RADIUS := 4.0


# --- Keeping clear ---------------------------------------------------------------------------

## Whether someone is in danger from fire: on a burning tile, or inside a building that's
## burning. (Beside one is where the bucket line stands.)
static func in_danger(world: WorldState, p: Pawn) -> bool:
	if world.fires.is_empty() or not p.alive:
		return false
	if world.fires.has(p.tile):
		return true
	var b := world.building_at(p.tile)
	return b != null and building_burning(world, b)


static func building_burning(world: WorldState, b: Building) -> bool:
	for tile: Vector2i in world.fires:
		if b.contains(tile):
			return true
	return false


## A safe place to go from a tile: out of the building through its door and a few steps
## on, or a few tiles away from the nearest fire outdoors. (-1, -1) if there's none.
static func safe_spot(world: WorldState, from: Vector2i) -> Vector2i:
	var b := world.building_at(from)
	var start := from
	var away := Vector2.ZERO
	if b != null:
		start = b.door_outside
		away = Vector2(b.door_outside - b.door_inside)
	else:
		var nearest := Vector2i(-1, -1)
		var best := INF
		for tile: Vector2i in world.fires:
			var d := Vector2(tile).distance_squared_to(Vector2(from))
			if d < best:
				best = d
				nearest = tile
		if nearest.x >= 0:
			away = Vector2(from - nearest)
	if away.length_squared() < 0.01:
		away = Vector2(0, 1)
	away = away.normalized()
	for turn: float in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, PI]:
		var dir := away.rotated(turn)
		for dist: int in [5, 3]:
			var tile := start + Vector2i(roundi(dir.x * dist), roundi(dir.y * dist))
			if world.building_at(tile) == null and world.pathfinder().is_walkable(tile) and not _near_fire(world, tile):
				return tile
	return start if world.pathfinder().is_walkable(start) else Vector2i(-1, -1)


static func _near_fire(world: WorldState, tile: Vector2i) -> bool:
	for d: Vector2i in NEIGHBORS + [Vector2i.ZERO]:
		if world.fires.has(tile + d):
			return true
	return false



# --- The alarm and the bucket line (GDD §37, §39) ----------------------------------------------
##   The alarm: anyone awake who sees a fire raises the alarm (a fire in a building burns in its
##     roof, so it's seen from outdoors as well as from inside). Everyone within ALARM_RANGE
##     tiles hears it, and sleepers wake. It lasts while any fire within that range burns.
##   The bucket line: adults (14 to OLD_AGE) who hear it fight the fire. Each needs a bucket,
##     the household's (unless that home is the one burning) or one of the well's, and joins the
##     line from the well nearest the fire to it: the first stands by the fire, the others every
##     LINE_SPACING tiles back toward the well. Each bucket in the line brings water once every
##     LINE_DRAW_TICKS (drawing it) plus LINE_PASS_TICKS a tile from the well, there and back
##     (passed hand to hand), thrown on the weakest burning tile within HEAD_RANGE of the head
##     of the line that a bucket reaches from outdoors (THROW_REACH): each takes BUCKET_DOUSE
##     off the tile's intensity. No line is longer than
##     LINE_MAX tiles. Children and the old keep clear.
##   Soaked: a tile put out with water burns no better than wet grass for SOAKED_HOURS.
##   Help: a household thinks HELP_OPINION better of each person who fights its house fire
##     (once a fire).

const ALARM_RANGE := 30.0
const OLD_AGE := 55
const BUCKET_DOUSE := 0.25
const THROW_REACH := 2
const HELP_OPINION := 5
const LINE_DRAW_TICKS := 8  # about 30 seconds to haul a bucket up at a fire
const LINE_PASS_TICKS := 1  # a tile, hand to hand (about 4 seconds)
const LINE_SPACING := 2
const LINE_MAX := 40.0
## The head of a line works round a fire this many tiles from where it formed.
const HEAD_RANGE := 6
const SOAKED_HOURS := 1.0


## Raises the alarm for every burning tile no alarm covers yet that someone awake can see.
static func raise_alarms(world: WorldState, tick: int) -> void:
	var tiles := world.fires.keys()
	tiles.sort()
	for tile: Vector2i in tiles:
		if not alarm_near(world, tile).is_empty():
			continue
		for pawn_id in world.people_ids():
			var p: Pawn = world.people[pawn_id]
			if sees_fire(world, p, tile):
				world.alarms.append({"tile": tile, "tick": tick, "by": p.id, "helped": {}})
				world.record_event({"type": "alarm", "tile": tile, "by": p.id})
				world.stats["alarms"] = int(world.stats.get("alarms", 0)) + 1
				_wake_within(world, tile)
				break


## Whether someone sees a burning tile: awake, within their sight range at the fire's light, and
## in the same building or outdoors with a clear line (a burning roof shows over its walls).
static func sees_fire(world: WorldState, p: Pawn, tile: Vector2i) -> bool:
	if not p.alive or p.asleep:
		return false
	var r := Sight.range_for(p.attribute(Attributes.Id.PERCEPTION), 1.0, false)
	if Vector2(p.tile).distance_to(Vector2(tile)) > r:
		return false
	var b := world.building_at(tile)
	if b != null:
		var there := world.building_at(p.tile)
		if there == b:
			return true
		if there != null:
			return false
		return Sight.clear_line(world, p.tile, b.door_outside) or Vector2(p.tile).distance_to(Vector2(tile)) <= 3.0
	return Sight.clear_line(world, p.tile, tile)


static func _wake_within(world: WorldState, tile: Vector2i) -> void:
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive and p.asleep and Vector2(p.tile).distance_to(Vector2(tile)) <= ALARM_RANGE:
			JobSystem.abort(world, p)
			p.asleep = false


## The alarm someone at a tile hears, or {}.
static func alarm_near(world: WorldState, tile: Vector2i) -> Dictionary:
	for alarm: Dictionary in world.alarms:
		if Vector2(alarm["tile"] as Vector2i).distance_to(Vector2(tile)) <= ALARM_RANGE:
			return alarm
	return {}


static func _end_alarms(world: WorldState) -> void:
	var still: Array[Dictionary] = []
	for alarm: Dictionary in world.alarms:
		var at: Vector2i = alarm["tile"]
		for tile: Vector2i in world.fires:
			if Vector2(tile).distance_to(Vector2(at)) <= ALARM_RANGE:
				still.append(alarm)
				break
	world.alarms = still


## Whether someone fights fires when the alarm goes: an adult, not yet old.
static func fights(world: WorldState, p: Pawn) -> bool:
	var age := p.age_years(world.clock.day_index())
	return p.alive and age >= AIContext.ADULT_AGE and age < OLD_AGE


## The burning tile within the alarm's range nearest a tile that a bucket can reach from
## outside, and where to stand to throw: [target, stand], or [] if none.
static func fire_to_fight(world: WorldState, alarm: Dictionary, from: Vector2i) -> Array:
	var best: Array = []
	var best_d := INF
	var at: Vector2i = alarm["tile"]
	var tiles := world.fires.keys()
	tiles.sort()
	for tile: Vector2i in tiles:
		if Vector2(tile).distance_to(Vector2(at)) > ALARM_RANGE:
			continue
		var d := Vector2(tile).distance_squared_to(Vector2(from))
		if d >= best_d:
			continue
		var stand := stand_by(world, tile, from)
		if stand.x >= 0:
			best_d = d
			best = [tile, stand]
	return best


## Where to stand to throw water on a burning tile: an open, unburning tile outdoors within
## THROW_REACH of it, nearest `from`. (-1, -1) if there's none.
static func stand_by(world: WorldState, target: Vector2i, from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in range(-THROW_REACH, THROW_REACH + 1):
		for dx in range(-THROW_REACH, THROW_REACH + 1):
			var tile := target + Vector2i(dx, dy)
			if world.fires.has(tile) or world.building_at(tile) != null or not world.pathfinder().is_walkable(tile):
				continue
			var d := Vector2(tile).distance_squared_to(Vector2(from))
			if d < best_d or (d == best_d and (tile.y < best.y or (tile.y == best.y and tile.x < best.x))):
				best_d = d
				best = tile
	return best


## The well a bucket line for a fire draws from: the nearest the fire that someone may use. Or null.
static func line_well(world: WorldState, p: Pawn, fire: Vector2i) -> Station:
	var best: Station = null
	var best_d := INF
	for s in world.stations_of("well"):
		if not world.ownership.check_use(world, p, s.subject(), world.clock.day_index())["allowed"]:
			continue
		var d := Vector2(fire).distance_squared_to(Vector2(s.tile))
		if d < best_d:
			best_d = d
			best = s
	return best


## How often each bucket in a line brings water to the fire, in ticks, for a line `d` tiles long.
static func line_ticks(d: float) -> int:
	return LINE_DRAW_TICKS + 2 * roundi(d) * LINE_PASS_TICKS


## Where the `slot`th person in a line stands: LINE_SPACING x slot tiles back from the head of
## the line toward the well (an open outdoor tile not burning; else the head itself).
static func line_spot(world: WorldState, head: Vector2i, well: Vector2i, slot: int) -> Vector2i:
	var d := Vector2(well - head)
	var steps := slot * LINE_SPACING
	if slot <= 0 or d.length() < 1.0:
		return head
	var to := Vector2(head) + d.normalized() * minf(steps, d.length() - 1.0)
	var tile := Vector2i(roundi(to.x), roundi(to.y))
	if world.fires.has(tile) or world.building_at(tile) != null or not world.pathfinder().is_walkable(tile):
		return head
	return tile


## One bucket from someone's place in a line: drawn at the well and thrown on the weakest
## burning tile within HEAD_RANGE of the head of the line that a bucket can reach from
## outdoors. "" or why not.
static func line_throw(world: WorldState, p: Pawn, head: Vector2i) -> String:
	var target := Vector2i(-1, -1)
	var weakest := INF
	var tiles := world.fires.keys()
	tiles.sort()
	for t: Vector2i in tiles:
		if _reach(head, t) <= HEAD_RANGE and float(world.fires[t]["intensity"]) < weakest \
				and stand_by(world, t, head).x >= 0:
			weakest = float(world.fires[t]["intensity"])
			target = t
	if target.x < 0:
		return "the fire is out here"
	var water: Array[ItemStack] = world.create_items(p.inventory, "water", 1, p.owner_key(), "recipe:draw_water")
	world.consume_items(p.inventory, water[0], 1, "firefighting")
	world.stats["buckets_thrown"] = int(world.stats.get("buckets_thrown", 0)) + 1
	_thank(world, p, target)
	douse(world, target, BUCKET_DOUSE)
	return ""


## Water on a burning tile lowers its intensity; it goes out below OUT_BELOW (burned out if it
## had burned through half its fuel, else soaked for SOAKED_HOURS). Returns whether it went out.
static func douse(world: WorldState, tile: Vector2i, amount: float) -> bool:
	if not world.fires.has(tile):
		return false
	var f: Dictionary = world.fires[tile]
	f["intensity"] = float(f["intensity"]) - amount
	if float(f["intensity"]) >= OUT_BELOW:
		return false
	world.fires.erase(tile)
	world.stats["put_out"] = int(world.stats.get("put_out", 0)) + 1
	if int(f["fuel"]) * 2 < int(f["full"]):
		burn_out(world, tile)
	else:
		world.soaked[tile] = world.clock.tick + SimClock.hours_to_ticks(SOAKED_HOURS)
	return true


## Someone throws the bucket of water they carry on a burning tile within reach (the one asked
## for, or else the fiercest within reach). "" or why not.
static func throw_water(world: WorldState, p: Pawn, tile: Vector2i) -> String:
	var water: ItemStack = null
	for stack in p.inventory.stacks:
		if stack.item_id == "water" and world.ownership.belongs_to(p, stack.owner):
			water = stack
			break
	if water == null:
		return "no water to throw"
	var target := tile
	if not world.fires.has(target) or _reach(p.tile, target) > THROW_REACH:
		target = Vector2i(-1, -1)
		var hottest := -1.0
		var tiles := world.fires.keys()
		tiles.sort()
		for t: Vector2i in tiles:
			if _reach(p.tile, t) <= THROW_REACH and float(world.fires[t]["intensity"]) > hottest:
				hottest = float(world.fires[t]["intensity"])
				target = t
	if target.x < 0:
		return "the fire is out"
	world.consume_items(p.inventory, water, 1, "firefighting")
	world.stats["buckets_thrown"] = int(world.stats.get("buckets_thrown", 0)) + 1
	_thank(world, p, target)
	douse(world, target, BUCKET_DOUSE)
	return ""


static func _reach(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The household whose building is burning thinks better of those who fight the fire (once a fire).
static func _thank(world: WorldState, p: Pawn, tile: Vector2i) -> void:
	var b := world.building_at(tile)
	if b == null or b.household_id == 0 or b.household_id == p.household_id:
		return
	var alarm := alarm_near(world, tile)
	if alarm.is_empty() or (alarm["helped"] as Dictionary).has(p.id):
		return
	(alarm["helped"] as Dictionary)[p.id] = true
	var h: Household = world.households.get(b.household_id)
	if h == null:
		return
	for member_id in h.member_ids:
		var m: Pawn = world.people[member_id]
		if m.alive:
			OpinionSystem.change(world, m, p, HELP_OPINION)
