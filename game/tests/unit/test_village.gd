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
	assert_eq(w.fields.size(), 900 + 4 * 25, "the wheat and each farm's flax plot (D38)")
	var strips := {}
	for tile in w.fields:
		if not w.field_plants.has(tile):
			strips[w.fields[tile]] = int(strips.get(w.fields[tile], 0)) + 1
	assert_eq(strips[(h["h_farmer"] as Household).owner_key()], 300)
	assert_eq(strips[(h["t_farm_a"] as Household).owner_key()], 200)
	for key in ["h_farmer", "t_farm_a", "t_farm_b", "t_farm_c"]:
		var farm: Household = h[key]
		assert_eq(farm.field_tiles.size(), 300 if key == "h_farmer" else 200, "its wheat strip")
		assert_eq(farm.flax_tiles.size(), 25, "and its flax plot")
		assert_true(JobScripts.household_station(w, farm.id, "retting_pit") != null, "a retting pit by the stream")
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


## GDD §26, row by row: what each holder owns at the start, wherever it lies (its stores,
## the barns, its own stations' piles, its people's hands). Coin in farthings (1d = 4f).
const STARTING := {
	"h_farmer": {"grain": 90 * KG + 75 * KG, "firewood": 20, "coin": 30 * 4},
	"h_baker": {"grain": 25 * KG, "flour": 10 * KG, "bread": 8, "firewood": 12, "coin": 30 * 4},
	"woodward": {"grain": 25 * KG, "firewood": 40, "log": 6, "plank": 8, "charcoal": 10, "coin": 25 * 4},
	"hunter": {"grain": 10 * KG, "venison_smoked": 12 * KG, "firewood": 12, "coin": 15 * 4},
	"reeve": {"grain": 10 * KG, "firewood": 10, "coin": 20 * 4},
	"manor": {"grain": 60 * KG, "venison_smoked": 20 * KG, "firewood": 40},
	"smith": {"grain": 15 * KG, "charcoal": 20, "firewood": 10, "coin": 40 * 4, "iron_bar": 30},
	"shop": {"grain": 15 * KG, "firewood": 15, "coin": 60 * 4, "salt": 80 * KG, "linen_strips": 40, "tunic": 10,
		"hood": 10, "cloak": 4, "shoes": 10, "pack": 2},
	"inn": {"grain": 25 * KG, "venison_smoked": 10 * KG, "firewood": 30, "coin": 40 * 4},
	"t_baker": {"grain": 30 * KG, "flour": 15 * KG, "firewood": 20, "coin": 30 * 4},
	"carter": {"grain": 10 * KG, "firewood": 10, "straw": 20, "coin": 20 * 4},
}
## The three town farm households together: 200 kg of food grain and 150 kg of seed, 45 firewood, 60d.
const TOWN_FARMS := {"grain": 350 * KG, "firewood": 45, "coin": 60 * 4}
const LORD := "faction:barony_of_hale"


## How much of an item an owner holds anywhere in the world.
static func _held(w: WorldState, owner: String, item_id: String) -> int:
	var total := 0
	for household_id in w.households:
		total += (w.households[household_id] as Household).stores.count(item_id, owner)
	for station_id in w.stations:
		total += (w.stations[station_id] as Station).pile.count(item_id, owner)
	for pawn_id in w.people:
		total += (w.people[pawn_id] as Pawn).inventory.count(item_id, owner)
	return total


## Checked before the people arrive: their first plans, before the first dawn, can already
## strike deals on the boards (the baker buying firewood from the woodward).
func test_starting_stores_match_the_design() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	for key in STARTING:
		var goods: Dictionary = STARTING[key]
		for item_id in goods:
			assert_eq(_held(w, (h[key] as Household).owner_key(), item_id), int(goods[item_id]), "%s: %s" % [key, item_id])
	for item_id in TOWN_FARMS:
		var total := 0
		for key in ["t_farm_a", "t_farm_b", "t_farm_c"]:
			total += _held(w, (h[key] as Household).owner_key(), item_id)
		assert_eq(total, int(TOWN_FARMS[item_id]), "town farms: %s" % item_id)
	# Seed: a quarter kg for every field tile, in the barns with the food grain.
	for key in ["h_farmer", "t_farm_a", "t_farm_b", "t_farm_c"]:
		var farm: Household = h[key]
		assert_eq(HouseholdPlanner.seed_reserve(w, farm), farm.field_tiles.size() * 250, key + ": seed kept for every tile")
		assert_true(_held(w, farm.owner_key(), "grain") > HouseholdPlanner.seed_reserve(w, farm), key + ": seed and food")
	# The lord's: 20 kg in the hamlet barn, the reeve's 40d working fund and the 300d coffer.
	assert_eq(_held(w, LORD, "grain"), 20 * KG)
	assert_eq(_held(w, LORD, "coin"), (40 + 300) * 4)
	assert_eq((h["reeve"] as Household).stores.count("coin", LORD), 40 * 4, "the working fund is with the reeve")
	assert_eq((h["manor"] as Household).stores.count("coin", LORD), 300 * 4, "the coffer is at the manor")
	# A bucket for every household, and two at each well (the hunter's own included).
	for key in h:
		assert_eq((h[key] as Household).stores.count("bucket"), 1, key + ": a bucket")
	assert_eq(w.stations_of("well").size(), 3)
	for well in w.stations_of("well"):
		assert_eq(well.pile.count("bucket"), 2)
	assert_eq(w.ledger.verify().size(), 0, str(w.ledger.verify()))


func test_day_one_is_early_spring_with_last_years_stores() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	var people := StartingPeople.populate(w, h)
	assert_eq(w.clock.day_index(), 0)
	assert_eq(w.clock.season(), SimClock.Season.SPRING)
	assert_eq(w.clock.hour(), 6)
	# The fields are ploughed but not sown.
	assert_eq(w.crops.size(), 0)
	assert_eq(w.fields.size(), 300 + 600 + 4 * 25)
	for tile in w.fields:
		assert_eq(w.map.get_terrain(tile), Terrain.FIELD)
	# Last year's grain and smoked venison have aged through the winter; nothing has spoiled.
	var aged := {}
	for household_id in w.households:
		for stack in (w.households[household_id] as Household).stores.stacks:
			if stack.item_id in ["grain", "venison_smoked"]:
				aged[stack.item_id] = stack.spoilage
	for s in w.stations_of("barn"):
		for stack in s.pile.stacks:
			assert_true(stack.spoilage > 0.0 and stack.spoilage < 0.5, "barn grain aged %.2f" % stack.spoilage)
	for item_id in ["grain", "venison_smoked"]:
		assert_true(float(aged[item_id]) > 0.0 and float(aged[item_id]) < 0.5, "%s aged %.2f" % [item_id, aged[item_id]])
	# Everyone is dressed (tunic and shoes, last year's) and every household has its trade's tools.
	var count := 0
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		var worn := {}
		for stack in p.worn_clothing():
			worn[stack.item_id] = true
			assert_true(stack.durability >= 1 and stack.durability <= stack.max_durability)
		assert_true(worn.has("tunic") and worn.has("shoes"), p.full_name() + " is dressed")
		count += 1
	assert_eq(count, 36)
	assert_eq(people.size(), 14)
	for key in StartingPeople.HOUSEHOLD_TOOLS:
		var tools: Dictionary = StartingPeople.HOUSEHOLD_TOOLS[key]
		for item_id in tools:
			assert_eq(_held(w, (h[key] as Household).owner_key(), item_id), int(tools[item_id]), "%s: %s" % [key, item_id])


## GDD §26's food check: meals in store against the meals needed before the harvest.
func test_food_in_store_covers_the_wait_for_the_harvest() -> void:
	var w := WorldState.new(1)
	var h := StartingVillage.build(w)
	StartingPeople.populate(w, h)
	var meals := {}
	var people := {}
	for key in h:
		var household: Household = h[key]
		var m := HouseholdPlanner.food_meals(w, household, HouseholdPlanner.seed_reserve(w, household))
		meals[household.settlement] = float(meals.get(household.settlement, 0.0)) + m
		people[household.settlement] = int(people.get(household.settlement, 0)) + household.member_ids.size()
	assert_near(float(meals["hamlet"]), 372.0, 0.5)
	assert_near(float(meals["hale_market"]), 800.0, 0.5)
	# The harvest comes about 10 days in (sown in the first days of spring, 7 days to ripen);
	# 2 meals a day each until then.
	for settlement in meals:
		var needed := int(people[settlement]) * 2 * 10
		assert_true(float(meals[settlement]) > needed * 1.4, "%s: %.0f meals for %d needed" % [settlement, meals[settlement], needed])


func test_village_is_deterministic() -> void:
	var a := WorldState.new(9)
	var b := WorldState.new(9)
	StartingVillage.build(a)
	StartingVillage.build(b)
	assert_eq(a.compute_hash(), b.compute_hash())
	var c := WorldState.new(10)
	StartingVillage.build(c)
	assert_ne(a.trees.keys(), c.trees.keys(), "another seed, another forest")
