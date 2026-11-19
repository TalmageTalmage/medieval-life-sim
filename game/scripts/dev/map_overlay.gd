class_name MapOverlay
extends RefCounted
## The dev map overlays (PLAN dev tools; step 8c): what each tile shows in each mode,
## worked out on demand from the world (it changes nothing). DevOverlays paints them.
##   fertility   the fields (ploughed, growing by how far along, ripe; red as a dry spell
##               takes yield) and the forest (mature trees, saplings, deadwood). Phase 1 has
##               no soil fertility of its own: this is what the land is giving.
##   ownership   who owns each building, station, field and the forest, one colour each
##   fire        what's burning (by intensity), burned out, soaked, and how readily the
##               rest would burn
##   light       where fires and torches add light, and where it's too dark to work well
##   paths       tiles nobody can walk (water, walls), roads (cheaper) and rough ground, and
##               everyone's route (drawn as lines by DevOverlays)
##   reputation  each person's standing with their faction (markers drawn by DevOverlays)
## Provinces and the level of detail come with the phases that bring them.

const MODES := ["off", "fertility", "ownership", "fire", "light", "paths", "reputation"]

const PLOUGHED := Color(0.55, 0.38, 0.2, 0.5)
const GROWING := Color(0.25, 0.85, 0.2, 0.55)
const RIPE := Color(1.0, 0.82, 0.15, 0.65)
const HURT := Color(0.95, 0.15, 0.1, 0.65)
const TREE := Color(0.05, 0.45, 0.12, 0.55)
const SAPLING := Color(0.55, 0.95, 0.45, 0.55)
const DEADWOOD := Color(0.8, 0.5, 0.2, 0.6)
const FACTION := Color(0.62, 0.32, 0.95, 0.42)
const COMMONS := Color(0.25, 0.72, 1.0, 0.42)
const BURNING := Color(1.0, 0.25, 0.05, 0.85)
const BURNT := Color(0.08, 0.06, 0.05, 0.75)
const SOAKED := Color(0.2, 0.5, 1.0, 0.55)
const FLAMMABLE := Color(1.0, 0.75, 0.1, 0.0)
const LIT := Color(1.0, 0.8, 0.3, 0.0)
const DARK := Color(0.05, 0.1, 0.45, 0.0)
const BLOCKED := Color(0.9, 0.1, 0.1, 0.45)
const ROAD := Color(0.75, 0.85, 1.0, 0.35)
const ROUGH := Color(1.0, 0.55, 0.1, 0.0)


static func next_mode(mode: String) -> String:
	return MODES[(MODES.find(mode) + 1) % MODES.size()]


## The colours of the tiles in `area` for a mode: tile -> Color, only for tiles that show
## anything. Reputation and the paths' routes are markers and lines, not tiles.
static func colors(world: WorldState, mode: String, area: Rect2i, tick: int) -> Dictionary:
	var out := {}
	var bounds := area.intersection(Rect2i(0, 0, world.map.width_tiles(), world.map.height_tiles()))
	var light_added := {}
	var sky_dark := false
	if mode == "light":
		light_added = Light.added_map(world, Light.sources(world, tick), bounds)
		sky_dark = world.weather.sky_light(tick) < WorkRules.DARK_BELOW
	if mode == "light" and not sky_dark and light_added.is_empty():
		return out
	var max_flame := 0.0
	for kind in FireSystem.KINDS:
		max_flame = maxf(max_flame, float(FireSystem.KINDS[kind]["flammability"]))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var tile := Vector2i(x, y)
			var c := Color(0, 0, 0, 0)
			match mode:
				"fertility":
					c = _fertility(world, tile)
				"ownership":
					c = owner_color(owner_at(world, tile))
				"fire":
					c = _fire(world, tile, tick, max_flame)
				"light":
					c = _light(world, tile, tick, float(light_added.get(tile, 0.0)))
				"paths":
					c = _paths(world, tile)
			if c.a > 0.0:
				out[tile] = c
	return out


## Who owns a tile: its building's or station's owner, a field's holder, or (forest floor)
## the forest's owner. "" if nobody in particular.
static func owner_at(world: WorldState, tile: Vector2i) -> String:
	var s := world.station_at(tile)
	if s != null:
		return world.ownership.owner_of(s.subject())
	var b := world.building_at(tile)
	if b != null:
		return world.ownership.owner_of(b.subject())
	if world.fields.has(tile):
		return str(world.fields[tile])
	if world.map.get_terrain(tile) == Terrain.FOREST:
		return world.ownership.owner_of(Hunting.FOREST)
	return ""


## One colour per owner, the same every time: the faction purple, the commons blue, each
## household and person its own hue.
static func owner_color(key: String) -> Color:
	match Ownership.kind_of(key):
		"faction":
			return FACTION
		"commons", "residents":
			return COMMONS
		"household", "person":
			var n := Ownership.id_of(key).to_int() + (500 if Ownership.kind_of(key) == "person" else 0)
			var c := Color.from_hsv(fmod(n * 0.618034, 1.0), 0.7, 1.0)
			c.a = 0.45
			return c
	return Color(0, 0, 0, 0)


## A person's standing with their own faction, -100..100, as a colour: red, white, green.
static func reputation_color(rep: int) -> Color:
	var t := clampf(rep / 100.0, -1.0, 1.0)
	return Color.WHITE.lerp(Color(0.95, 0.1, 0.1), -t) if t < 0.0 else Color.WHITE.lerp(Color(0.1, 0.9, 0.2), t)


## A colour per person, for their route.
static func person_color(pawn_id: int) -> Color:
	return Color.from_hsv(fmod(pawn_id * 0.618034, 1.0), 0.8, 1.0, 0.85)


## What the colours mean (BBCode for the HUD). Ownership's legend is the owners on view.
static func legend(world: WorldState, mode: String, owners: PackedStringArray = []) -> String:
	match mode:
		"fertility":
			return "Fertility (what the land gives): %s ploughed  %s growing (deeper as it grows)  %s ripe  %s yield lost to a dry spell  %s tree  %s sapling  %s deadwood" % [
				_swatch(PLOUGHED), _swatch(GROWING), _swatch(RIPE), _swatch(HURT), _swatch(TREE), _swatch(SAPLING), _swatch(DEADWOOD)]
		"ownership":
			var parts := PackedStringArray()
			for key in owners:
				parts.append("%s %s" % [_swatch(owner_color(key)), Inspector.owner_name(world, key)])
			return "Ownership: " + (", ".join(parts) if not parts.is_empty() else "nothing owned on view")
		"fire":
			return "Fire: %s burning  %s burned out  %s soaked  %s would burn (deeper: more readily)" % [_swatch(BURNING), _swatch(BURNT),
				_swatch(SOAKED), _swatch(Color(FLAMMABLE, 0.6))]
		"light":
			return "Light: %s added by fires and torches (deeper: more)  %s too dark to work well (below %.1f)" % [_swatch(Color(LIT, 0.6)),
				_swatch(Color(DARK, 0.6)), WorkRules.DARK_BELOW]
		"paths":
			return "Paths: %s can't be walked  %s road (quicker)  %s rough ground (slower)  lines: where people are walking to" % [
				_swatch(BLOCKED), _swatch(ROAD), _swatch(Color(ROUGH, 0.5))]
		"reputation":
			return "Reputation with their own faction: %s -100  %s 0  %s +100" % [_swatch(reputation_color(-100)),
				_swatch(reputation_color(0)), _swatch(reputation_color(100))]
	return ""


static func _fertility(world: WorldState, tile: Vector2i) -> Color:
	if world.crops.has(tile):
		var crop: Dictionary = world.crops[tile]
		var c := RIPE
		if not world.is_ripe(crop):
			var plant := world.content.plant(str(crop["plant"]))
			var grown := clampf((world.clock.day_index() - int(crop["sown_day"])) / maxf(plant.grow_days, 1.0), 0.0, 1.0)
			c = Color(GROWING, 0.2 + 0.5 * grown)
		var lost := 1.0 - FloraSystem.crop_yield(crop)
		return c.lerp(HURT, clampf(lost / 0.3, 0.0, 1.0)) if lost > 0.0 else c
	if world.fields.has(tile):
		return PLOUGHED
	if world.deadwood.has(tile):
		return DEADWOOD
	if world.trees.has(tile):
		return TREE if str(world.trees[tile]["stage"]) == "mature" else SAPLING
	return Color(0, 0, 0, 0)


static func _fire(world: WorldState, tile: Vector2i, tick: int, max_flame: float) -> Color:
	if world.fires.has(tile):
		return Color(BURNING, 0.5 + 0.45 * clampf(float(world.fires[tile]["intensity"]), 0.0, 1.0))
	if world.burnt.has(tile):
		return BURNT
	if world.soaked.has(tile) and int(world.soaked[tile]) > tick:
		return SOAKED
	var f := FireSystem.flammability(world, tile)
	return Color(FLAMMABLE, 0.6 * f / max_flame) if f > 0.0 else Color(0, 0, 0, 0)


static func _light(world: WorldState, tile: Vector2i, tick: int, added: float) -> Color:
	if added > 0.01:
		return Color(LIT, clampf(added, 0.0, 1.0) * 0.6)
	var light := Light.sky_at(world, tile, tick)
	if light < WorkRules.DARK_BELOW:
		return Color(DARK, 0.25 + 0.4 * (WorkRules.DARK_BELOW - light) / WorkRules.DARK_BELOW)
	return Color(0, 0, 0, 0)


static func _paths(world: WorldState, tile: Vector2i) -> Color:
	var pf := world.pathfinder()
	if not pf.is_walkable(tile):
		return BLOCKED
	var cost := pf.cost_at(tile)
	if cost < 1.0:
		return ROAD
	if cost > 1.05:
		return Color(ROUGH, clampf((cost - 1.0) / 0.5, 0.0, 1.0) * 0.5)
	return Color(0, 0, 0, 0)


static func _swatch(c: Color) -> String:
	return "[color=#%s]■[/color]" % Color(c, 1.0).to_html(false)
