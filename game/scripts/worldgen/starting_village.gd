class_name StartingVillage
extends RefCounted
## Builds the Phase 1 starting state on a new world (GDD §22-26): the Barony of
## Hale, its households in their cottages, the lord's barns and bakehouses, the
## smithy, inn and manor, the commons, the woodward's and hunter's yards, field
## strips, the lord's forest (250 mature trees about the woodward's yard and a stand of 100
## north of Hale Market) and its 16 deer, rights and licences, and every
## household's starting stores. It is day 1 of spring: last year's harvest is in
## store and the fields are ploughed but not yet sown. People are added in step 4b.
##
## Buildings use the compact footprints in data/buildings (a cottage is 5 x 3
## tiles, 7.5 x 4.5 m). Each has thin walls and one door.

const BARONY := "barony_of_hale"
const HAMLET := "hamlet"
const TOWN := "hale_market"
const TREES := 250
## Trees thin out with distance from the woodward's yard: chance exp(-distance / 70), at least 3%.
const TREE_SPREAD := 70.0
const TREE_FLOOR := 0.03
## A stand of trees in the forest north of Hale Market, so the townsfolk have deadwood to
## gather near home: this many, thinning out with distance from its middle (exp(-d / 30)).
const TOWN_STAND := 100
const TOWN_STAND_SPREAD := 30.0
const START_FUEL_HOURS := 4.0
const KG := 1000
## Seed corn kept for each field tile (wheat: 0.25 kg).
const SEED_PER_TILE_G := 250


## Returns the households by key: "h_farmer", "h_baker", "woodward", "hunter", "reeve",
## "manor", "smith", "shop", "inn", "t_baker", "carter", "t_farm_a", "t_farm_b", "t_farm_c".
static func build(world: WorldState) -> Dictionary:
	var plan := world.plan
	var lord := Ownership.faction(BARONY)
	world.add_faction(BARONY, "Barony of Hale", TOWN)
	world.ownership.set_owner("lords_forest", lord)
	var yard := plan.woodward_yard.position
	var hunt := plan.hunter_site.position

	# Households in their homes (GDD §23-24). Beds sleep two.
	var h := {}
	h["h_farmer"] = _home(world, "Croft", "farmer", HAMLET, "cottage", Vector2i(28, 120), false, "east", 2)
	h["h_baker"] = _home(world, "Baxter", "baker", HAMLET, "cottage", Vector2i(30, 106), false, "south", 1)
	h["woodward"] = _home(world, "Woodward", "woodward", HAMLET, "cottage", yard + Vector2i(1, 1), false, "south", 2)  # a bed for the lodger
	h["hunter"] = _home(world, "Fowler", "hunter", HAMLET, "cottage", hunt + Vector2i(1, 1), false, "south", 1)
	h["reeve"] = _home(world, "Reeve", "reeve", HAMLET, "cottage", Vector2i(54, 108), false, "south", 1)
	h["manor"] = _home(world, "de Hale", "manor", TOWN, "manor", Vector2i(474, 94), true, "east", 3, 2)
	h["smith"] = _home(world, "Smith", "smith", TOWN, "cottage", Vector2i(512, 94), false, "south", 2)
	h["shop"] = _home(world, "Mercer", "shop", TOWN, "shop", Vector2i(512, 102), false, "west", 1)
	h["inn"] = _home(world, "Tavener", "inn", TOWN, "inn", Vector2i(512, 108), true, "west", 4)  # 2 for the family, 2 for guests
	h["t_baker"] = _home(world, "Pistor", "baker", TOWN, "cottage", Vector2i(482, 122), false, "north", 1)
	h["carter"] = _home(world, "Carter", "carter", TOWN, "cottage", Vector2i(494, 124), false, "north", 1)
	h["t_farm_a"] = _home(world, "Akerman", "farmer", TOWN, "cottage", Vector2i(474, 118), false, "north", 2)
	h["t_farm_b"] = _home(world, "Bond", "farmer", TOWN, "cottage", Vector2i(474, 123), false, "north", 2)
	h["t_farm_c"] = _home(world, "Wheeler", "farmer", TOWN, "cottage", Vector2i(474, 128), false, "north", 2)
	var woodward: Household = h["woodward"]
	var hunter: Household = h["hunter"]
	var smith: Household = h["smith"]

	# The hamlet: commons, the lord's barn and bakehouse (GDD §22-23).
	var hamlet_well := _station(world, "well", Vector2i(47, 115), Ownership.commons(HAMLET))
	var cross := _station(world, "market_cross", Vector2i(44, 115), Ownership.commons(HAMLET))
	world.market.add_board(world, HAMLET, cross.id)
	_station(world, "threshing_floor", Vector2i(40, 125), Ownership.commons(HAMLET))
	var hamlet_barn: Station = _workplace(world, "barn", Vector2i(50, 123), true, "north", lord, 0, ["barn"])[0]
	var hamlet_bake := _workplace(world, "bakehouse", Vector2i(36, 106), true, "south", lord, 0, ["oven", "quern"])
	# The woodward's yard and the hunter's cottage (open-air work, and the smokehouse).
	_station(world, "sawpit", yard + Vector2i(7, 2), woodward.owner_key(), woodward.id)
	_station(world, "workbench", yard + Vector2i(9, 2), woodward.owner_key(), woodward.id)
	var block := _station(world, "chopping_block", yard + Vector2i(6, 6), woodward.owner_key(), woodward.id)
	_station(world, "charcoal_clamp", yard + Vector2i(9, 7), woodward.owner_key(), woodward.id)
	_workplace(world, "smokehouse", hunt + Vector2i(6, 1), false, "south", hunter.owner_key(), hunter.id, ["smokehouse"])
	_station(world, "butchering_block", hunt + Vector2i(7, 5), hunter.owner_key(), hunter.id)
	# The hunter lives 200 tiles from the hamlet's well, so he has his own.
	_station(world, "well", hunt + Vector2i(4, 5), hunter.owner_key(), hunter.id)
	_station(world, "tanning_pit", hunt + Vector2i(9, 5), hunter.owner_key(), hunter.id)  # D35
	# Hale Market: the square, the commons, the lord's barn and bakehouse, the smithy.
	var square := _station(world, "market_square", Vector2i(500, 110), Ownership.commons(TOWN))
	world.market.add_board(world, TOWN, square.id)
	# The carter's mule cart, standing in the square for the night (GDD §24.1).
	world.add_cart((h["carter"] as Household).id,
		{HAMLET: cross.tile + Vector2i(0, 1), TOWN: square.tile + Vector2i(0, 1)}, TOWN)
	# The woodward's woodpiles by each stop (D45): firewood waits for the cart in the hamlet, and
	# for buyers in town.
	_station(world, "woodpile", cross.tile + Vector2i(-2, 1), woodward.owner_key(), woodward.id)
	_station(world, "woodpile", square.tile + Vector2i(2, 1), woodward.owner_key(), woodward.id)
	# Everyone starts out knowing both boards' prices, as they stood at the start.
	for key in h:
		for settlement in [HAMLET, TOWN]:
			(h[key] as Household).known_boards[settlement] = {"day": 0, "offered": null}
	var town_well := _station(world, "well", Vector2i(503, 113), Ownership.commons(TOWN))
	_station(world, "threshing_floor", Vector2i(504, 128), Ownership.commons(TOWN))
	var town_barn: Station = _workplace(world, "barn", Vector2i(482, 94), true, "south", lord, 0, ["barn"])[0]
	var town_bake := _workplace(world, "bakehouse", Vector2i(488, 122), true, "north", lord, 0, ["oven", "quern"])
	var forge: Station = _workplace(world, "smithy", Vector2i(518, 94), false, "south", smith.owner_key(), smith.id, ["forge"])[0]
	# The smith's pottery (D39): wheel, drying shelf and kiln in the yard south of the smithy, and
	# the clay pit on the town's pasture.
	_station(world, "potters_wheel", Vector2i(518, 100), smith.owner_key(), smith.id)
	_station(world, "drying_shelf", Vector2i(520, 100), smith.owner_key(), smith.id)
	_station(world, "kiln", Vector2i(522, 100), smith.owner_key(), smith.id)
	_station(world, "clay_pit", Vector2i(476, 145), Ownership.commons(TOWN))
	# The shop's workbench, for its leatherwork (D35): in the shop, where there's room.
	var shop_home: Household = h["shop"]
	for tile in _spots(world.building_at(shop_home.home_tile)):
		if world.station_at(tile) == null:
			_station(world, "workbench", tile, shop_home.owner_key(), shop_home.id)
			break
	# And its loom, for the linen it weaves (D38).
	for tile in _spots(world.building_at(shop_home.home_tile)):
		if world.station_at(tile) == null:
			_station(world, "loom", tile, shop_home.owner_key(), shop_home.id)
			break

	# Rights and licences (GDD §9.5, §25).
	var own := world.ownership
	var RK := Ownership.RightKind
	own.grant(RK.LICENSED, "cutting_licence", "lords_forest", woodward.owner_key(), lord, 0)
	own.grant(RK.LICENSED, "hunting_licence", "lords_forest", hunter.owner_key(), lord, 0)
	own.grant(RK.COMMUNAL, "deadwood_gathering", "lords_forest", Ownership.members(BARONY), lord, 0)
	for s in hamlet_bake:
		own.grant(RK.RENTED, Ownership.RIGHT_USE, s.subject(), (h["h_baker"] as Household).owner_key(), lord, 0)
	for s in town_bake:
		own.grant(RK.RENTED, Ownership.RIGHT_USE, s.subject(), (h["t_baker"] as Household).owner_key(), lord, 0)
	# Anyone in the settlement may mill and bake at the lord's bakehouse, paying the tenant in kind.
	for s in hamlet_bake:
		own.grant(RK.COMMUNAL, Ownership.RIGHT_USE, s.subject(), Ownership.residents(HAMLET), lord, 0)
	for s in town_bake:
		own.grant(RK.COMMUNAL, Ownership.RIGHT_USE, s.subject(), Ownership.residents(TOWN), lord, 0)
	own.grant(RK.ENTRUSTED, Ownership.RIGHT_HANDLE, Ownership.goods_of(lord), (h["reeve"] as Household).owner_key(), lord, 0)
	own.grant(RK.ENTRUSTED, Ownership.RIGHT_HANDLE, Ownership.goods_of(lord), (h["manor"] as Household).owner_key(), lord, 0)
	own.grant(RK.ENTRUSTED, Ownership.RIGHT_USE, hamlet_barn.subject(), (h["reeve"] as Household).owner_key(), lord, 0)
	own.grant(RK.ENTRUSTED, Ownership.RIGHT_USE, town_barn.subject(), (h["manor"] as Household).owner_key(), lord, 0)
	own.grant(RK.RENTED, Ownership.RIGHT_USE, hamlet_barn.subject(), (h["h_farmer"] as Household).owner_key(), lord, 0)
	for key in ["t_farm_a", "t_farm_b", "t_farm_c"]:
		own.grant(RK.RENTED, Ownership.RIGHT_USE, town_barn.subject(), (h[key] as Household).owner_key(), lord, 0)

	_set_dues(h)

	# Field strips (GDD §22): the hamlet's field is the farmer's; the town's is split three ways.
	_fields(world, plan.hamlet_field, [[h["h_farmer"], 300]])
	_fields(world, plan.town_field, [[h["t_farm_a"], 200], [h["t_farm_b"], 200], [h["t_farm_c"], 200]])
	_flax_plots(world, h)
	_pots(world, h)
	_plant_forest(world)
	FaunaSystem.release_herd(world, "deer")  # the lord's deer (GDD §31)
	_stock_everyone(world, h, hamlet_barn, town_barn, hamlet_well, town_well, forge, block)
	return h


## Yearly dues (GDD §25), all due at the end of autumn (day 12 of the year): rent
## (4d; farmers 6d; the inn 8d; not the reeve, the manor or the hamlet baker, whose cottage by the
## lord's bakehouse goes with its lease, D49), the bakers' oven and
## mill lease (2d, D44), the woodward's cutting licence (4d), the hunter's hunting licence (3d).
## Hamlet households pay the reeve; town households the steward.
const DUES_DAY := 12


static func _set_dues(h: Dictionary) -> void:
	for key in h:
		var household: Household = h[key]
		var to := "reeve" if household.settlement == HAMLET else "steward"
		var dues: Array = []
		var lease_home := household.role == "baker" and household.settlement == HAMLET  # D49
		if household.role != "reeve" and household.role != "manor" and not lease_home:
			var rent := 24 if household.role == "farmer" else (32 if household.role == "inn" else 16)
			dues.append({"what": "Rent", "amount_f": rent, "due_day_of_year": DUES_DAY, "to": to})
		if household.role == "baker":
			dues.append({"what": "Oven & mill lease", "amount_f": 8, "due_day_of_year": DUES_DAY, "to": to})
		if household.role == "woodward":
			dues.append({"what": "Cutting licence", "amount_f": 16, "due_day_of_year": DUES_DAY, "to": to})
		if household.role == "hunter":
			dues.append({"what": "Hunting licence", "amount_f": 12, "due_day_of_year": DUES_DAY, "to": to})
		household.dues = dues


## A household and its home: hearth(s) in the middle, then the spot where its
## stores are kept, then a table; beds go in the far corners.
static func _home(world: WorldState, name: String, role: String, settlement: String, building_id: String,
		position: Vector2i, rotated: bool, door: String, beds: int, hearths: int = 1) -> Household:
	var household := world.add_household(name, settlement, BARONY)
	household.role = role
	var owner := household.owner_key()
	var b := world.add_building(building_id, position, rotated, door, owner, household.id)
	household.home_rect = b.rect
	var spots := _spots(b)
	for i in hearths:
		var hearth := _station(world, "hearth", spots.pop_front(), owner, household.id)
		hearth.fuel_hours = START_FUEL_HOURS  # banked overnight
	household.home_tile = spots.pop_front()
	_station(world, "table", spots.pop_front(), owner, household.id)
	for i in beds:
		_station(world, "bed", spots.pop_back(), owner, household.id)
	return household


## A building with workstations inside, from the middle outward.
static func _workplace(world: WorldState, building_id: String, position: Vector2i, rotated: bool, door: String,
		owner: String, household_id: int, station_ids: Array) -> Array[Station]:
	var b := world.add_building(building_id, position, rotated, door, owner, household_id)
	var spots := _spots(b)
	var out: Array[Station] = []
	for def_id in station_ids:
		out.append(_station(world, def_id, spots.pop_front(), owner, household_id))
	return out


## Floor tiles to furnish, middle first, leaving the doorway clear.
static func _spots(b: Building) -> Array[Vector2i]:
	var spots := b.floor_tiles_by_centrality()
	spots.erase(b.door_inside)
	return spots


static func _station(world: WorldState, def_id: String, tile: Vector2i, owner: String, household_id: int = 0) -> Station:
	if world.station_at(tile) != null:
		push_error("StartingVillage: two stations at %s" % tile)
	return world.add_station(def_id, tile, owner, household_id)


## Cooking pots (D39): every household has one, part worn (25-100% of its life left), and the
## smith has 4 new ones for sale.
const SMITH_POTS := 4


static func _pots(world: WorldState, h: Dictionary) -> void:
	var rng := world.rng.stream("pots")
	for key in h:
		var household: Household = h[key]
		var pot: ItemStack = world.create_items(household.stores, "pot", 1, household.owner_key(), "worldgen")[0]
		pot.durability = maxi(roundi(pot.max_durability * rng.randf_range(0.25, 1.0)), 1)
	var smith: Household = h["smith"]
	_stock(world, smith.stores, smith.owner_key(), {"pot": SMITH_POTS})


## The farms' flax (D38): each farm's plot beside its cottage (field tiles kept for flax, column
## by column), its retting pit on the stream's bank west of the hamlet, and seed for its plot.
const FLAX_FARMS := ["h_farmer", "t_farm_a", "t_farm_b", "t_farm_c"]
const RETTING_PIT_Y := 121
const FLAX_SEED_SPARE_G := 100


static func _flax_plots(world: WorldState, h: Dictionary) -> void:
	var plan := world.plan
	var seed_per_tile := world.content.plant("flax").seed_per_tile
	for i in FLAX_FARMS.size():
		var farm: Household = h[FLAX_FARMS[i]]
		var rect: Rect2i = plan.flax_plots[i]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y)
				world.fields[tile] = farm.owner_key()
				world.field_plants[tile] = "flax"
				farm.flax_tiles.append(tile)
		var y := RETTING_PIT_Y + 2 * i
		_station(world, "retting_pit", Vector2i(plan.stream_x[y] + WorldPlan.STREAM_WIDTH, y), farm.owner_key(), farm.id)
		_stock(world, farm.stores, farm.owner_key(), {"flax_seed": farm.flax_tiles.size() * seed_per_tile + FLAX_SEED_SPARE_G})


## Gives out a field's tiles, column by column, in strips of the given sizes.
static func _fields(world: WorldState, rect: Rect2i, strips: Array) -> void:
	var tiles: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			tiles.append(Vector2i(x, y))
	var index := 0
	for strip in strips:
		var holder: Household = strip[0]
		for i in int(strip[1]):
			world.fields[tiles[index]] = holder.owner_key()
			holder.field_tiles.append(tiles[index])
			index += 1


static func _plant_forest(world: WorldState) -> void:
	var rng := world.rng.stream("flora")
	var plan := world.plan
	var center := Vector2(plan.woodward_yard.get_center())
	var attempts := 0
	while world.trees.size() < TREES and attempts < 400000:
		attempts += 1
		var x := rng.randi_range(0, plan.width - 1)
		var y := rng.randi_range(0, plan.forest_edge_y[x] - 1)
		var tile := Vector2i(x, y)
		if world.trees.has(tile) or world.map.get_terrain(tile) != Terrain.FOREST or plan.beyond_stream(tile):
			continue
		var chance := maxf(exp(-Vector2(tile).distance_to(center) / TREE_SPREAD), TREE_FLOOR)
		if rng.randf() < chance:
			world.trees[tile] = {"stage": "mature", "since": -SimClock.DAYS_PER_YEAR * 3}
	# The town's stand, in the forest north of the square.
	var town_x := plan.town_square.get_center().x
	var stand := Vector2(town_x, plan.forest_edge_y[town_x] - 12)
	var planted := 0
	attempts = 0
	while planted < TOWN_STAND and attempts < 400000:
		attempts += 1
		var x := rng.randi_range(maxi(town_x - 90, 0), mini(town_x + 70, plan.width - 1))
		var y := rng.randi_range(0, plan.forest_edge_y[x] - 1)
		var tile := Vector2i(x, y)
		if world.trees.has(tile) or world.map.get_terrain(tile) != Terrain.FOREST or plan.beyond_stream(tile):
			continue
		if rng.randf() < exp(-Vector2(tile).distance_to(stand) / TOWN_STAND_SPREAD):
			world.trees[tile] = {"stage": "mature", "since": -SimClock.DAYS_PER_YEAR * 3}
			planted += 1


## Starting stores (GDD §26). Quantities in grams for grain, flour, venison and salt.
static func _stock_everyone(world: WorldState, h: Dictionary, hamlet_barn: Station, town_barn: Station,
		hamlet_well: Station, town_well: Station, forge: Station, block: Station) -> void:
	var lord := Ownership.faction(BARONY)
	var hamlet_farmer: Household = h["h_farmer"]
	_stock(world, hamlet_barn.pile, hamlet_farmer.owner_key(), {"grain": 90 * KG + 300 * SEED_PER_TILE_G})
	_stock(world, hamlet_farmer.stores, hamlet_farmer.owner_key(), {"firewood": 20, "coin": 30 * 4})
	_stock(world, (h["h_baker"] as Household).stores, (h["h_baker"] as Household).owner_key(),
		{"grain": 25 * KG, "flour": 10 * KG, "bread": 8, "firewood": 12, "coin": 30 * 4})
	var woodward: Household = h["woodward"]
	_stock(world, woodward.stores, woodward.owner_key(),
		{"grain": 25 * KG, "firewood": 40, "plank": 8, "charcoal": 10, "flail": 1, "coin": 25 * 4})
	_stock(world, block.pile, woodward.owner_key(), {"log": 6})
	_stock(world, (h["hunter"] as Household).stores, (h["hunter"] as Household).owner_key(),
		{"grain": 10 * KG, "venison_smoked": 12 * KG, "firewood": 12, "coin": 15 * 4})
	var reeve: Household = h["reeve"]
	_stock(world, reeve.stores, reeve.owner_key(), {"grain": 10 * KG, "firewood": 10, "coin": 20 * 4})
	_stock(world, reeve.stores, lord, {"coin": 40 * 4})  # the lord's working fund, held by the reeve
	_stock(world, hamlet_barn.pile, lord, {"grain": 20 * KG})  # the lord's reserve
	var town_farms := [[h["t_farm_a"], 80, 200 * SEED_PER_TILE_G], [h["t_farm_b"], 60, 200 * SEED_PER_TILE_G],
		[h["t_farm_c"], 60, 200 * SEED_PER_TILE_G]]
	for f in town_farms:
		var farm: Household = f[0]
		_stock(world, town_barn.pile, farm.owner_key(), {"grain": int(f[1]) * KG + int(f[2])})
		_stock(world, farm.stores, farm.owner_key(), {"firewood": 15, "coin": 20 * 4})
	var manor: Household = h["manor"]
	_stock(world, manor.stores, manor.owner_key(), {"grain": 60 * KG, "venison_smoked": 20 * KG, "firewood": 40})
	_stock(world, manor.stores, lord, {"coin": 300 * 4})  # the lord's coffer
	var smith: Household = h["smith"]
	_stock(world, smith.stores, smith.owner_key(), {"grain": 15 * KG, "firewood": 10, "coin": 40 * 4})
	_stock(world, forge.pile, smith.owner_key(), {"charcoal": 20, "iron_bar": 30})
	var shop: Household = h["shop"]
	_stock(world, shop.stores, shop.owner_key(), {"grain": 15 * KG, "firewood": 15, "coin": 60 * 4,
		"salt": 80 * KG, "linen_strips": 40, "tunic": 10, "hood": 10, "cloak": 4, "shoes": 10, "pack": 2})
	_stock(world, (h["inn"] as Household).stores, (h["inn"] as Household).owner_key(),
		{"grain": 25 * KG, "venison_smoked": 10 * KG, "firewood": 30, "coin": 40 * 4})
	_stock(world, (h["t_baker"] as Household).stores, (h["t_baker"] as Household).owner_key(),
		{"grain": 30 * KG, "flour": 15 * KG, "firewood": 20, "coin": 30 * 4})
	_stock(world, (h["carter"] as Household).stores, (h["carter"] as Household).owner_key(),
		{"grain": 10 * KG, "firewood": 10, "straw": 20, "coin": 20 * 4})
	# A bucket for every household, and two at each well, the hunter's own included (GDD §26).
	for key in h:
		var household: Household = h[key]
		_stock(world, household.stores, household.owner_key(), {"bucket": 1})
	_stock(world, hamlet_well.pile, Ownership.commons(HAMLET), {"bucket": 2})
	_stock(world, town_well.pile, Ownership.commons(TOWN), {"bucket": 2})
	var hunter: Household = h["hunter"]
	for well in world.stations_of("well"):
		if well.household_id == hunter.id:
			_stock(world, well.pile, hunter.owner_key(), {"bucket": 2})  # his own well's
	# Last year's food has aged through the winter.
	SpoilageSystem.age_starting_stores(world)


static func _stock(world: WorldState, inv: Inventory, owner: String, goods: Dictionary) -> void:
	for item_id in goods:
		world.create_items(inv, item_id, int(goods[item_id]), owner, "worldgen")
