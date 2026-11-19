class_name Light
extends RefCounted
## How bright a tile is, 0-1 (GDD §4, §38).
##
##   The sky: outdoors a tile gets the sky's light (Weather.sky_light); indoors it gets
##     half of it, through the door and small windows.
##   Sources: a hearth while it burns (banked or not), an oven or a forge while in use,
##     a burning tile, and a lit torch in someone's hand. Each adds light that fades evenly
##     from full at the source to nothing at its radius (torch 5, hearth and fire 4, oven
##     and forge 3 tiles): a hearth adds 0.5 two tiles away.
##   Light adds up, to at most 1.
##   Walls stop light: a fire indoors lights only its own building, and outdoors a
##     building casts a shadow. (Light and sight follow the same lines, see Sight.)
##
## Nothing here is stored: light is worked out when someone asks, from the sky and the
## sources as they are at that moment.

## Indoors gets this share of the sky's light. A starting value, not yet in the GDD.
const INDOOR_SKY := 0.5


## Every light source now, in a fixed order (stations by kind and id, then people by id):
## {"kind": "hearth" | "oven" | "forge" | "torch", "tile": Vector2i, "radius": float, "space": int}.
## "space" is the building the source is in (0 outdoors).
static func sources(world: WorldState, tick: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def_id in world.content.light_stations():
		var def := world.content.workstation(def_id)
		for s in world.stations_of(def_id):
			if s.is_lit(def):
				out.append({"kind": def_id, "tile": s.tile, "radius": def.light_radius, "space": world.space_at(s.tile)})
	var fire_tiles := world.fires.keys()
	fire_tiles.sort()
	for tile: Vector2i in fire_tiles:
		out.append({"kind": "fire", "tile": tile, "radius": FireSystem.LIGHT_RADIUS, "space": world.space_at(tile)})
	var torch_radius := world.content.item("torch").light_radius
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.has_lit_torch(tick):
			out.append({"kind": "torch", "tile": p.tile, "radius": torch_radius, "space": world.space_at(p.tile)})
	return out


## The sky's light on a tile: all of it outdoors, INDOOR_SKY of it indoors.
static func sky_at(world: WorldState, tile: Vector2i, tick: int) -> float:
	var sky := world.weather.sky_light(tick)
	return sky * INDOOR_SKY if world.space_at(tile) != 0 else sky


## The light one source adds to a tile (0 if out of reach or behind a wall).
static func from_source(world: WorldState, source: Dictionary, tile: Vector2i) -> float:
	var at: Vector2i = source["tile"]
	var radius := float(source["radius"])
	var d := Vector2(at).distance_to(Vector2(tile))
	if d >= radius or world.space_at(tile) != int(source["space"]) or not Sight.clear_line(world, at, tile):
		return 0.0
	return 1.0 - d / radius


## How bright a tile is now, 0-1.
static func at(world: WorldState, tile: Vector2i, tick: int) -> float:
	return at_with(world, tile, tick, sources(world, tick))


## The same, with the sources already gathered (for many questions at one moment).
static func at_with(world: WorldState, tile: Vector2i, tick: int, all_sources: Array[Dictionary]) -> float:
	var light := sky_at(world, tile, tick)
	for source in all_sources:
		light += from_source(world, source, tile)
	return minf(light, 1.0)


## The light sources add to every tile they reach within `area` (before the cap of 1):
## tile -> added light. For drawing; the sky's part is sky_at().
static func added_map(world: WorldState, all_sources: Array[Dictionary], area: Rect2i) -> Dictionary:
	var out := {}
	for source in all_sources:
		var at: Vector2i = source["tile"]
		var r := ceili(float(source["radius"]))
		var box := Rect2i(at - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1)).intersection(area)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var tile := Vector2i(x, y)
				var add := from_source(world, source, tile)
				if add > 0.0:
					out[tile] = float(out.get(tile, 0.0)) + add
	return out


## One line for the hover readout: the light on a tile, where it comes from, and how far
## away someone of average Perception sees a person standing there.
static func describe(world: WorldState, tile: Vector2i, tick: int) -> String:
	var all_sources := sources(world, tick)
	var parts := PackedStringArray()
	parts.append("sky %.2f%s" % [sky_at(world, tile, tick), " indoors" if world.space_at(tile) != 0 else ""])
	for source in all_sources:
		var add := from_source(world, source, tile)
		if add > 0.0:
			parts.append("%s +%.2f" % [source["kind"], add])
	var light := at_with(world, tile, tick, all_sources)
	return "Light %.2f (%s): someone here is seen from %.1f tiles, %.1f with a torch (Perception 5)" % [
		light, ", ".join(parts), Sight.range_for(5, light, false), Sight.range_for(5, light, true)]
