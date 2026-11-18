class_name JobScripts
extends RefCounted
## Builders for common sequences of actions (see JobSystem for the action types).
## In 4b the AI's job givers use these; until then they drive tests and the demo.


static func go(tile: Vector2i) -> Dictionary:
	return {"type": "move", "to": tile}


static func work_at(station: Station, recipe_id: String, count: int = 1) -> Array:
	return [go(station.tile), {"type": "work", "recipe": recipe_id, "station": station.id, "count": count}]


static func work_site(recipe_id: String, site: Vector2i) -> Array:
	return [go(site), {"type": "work", "recipe": recipe_id, "station": 0, "site": site}]


static func take(place: String, item_id: String, qty: int, owner: String = "") -> Dictionary:
	if owner != "":
		return {"type": "take", "place": place, "item": item_id, "qty": qty, "owner": owner}
	return {"type": "take", "place": place, "item": item_id, "qty": qty}


static func stash(place: String) -> Dictionary:
	return {"type": "stash", "place": place}


static func drop(place: String, item_id: String, qty: int = 0) -> Dictionary:
	return {"type": "drop", "place": place, "item": item_id, "qty": qty}


## The household station of a kind (its hearth, its chopping block...), or null.
static func household_station(world: WorldState, household_id: int, def_id: String) -> Station:
	for s in world.stations_of(def_id):
		if s.household_id == household_id:
			return s
	return null


## The nearest mature tree to a tile (ties broken by position, so it's deterministic).
static func nearest_tree(world: WorldState, from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	var tiles := world.trees.keys()
	tiles.sort()
	for tile in tiles:
		if world.trees[tile]["stage"] != "mature":
			continue
		var d := Vector2(from).distance_squared_to(Vector2(tile))
		if d < best_d:
			best_d = d
			best = tile
	return best


## The demo woodcutting round: fell the nearest tree, carry the three logs to the
## chopping block one at a time, split them, carry a load of firewood home, and
## feed the hearth. Needs a Strength of about 7 to carry a log and an axe together.
static func woodcutting_round(world: WorldState, p: Pawn) -> Array:
	var h: Household = world.households[p.household_id]
	var block := household_station(world, h.id, "chopping_block")
	var hearth := household_station(world, h.id, "hearth")
	var tree := nearest_tree(world, block.tile)
	var block_pile := "station:%d" % block.id
	var at_tree := WorldState.ground_ref(tree)
	var out := []
	out.append_array(work_site("fell_tree", tree))
	out.append(go(block.tile))
	out.append(drop(block_pile, "log"))
	for i in 2:
		out.append(go(tree))
		out.append(take(at_tree, "log", 1))
		out.append(go(block.tile))
		out.append(drop(block_pile, "log"))
	out.append({"type": "work", "recipe": "split_firewood", "station": block.id, "count": 3})
	out.append(take(block_pile, "firewood", 8))
	out.append(go(h.home_tile))
	out.append(drop("home:%d" % h.id, "firewood"))
	out.append({"type": "fuel", "station": hearth.id, "units": 1})
	return out
