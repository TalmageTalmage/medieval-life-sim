class_name FloraSystem
extends SimSystem
## Plants over time (GDD §31), hourly.
##   Frost: any hour below 0 °C kills every crop still in the field that frost kills
##     (wheat), ripe or not: in practice, the first night of winter.
##   Dry spells: each summer day of a dry spell (Weather) takes a quarter of the crop's
##     dry-spell loss off the yield of every crop in the field, so a summer spent in a
##     dry spell costs wheat its full 30%. A tile harvested gives its sheaf with a chance
##     equal to its yield.
##   Daily at 05:00, trees:
##   Deadwood: mature trees drop it (1 bundle per 25 trees a day) on forest floor near them.
##   Regrowth: each mature tree spreads a sapling onto open forest floor near it with the
##     tree's spread chance a day (3%: about 120 a year across a forest of 250), unless the
##     spot is already crowded; saplings mature after the tree's grow_days (32 days).
## A sown field is ripe after the plant's grow_days.

const RUN_HOUR := 5
const DEADWOOD_RADIUS := 3
const MAX_DEADWOOD_PER_TILE := 4
const SPREAD_RADIUS := 4
## No new sapling where this many trees already stand within 2 tiles.
const CROWDED := 3
## Days of dry spell that take a crop's whole dry-spell loss: a whole summer.
const DRY_SPELL_DAYS_FOR_FULL_LOSS := SimClock.DAYS_PER_SEASON


func get_id() -> StringName:
	return &"flora"


func run(world: WorldState, tick: int) -> void:
	if world.weather.is_frost(tick):
		frost(world)
	if world.clock.hour() == RUN_HOUR:
		if world.clock.season() == SimClock.Season.SUMMER and world.weather.is_dry_spell():
			dry_spell_day(world)
		_trees(world)


## Kills the crops in the field that frost kills. Returns how many tiles died.
static func frost(world: WorldState) -> int:
	var killed := 0
	var tiles := world.crops.keys()
	tiles.sort()
	for tile in tiles:
		var crop: Dictionary = world.crops[tile]
		if world.content.plant(str(crop["plant"])).killed_by_frost:
			world.crops.erase(tile)
			killed += 1
	if killed > 0:
		world.record_event({"type": "frost", "tiles": killed})
	return killed


## One day of a summer dry spell: each crop in the field loses part of its yield.
static func dry_spell_day(world: WorldState) -> void:
	var tiles := world.crops.keys()
	tiles.sort()
	for tile in tiles:
		var crop: Dictionary = world.crops[tile]
		var loss := world.content.plant(str(crop["plant"])).dry_spell_yield_loss
		if loss > 0.0:
			crop["yield"] = maxf(crop_yield(crop) - loss / DRY_SPELL_DAYS_FOR_FULL_LOSS, 1.0 - loss)


## The share of a full harvest a crop will give (1 unless weather has hurt it).
static func crop_yield(crop: Dictionary) -> float:
	return float(crop.get("yield", 1.0))


func _trees(world: WorldState) -> void:
	var tree_def := world.content.plant("tree")
	var rng := world.rng.stream("flora")
	var day := world.clock.day_index()
	var tiles := world.trees.keys()
	tiles.sort()
	for tile in tiles:
		var tree: Dictionary = world.trees[tile]
		if tree["stage"] != "mature":
			if day - int(tree["since"]) >= int(tree_def.grow_days):
				world.trees[tile] = {"stage": "mature", "since": day}
			continue
		if rng.randf() < tree_def.deadwood_per_day:
			var spot: Vector2i = tile + Vector2i(rng.randi_range(-DEADWOOD_RADIUS, DEADWOOD_RADIUS),
				rng.randi_range(-DEADWOOD_RADIUS, DEADWOOD_RADIUS))
			if _open_forest(world, spot):
				var bundles: int = world.deadwood.get(spot, 0)
				if bundles < MAX_DEADWOOD_PER_TILE:
					world.deadwood[spot] = bundles + 1
		if rng.randf() < tree_def.spread_per_day:
			var spot: Vector2i = tile + Vector2i(rng.randi_range(-SPREAD_RADIUS, SPREAD_RADIUS),
				rng.randi_range(-SPREAD_RADIUS, SPREAD_RADIUS))
			if _open_forest(world, spot) and not world.deadwood.has(spot) and _neighbours(world, spot) < CROWDED:
				world.trees[spot] = {"stage": "sapling", "since": day}


static func _open_forest(world: WorldState, spot: Vector2i) -> bool:
	return world.map.get_terrain(spot) == Terrain.FOREST and not world.trees.has(spot) \
		and not world.plan.beyond_stream(spot) and world.station_at(spot) == null and world.building_at(spot) == null


static func _neighbours(world: WorldState, spot: Vector2i) -> int:
	var n := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if world.trees.has(spot + Vector2i(dx, dy)):
				n += 1
	return n
