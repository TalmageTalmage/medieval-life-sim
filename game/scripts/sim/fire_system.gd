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
	if not world.dropped_torches.is_empty():
		_dropped_torches(world, tick)
	if not world.fires.is_empty():
		step(world, tick)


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
	return f


## Wet ground: rain today (once it has begun) or yesterday.
static func _ground_wet(world: WorldState) -> bool:
	var w := world.weather
	return (w.rains_today() and world.clock.tick >= w.rain_from) or w.dry_days == 1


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

## Whether someone is in danger from fire: on or beside a burning tile, or inside a building
## that's burning.
static func in_danger(world: WorldState, p: Pawn) -> bool:
	if world.fires.is_empty() or not p.alive:
		return false
	for d: Vector2i in NEIGHBORS + [Vector2i.ZERO]:
		if world.fires.has(p.tile + d):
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
