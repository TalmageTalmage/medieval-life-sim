class_name FloraSystem
extends SimSystem
## Plants over time, daily at 05:00 (GDD §31).
##   Deadwood: mature trees drop it (1 bundle per 25 trees a day) on forest floor near them.
##   Regrowth: each mature tree spreads a sapling onto open forest floor near it with the
##     tree's spread chance a day (3%: about 120 a year across a forest of 250), unless the
##     spot is already crowded; saplings mature after the tree's grow_days (32 days).
## Crop growth with weather, and frost, come in step 6; until then a sown field is ripe
## after the plant's grow_days.

const RUN_HOUR := 5
const DEADWOOD_RADIUS := 3
const MAX_DEADWOOD_PER_TILE := 4
const SPREAD_RADIUS := 4
## No new sapling where this many trees already stand within 2 tiles.
const CROWDED := 3


func get_id() -> StringName:
	return &"flora"


func run(world: WorldState, _tick: int) -> void:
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
