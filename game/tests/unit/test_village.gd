extends TestCase
## The starting village (GDD §22-26).

const KG := 1000


func _village() -> Array:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	return [w, h]


func test_households_homes_and_stations() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	assert_eq(w.households.size(), 14)
	assert_eq(w.factions.size(), 1)
	for key in h:
		var household: Household = h[key]
		check(JobScripts.household_station(w, household.id, "hearth") != null, "%s has a hearth" % key)
		check(JobScripts.household_station(w, household.id, "bed") != null, "%s has a bed" % key)
	assert_eq(w.stations_of("hearth").size(), 15, "the manor has two")
	assert_eq(w.stations_of("oven").size(), 2)
	assert_eq(w.stations_of("well").size(), 3, "one in each settlement, and the hunter's own")
	for well in w.stations_of("well"):
		assert_eq(well.pile.count("bucket"), 2, "two buckets at the well at %s" % well.tile)
	assert_eq(w.stations_of("forge").size(), 1)
	for station_id in w.stations:
		var s: Station = w.stations[station_id]
		check(Terrain.is_walkable(w.map.get_terrain(s.tile)), "%s at %s stands on walkable ground" % [s.def_id, s.tile])


func test_everything_is_reachable_on_foot() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var from: Vector2i = (h["h_farmer"] as Household).home_tile
	for key in h:
		var household: Household = h[key]
		check(not w.find_path(from, household.home_tile).is_empty(), "path to the %s's home" % key)
	for station_id in w.stations:
		var s: Station = w.stations[station_id]
		check(not w.find_path(from, s.tile).is_empty(), "path to the %s at %s" % [s.def_id, s.tile])
	var road := w.find_path((h["reeve"] as Household).home_tile, (h["inn"] as Household).home_tile)
	check(road.size() > 380 and road.size() < 520, "hamlet to town is %d steps" % road.size())


func test_buildings_stand_clear_of_roads_water_and_each_other() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	assert_eq(w.buildings.size(), 14 + 2 + 2 + 2, "14 homes, 2 barns, 2 bakehouses, the smithy and the smokehouse")
	for building_id in w.buildings:
		var b: Building = w.buildings[building_id]
		for y in range(b.rect.position.y, b.rect.end.y):
			for x in range(b.rect.position.x, b.rect.end.x):
				var t := w.map.get_terrain(Vector2i(x, y))
				check(t != Terrain.ROAD and t != Terrain.WATER and t != Terrain.FIELD, "%s at %s stands on %s" % [b.def_id, Vector2i(x, y), Terrain.name_of(t)])
		check(w.pathfinder().is_walkable(b.door_outside), "%s's door opens onto open ground" % b.def_id)
		check(w.building_at(b.door_outside) == null, "%s's door doesn't open into another building" % b.def_id)
	var cottage: Building = w.building_at((h["h_farmer"] as Household).home_tile)
	assert_eq(cottage.rect.size, Vector2i(5, 3), "a compact cottage: 7.5 x 4.5 m")


func test_walls_block_and_doors_let_through() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var cottage: Building = w.building_at((h["reeve"] as Household).home_tile)
	var inside := cottage.rect.position  # a back corner
	var outside := inside + Vector2i(-1, -1)
	assert_false(w.near(inside, outside), "a wall between them")
	assert_true(w.near(cottage.door_inside, cottage.door_outside), "the doorway")
	assert_true(w.near(inside, inside + Vector2i(1, 1)), "both indoors")
	# Walking out of one home and into another goes through both doors.
	var other: Building = w.building_at((h["h_baker"] as Household).home_tile)
	var path := w.find_path((h["reeve"] as Household).home_tile, (h["h_baker"] as Household).home_tile)
	assert_true(path.has(cottage.door_inside) and path.has(cottage.door_outside), "out through the reeve's door")
	assert_true(path.has(other.door_outside) and path.has(other.door_inside), "in through the baker's door")
	for i in range(1, path.size()):
		check(w.near(path[i - 1], path[i]), "no step through a wall: %s -> %s" % [path[i - 1], path[i]])
	# A hearth can't be used from outside, through the wall.
	var hearth := JobScripts.household_station(w, (h["reeve"] as Household).id, "hearth")
	var p := w.add_pawn("Test", "Reeve", (h["reeve"] as Household).id, Pawn.Sex.MALE, -500)
	p.ai_enabled = false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var spot := hearth.tile + Vector2i(dx, dy)
			if w.building_at(spot) == null and absi(dx) <= 1 and absi(dy) <= 1:
				p.tile = spot
				p.last_failure = ""
				p.actions = [{"type": "fuel", "station": hearth.id, "units": 1}]
				w.step()
				check(p.last_failure == "not at the hearth", "fuelling through the wall from %s" % spot)


func test_fields_trees_and_rights() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	assert_eq(w.fields.size(), 900)
	var strips := {}
	for tile in w.fields:
		strips[w.fields[tile]] = int(strips.get(w.fields[tile], 0)) + 1
	assert_eq(strips[(h["h_farmer"] as Household).owner_key()], 300)
	assert_eq(strips[(h["t_farm_a"] as Household).owner_key()], 200)
	assert_eq(w.trees.size(), 350, "250 about the woodward's yard and the town's stand of 100")
	var town_x := w.plan.town_square.get_center().x
	var stand := Vector2(town_x, w.plan.forest_edge_y[town_x] - 12)
	var near_town := 0
	for tile in w.trees:
		if Vector2(tile).distance_to(stand) <= 60.0:
			near_town += 1
	check(near_town >= 70, "%d trees in the stand north of Hale Market" % near_town)
	var yard := Vector2(w.plan.woodward_yard.get_center())
	var near := 0
	for tile in w.trees:
		check(w.map.get_terrain(tile) == Terrain.FOREST, "trees grow on forest floor")
		if Vector2(tile).distance_to(yard) < 80.0:
			near += 1
	check(near >= 100, "%d trees within 80 tiles of the woodward's yard" % near)
	var day := 0
	var fell := w.content.recipe("fell_tree")
	var woodward_member := w.add_pawn("Test", "Woodward", (h["woodward"] as Household).id, Pawn.Sex.MALE, -500)
	var farmer_member := w.add_pawn("Test", "Croft", (h["h_farmer"] as Household).id, Pawn.Sex.MALE, -500)
	assert_true(w.ownership.check_recipe(w, woodward_member, fell, "lords_forest", day)["allowed"])
	assert_eq(w.ownership.check_recipe(w, farmer_member, fell, "lords_forest", day)["crime"], "timber_theft")
	assert_true(w.ownership.check_recipe(w, farmer_member, w.content.recipe("gather_deadwood"), "lords_forest", day)["allowed"])


func test_starting_stores_match_the_design() -> void:
	var built := _village()
	var w: WorldState = built[0]
	var h: Dictionary = built[1]
	var hamlet_barn: Station = w.stations_of("barn")[0]
	assert_eq(hamlet_barn.pile.count("grain", (h["h_farmer"] as Household).owner_key()), 90 * KG + 300 * 250, "90 kg food + seed for 300 tiles")
	assert_eq(hamlet_barn.pile.count("grain", "faction:barony_of_hale"), 20 * KG, "the lord's reserve")
	var baker: Household = h["h_baker"]
	assert_eq(baker.stores.count("bread"), 8)
	assert_eq(baker.stores.count("flour"), 10 * KG)
	var shop: Household = h["shop"]
	assert_eq(shop.stores.count("salt"), 80 * KG)
	assert_eq(shop.stores.count("tunic"), 10)
	var manor: Household = h["manor"]
	assert_eq(manor.stores.count("coin", "faction:barony_of_hale"), 1200, "300d coffer")
	var total_coin := 0
	for key in h:
		total_coin += (h[key] as Household).stores.count("coin")
	assert_eq(total_coin, (30 + 30 + 25 + 15 + 20 + 40 + 60 + 300 + 40 + 60 + 40 + 30 + 20) * 4)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_village_is_deterministic() -> void:
	var a := WorldState.new(9)
	var b := WorldState.new(9)
	StartingVillage.build(a)
	StartingVillage.build(b)
	assert_eq(a.compute_hash(), b.compute_hash())
	var c := WorldState.new(10)
	StartingVillage.build(c)
	assert_ne(a.trees.keys(), c.trees.keys(), "another seed, another forest")
