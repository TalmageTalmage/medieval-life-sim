class_name FaunaSystem
extends SimSystem
## The wild animals (GDD §31): the lord's deer.
##
##   Where: the forest. A deer only ever stands on forest floor.
##   Grazing: a deer mostly stands; now and then (WANDER_CHANCE each look round, about
##     every half hour) it walks a few tiles to another spot, at its walking pace.
##   Fleeing: it looks round every 10 ticks. Anyone awake outdoors within
##     (8 - their Stealth) x the light where they stand tiles sends it running FLEE_TILES
##     away from them at its running pace (8 tiles a second), and so does being shot at.
##     Afterwards it stays alert, and doesn't wander, for ALERT_HOURS.
##   Wounds heal: a wounded deer gets its health back over a day.
##   Births: on each spring day, at 05:00, the herd grows by a quarter of its size a year
##     spread over the season's days (16 deer: 1 a day, 4 a year), never above its
##     capacity (24) and not at all below 4. A fawn is born beside a deer of the herd.
##     (Phase 1 doesn't age animals, so a fawn counts as a deer straight away.)
## Animals are visited in id order and draw from their own random stream.

const DECIDE_TICKS := 10
const WANDER_CHANCE := 0.02
const WANDER_RADIUS := 6
const FLEE_TILES := 20
const ALERT_HOURS := 0.5
const BIRTH_HOUR := 5
const DIAGONAL := 1.41421356
## Directions a fleeing animal tries, turning away from straight off the threat.
const FLEE_TURNS := [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, 3.0 * PI / 4.0, -3.0 * PI / 4.0]
## The herds at the start (GDD §41: 16 deer): this many groups across the forest.
const START_GROUPS := 4
const START_SPREAD := 3
## People further than this south of the forest's edge are too far for any animal in it to notice.
const NOTICE_REACH := 10

## Fractional births carried over to the next spring day, by animal kind.
var birth_carry: Dictionary = {}


func get_id() -> StringName:
	return &"fauna"


func get_state() -> Dictionary:
	return {"birth_carry": birth_carry}


func set_state(state: Dictionary) -> void:
	birth_carry = state["birth_carry"]


func run(world: WorldState, tick: int) -> void:
	if world.animals.is_empty():
		return
	var all := world.animal_list()
	for a in all:
		if a.state != "graze":
			_step(world, a)
	if tick % DECIDE_TICKS == 0:
		_look_round(world, all, tick)
	if tick % SimClock.TICKS_PER_HOUR == 0:
		for a in all:
			var hp := float(world.content.animal(a.def_id).hp)
			a.hp = minf(a.hp + hp / SimClock.HOURS_PER_DAY, hp)
	if tick % SimClock.TICKS_PER_DAY == BIRTH_HOUR * SimClock.TICKS_PER_HOUR:
		births(world)


# --- Moving ------------------------------------------------------------------------------

func _step(world: WorldState, a: Animal) -> void:
	var def := world.content.animal(a.def_id)
	var speed := def.flee_speed if a.state == "flee" else def.walk_speed
	var budget := speed * SimClock.TICK_REAL_SECONDS
	while budget > 0.0 and a.path_index < a.path.size():
		var next: Vector2i = a.path[a.path_index]
		var cost := DIAGONAL if (next.x != a.tile.x and next.y != a.tile.y) else 1.0
		var needed := (1.0 - a.move_progress) * cost
		a.move_next = next
		if budget >= needed:
			budget -= needed
			a.tile = next
			a.move_progress = 0.0
			a.path_index += 1
		else:
			a.move_progress += budget / cost
			budget = 0.0
	if a.path_index >= a.path.size():
		stop(a)


static func stop(a: Animal) -> void:
	a.state = "graze"
	a.path = []
	a.path_index = 0
	a.move_progress = 0.0
	a.move_next = a.tile


## Sets an animal walking or running along the given tiles.
static func set_off(a: Animal, path: Array[Vector2i], state: String) -> void:
	if path.is_empty():
		stop(a)
		return
	a.path = path
	a.path_index = 0
	a.move_progress = 0.0
	a.state = state


# --- Looking round ---------------------------------------------------------------------

func _look_round(world: WorldState, all: Array[Animal], tick: int) -> void:
	var rng := world.rng.stream("fauna")
	# Who could be noticed: the awake outdoors, near enough to the forest. Most people are
	# indoors or out in the settlements, so the deer seldom have anyone to look at.
	var watched: Array[Pawn] = []
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if not p.alive or p.asleep or p.tile.x < 0 or p.tile.x >= world.plan.width:
			continue
		if p.tile.y >= world.plan.forest_edge_y[p.tile.x] + NOTICE_REACH or world.space_at(p.tile) != 0:
			continue
		watched.append(p)
	var lights := {}  # person id -> light where they stand, worked out only when needed
	var light_sources: Array[Dictionary] = []
	var have_sources := false
	for a in all:
		if a.state == "flee":
			continue
		var threat: Pawn = null
		var threat_d := INF
		var def: AnimalDef = null
		if not watched.is_empty():
			def = world.content.animal(a.def_id)
		for p in watched:
			var d := Vector2(a.tile).distance_to(Vector2(p.tile))
			if d > def.flee_distance or d >= threat_d:
				continue
			if not lights.has(p.id):
				if not have_sources:
					light_sources = Light.sources(world, tick)
					have_sources = true
				lights[p.id] = Light.at_with(world, p.tile, tick, light_sources)
			if d <= notice_distance(def, p, float(lights[p.id])):
				threat = p
				threat_d = d
		if threat != null:
			flee(world, a, threat.tile, tick)
		elif a.state == "graze" and tick >= a.alert_until and rng.randf() < WANDER_CHANCE:
			var to := a.tile + Vector2i(rng.randi_range(-WANDER_RADIUS, WANDER_RADIUS), rng.randi_range(-WANDER_RADIUS, WANDER_RADIUS))
			set_off(a, line(world, a.tile, to), "walk")


## How close someone can come before an animal runs (GDD §31): (8 - Stealth) x the
## light where they stand, in tiles.
static func notice_distance(def: AnimalDef, p: Pawn, light: float) -> float:
	return maxf(def.flee_distance - p.skill_level("stealth"), 0.0) * light


## Sends an animal running FLEE_TILES away from a tile, turning if the forest ends that way.
static func flee(world: WorldState, a: Animal, from: Vector2i, tick: int) -> void:
	var away := Vector2(a.tile - from)
	if away.length_squared() < 0.01:
		away = Vector2(1, 0).rotated(world.rng.stream("fauna").randf() * TAU)
	away = away.normalized()
	var best: Array[Vector2i] = []
	for turn: float in FLEE_TURNS:
		var dir := away.rotated(turn)
		var to := a.tile + Vector2i(roundi(dir.x * FLEE_TILES), roundi(dir.y * FLEE_TILES))
		var path := line(world, a.tile, to)
		if path.size() > best.size():
			best = path
		if best.size() >= FLEE_TILES / 2:
			break
	a.alert_until = tick + SimClock.hours_to_ticks(ALERT_HOURS)
	set_off(a, best, "flee")


## The tiles in a straight line from `from` toward `to` (not including `from`), as far as
## an animal can go: it stops where the forest ends.
static func line(world: WorldState, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := to - from
	var steps := maxi(absi(d.x), absi(d.y))
	for i in range(1, steps + 1):
		var f := float(i) / steps
		var tile := Vector2i(roundi(from.x + d.x * f), roundi(from.y + d.y * f))
		if not can_stand(world, tile):
			break
		out.append(tile)
	return out


## Forest floor, with no building on it.
static func can_stand(world: WorldState, tile: Vector2i) -> bool:
	return world.map.get_terrain(tile) == Terrain.FOREST and world.building_at(tile) == null \
		and not world.plan.beyond_stream(tile)


# --- The herd ----------------------------------------------------------------------------

## Spring births for every kind of wild animal that gives birth in this season.
func births(world: WorldState) -> void:
	var season := world.clock.season()
	var kinds := world.content.animals.keys()
	kinds.sort()
	for kind in kinds:
		var def := world.content.animal(str(kind))
		if def.kind != AnimalDef.Kind.WILD or def.birth_season != season:
			continue
		var herd := world.herd(def.id)
		var n := herd.size()
		if n < def.min_breeding_population or n >= def.default_capacity:
			continue
		var carry := float(birth_carry.get(def.id, 0.0)) + n * def.growth_per_year / SimClock.DAYS_PER_SEASON
		var born := mini(floori(carry), def.default_capacity - n)
		birth_carry[def.id] = carry - floori(carry)
		var rng := world.rng.stream("fauna")
		for i in born:
			var mother: Animal = herd[rng.randi_range(0, n - 1)]
			var spot := mother.tile + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			world.add_animal(def.id, spot if can_stand(world, spot) else mother.tile)
		if born > 0:
			world.record_event({"type": "births", "animal": def.id, "count": born})


## The starting herd (GDD §31, §41): a kind's start population, in START_GROUPS groups at
## random spots in the forest between the settlements.
static func release_herd(world: WorldState, def_id: String) -> void:
	var def := world.content.animal(def_id)
	var rng := world.rng.stream("fauna")
	var plan := world.plan
	var placed := 0
	var group := 0
	var attempts := 0
	while placed < def.default_start_population and attempts < 10000:
		attempts += 1
		var x := rng.randi_range(plan.hamlet_yard.end.x + 20, plan.town_yard.position.x - 20)
		var center := Vector2i(x, rng.randi_range(4, plan.forest_edge_y[x] - 8))
		if not can_stand(world, center):
			continue
		var in_group := ceili(float(def.default_start_population - placed) / (START_GROUPS - group))
		for i in in_group:
			var spot := center + Vector2i(rng.randi_range(-START_SPREAD, START_SPREAD), rng.randi_range(-START_SPREAD, START_SPREAD))
			world.add_animal(def_id, spot if can_stand(world, spot) else center)
			placed += 1
		group += 1
