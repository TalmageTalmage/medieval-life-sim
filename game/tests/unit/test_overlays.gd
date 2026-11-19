extends TestCase
## The dev map overlays (step 8c): what each tile shows in each mode, and that working it
## out changes nothing.


func _village(seed_value: int) -> WorldState:
	var world := WorldState.new(seed_value)
	StartingPeople.populate(world, StartingVillage.build(world))
	return world


func _home_with_building(world: WorldState) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if world.building_at(h.home_tile) != null:
			return h
	return null


func _tile_of_terrain(world: WorldState, terrain: int, near: Vector2i) -> Vector2i:
	for r in range(0, 120):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := near + Vector2i(dx, dy)
				if world.map.tile_in_bounds(t) and world.map.get_terrain(t) == terrain and world.building_at(t) == null \
						and world.station_at(t) == null and not world.fields.has(t) and not world.trees.has(t):
					return t
	return Vector2i(-1, -1)


func _color(world: WorldState, mode: String, tile: Vector2i) -> Color:
	return MapOverlay.colors(world, mode, Rect2i(tile, Vector2i.ONE), world.clock.tick).get(tile, Color(0, 0, 0, 0))


func test_every_mode_paints_only_its_area_and_changes_nothing() -> void:
	var world := _village(1)
	world.run_ticks(15 * SimClock.TICKS_PER_HOUR)  # 21:00: hearths lit, dark outside
	var before := world.compute_hash()
	var area := Rect2i(world.plan.hamlet_center - Vector2i(30, 30), Vector2i(60, 60))  # the fields too
	for mode in MapOverlay.MODES:
		var colors := MapOverlay.colors(world, mode, area, world.clock.tick)
		for tile: Vector2i in colors:
			assert_true(area.has_point(tile), "%s paints inside its area" % mode)
			assert_true((colors[tile] as Color).a > 0.0)
		if mode in ["fertility", "ownership", "fire", "light", "paths"]:
			assert_false(colors.is_empty(), "%s shows something around the hamlet" % mode)
		if mode != "off":
			assert_ne(MapOverlay.legend(world, mode, ["household:1"]), "", "%s has a legend" % mode)
	assert_eq(MapOverlay.colors(world, "light", Rect2i(-50, -50, 10, 10), world.clock.tick), {}, "off the map, nothing")
	assert_eq(world.compute_hash(), before, "painting overlays changes nothing")
	var seen := {}
	var mode := "off"
	for i in MapOverlay.MODES.size():
		mode = MapOverlay.next_mode(mode)
		seen[mode] = true
	assert_eq(mode, "off", "F4 comes back round to off")
	assert_eq(seen.size(), MapOverlay.MODES.size())


func test_ownership_colours_each_owner() -> void:
	var world := _village(2)
	var h := _home_with_building(world)
	assert_eq(MapOverlay.owner_at(world, h.home_tile), world.ownership.owner_of(world.building_at(h.home_tile).subject()))
	assert_eq(_color(world, "ownership", h.home_tile), MapOverlay.owner_color(MapOverlay.owner_at(world, h.home_tile)))
	var field: Vector2i = world.fields.keys()[0]
	assert_eq(MapOverlay.owner_at(world, field), str(world.fields[field]), "a field is its holder's")
	var forest := _tile_of_terrain(world, Terrain.FOREST, world.plan.woodward_yard.position)
	assert_eq(_color(world, "ownership", forest), MapOverlay.FACTION, "the forest is the lord's")
	var road := _tile_of_terrain(world, Terrain.ROAD, world.plan.hamlet_center)
	assert_eq(_color(world, "ownership", road).a, 0.0, "the road is nobody's in particular")
	assert_ne(MapOverlay.owner_color("household:3"), MapOverlay.owner_color("household:4"), "households differ")
	assert_eq(MapOverlay.owner_color("household:3"), MapOverlay.owner_color("household:3"), "and keep their colour")
	assert_true(MapOverlay.legend(world, "ownership", [Ownership.household(h.id)]).contains(h.name))


func test_fertility_follows_the_crop() -> void:
	var world := _village(3)
	var field: Vector2i = world.fields.keys()[0]
	world.crops.erase(field)
	assert_eq(_color(world, "fertility", field), MapOverlay.PLOUGHED)
	world.crops[field] = {"plant": "wheat", "sown_day": world.clock.day_index(), "owner": str(world.fields[field])}
	var young := _color(world, "fertility", field)
	assert_true(young.g > young.r, "just sown: green")
	world.crops[field]["sown_day"] = world.clock.day_index() - 1000
	assert_eq(_color(world, "fertility", field), MapOverlay.RIPE)
	world.crops[field]["yield"] = 0.7
	var hurt := _color(world, "fertility", field)
	assert_true(hurt.r > 0.9 and hurt.g < 0.3, "a dry spell's loss shows red: %s" % hurt)
	var tree: Vector2i = world.trees.keys()[0]
	assert_true(_color(world, "fertility", tree) in [MapOverlay.TREE, MapOverlay.SAPLING, MapOverlay.DEADWOOD])


func test_fire_light_and_paths() -> void:
	var world := _village(4)
	var grass := _tile_of_terrain(world, Terrain.GRASS, world.plan.hamlet_center)
	assert_true(_color(world, "fire", grass).a > 0.0, "dry grass would burn")
	FireSystem.ignite(world, grass, "test")
	assert_eq(Color(_color(world, "fire", grass), 1.0), Color(MapOverlay.BURNING, 1.0), "burning")
	var road := _tile_of_terrain(world, Terrain.ROAD, world.plan.hamlet_center)
	assert_eq(_color(world, "fire", road).a, 0.0, "roads don't burn")
	assert_eq(_color(world, "paths", road), MapOverlay.ROAD)
	var water := _tile_of_terrain(world, Terrain.WATER, world.plan.hamlet_center)
	assert_eq(_color(world, "paths", water), MapOverlay.BLOCKED)
	var h := _home_with_building(world)
	assert_eq(_color(world, "paths", world.building_at(h.home_tile).rect.position), MapOverlay.BLOCKED, "walls block the way outdoors")
	world.fires.clear()
	# Night: a lit hearth lights its house; the open ground is too dark to work well.
	world.run_ticks(15 * SimClock.TICKS_PER_HOUR)
	var lit := 0
	for s in world.stations_of("hearth"):
		if s.is_lit(world.content.workstation("hearth")):
			var c := _color(world, "light", s.tile)
			assert_eq(Color(c, 1.0), Color(MapOverlay.LIT, 1.0), "by a lit hearth")
			lit += 1
	assert_true(lit > 0, "some hearths are lit at 21:00")
	if world.weather.sky_light(world.clock.tick) < WorkRules.DARK_BELOW:
		var far := _tile_of_terrain(world, Terrain.GRASS, world.plan.hamlet_center + Vector2i(40, 30))
		assert_eq(Color(_color(world, "light", far), 1.0), Color(MapOverlay.DARK, 1.0), "out in the dark")


func test_the_console_switches_overlays() -> void:
	var world := _village(5)
	assert_eq(DevConsole.run(world, "overlay light")["ui"], {"overlay": "light"})
	assert_eq(DevConsole.run(world, "overlay off")["ui"], {"overlay": "off"})
	assert_false(DevConsole.run(world, "overlay provinces")["ok"], "provinces come in Phase 4")
	assert_eq(MapOverlay.reputation_color(0), Color.WHITE)
	assert_true(MapOverlay.reputation_color(-100).r > 0.9 and MapOverlay.reputation_color(-100).g < 0.2)
