extends RefCounted
## Work at a household's trade, in working hours, toward the stock the household
## planner sets (its targets) and boosted by the planner's agenda. The fallback
## numbers are used only by a household that has no plan yet.

const LOGS_LOW := 4
const FIREWOOD_TARGET := 40
const PLANKS_TARGET := 8
const CHARCOAL_TARGET := 10
const BREAD_TARGET := 16
## Dough for one baking (bake_bread), and the hours to knead it, carry it and bake it.
const DOUGH_PER_BAKE := 4
const BREAD_PER_BAKE := 8
const KNEAD_AND_BAKE_HOURS := 2.0
const SHEAF_KG := 3.0


class Woodward extends JobGiver:
	func kind() -> String:
		return "woodward"

	## Firewood the household keeps at home for its own hearth before anything else.
	const OWN_FIREWOOD_LOW := 3

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or ctx.household.role != "woodward" or not ctx.is_adult():
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var block := ctx.home_station("chopping_block")
		var clamp := ctx.home_station("charcoal_clamp")
		var sawpit := ctx.home_station("sawpit")
		if block == null:
			return {}
		var logs := block.pile.count("log", key)
		var block_firewood := block.pile.count("firewood", key)
		var axe: Variant = ctx.fetch_tool("axe")
		# No firewood at home for their own hearth: a chore, before any trade work (any time of day).
		if ctx.home_count("firewood") < OWN_FIREWOOD_LOW and ctx.is_daytime() and ctx.is_free("ww:%d:own_fuel" % hid):
			if block_firewood > 0:
				var n := mini(block_firewood, floori(ctx.room_kg() / 5.0))
				if n > 0:
					return job(70.0, "ww:%d:own_fuel" % hid, haul_home(ctx, block, "firewood", n))
			elif logs >= 1 and axe != null:
				var actions: Array = []
				actions.append_array(axe)
				actions.append(JobScripts.go(block.tile))
				actions.append({"type": "work", "recipe": "split_firewood", "station": block.id, "count": 1})
				return job(70.0, "ww:%d:own_fuel" % hid, actions)
		if not ctx.is_work_time():
			return {}
		# Bring finished work home first.
		if clamp != null and clamp.batch.is_empty() and clamp.pile.count("charcoal", key) > 0 and ctx.is_free("ww:%d:charcoal_home" % hid):
			return job(58.0, "ww:%d:charcoal_home" % hid, haul_home(ctx, clamp, "charcoal", 20))
		if sawpit != null and sawpit.pile.count("plank", key) > 0 and ctx.is_free("ww:%d:planks_home" % hid):
			return job(57.0, "ww:%d:planks_home" % hid, haul_home(ctx, sawpit, "plank", 6))
		var workbench := ctx.home_station("workbench")
		if workbench != null and workbench.pile.count("arrow", key) > 0 and ctx.is_free("ww:%d:arrows_home" % hid):
			return job(57.0, "ww:%d:arrows_home" % hid, haul_home(ctx, workbench, "arrow", workbench.pile.count("arrow", key)))
		if workbench != null and workbench.pile.count("flail", key) > 0 and ctx.is_free("ww:%d:flails_home" % hid):
			return job(57.0, "ww:%d:flails_home" % hid, haul_home(ctx, workbench, "flail", workbench.pile.count("flail", key)))
		if block_firewood > 0 and ctx.is_free("ww:%d:firewood_home" % hid):
			var n := mini(block_firewood, floori(ctx.room_kg() / 5.0))
			if n > 0:
				return job(57.0, "ww:%d:firewood_home" % hid, haul_home(ctx, block, "firewood", n))
		# The woodpiles (D45): the takings home, and firewood to the hamlet's woodpile for the cart.
		var stack := Woodpiles.pile_in(ctx.world, ctx.household, ctx.household.settlement)
		if stack != null:
			var takings := stack.pile.count("coin", key)
			if takings > 0 and ctx.is_free("ww:%d:takings" % hid):
				return job(57.0, "ww:%d:takings" % hid, haul_home(ctx, stack, "coin", takings))
			if ctx.is_free("ww:%d:ship" % hid):
				var spare := ctx.home_count("firewood") - HouseholdPlanner.own_use(ctx.plan(), "firewood") \
					if ctx.plan().has("fuel") else 0
				var n := mini(mini(Woodpiles.to_ship(ctx.world, ctx.household, ctx.plan()), spare),
					floori(ctx.room_kg() / ctx.db.item("firewood").weight_kg(1)))
				if n > 0:
					return job(ctx.boosted(55.0, "make", "firewood"), "ww:%d:ship" % hid, [JobScripts.go(ctx.household.home_tile),
						JobScripts.take(home_ref(ctx), "firewood", n, key), JobScripts.go(stack.tile),
						JobScripts.drop("station:%d" % stack.id, "firewood", n)])
		# Fell a tree when the block runs low on logs.
		if logs < LOGS_LOW and axe != null and ctx.is_free("ww:%d:fell" % hid):
			var tree := _nearest_free_tree(ctx, block.tile)
			if tree.x >= 0 and ctx.room_kg() - 2.0 >= 40.0 - 0.001:
				var actions: Array = []
				actions.append_array(axe)
				actions.append_array(JobScripts.work_site("fell_tree", tree))
				var pile := "station:%d" % block.id
				actions.append(JobScripts.go(block.tile))
				actions.append(JobScripts.drop(pile, "log"))
				actions.append(_optional(JobScripts.drop(pile, "bark")))  # the bark stripped from it (D35)
				for i in 2:
					actions.append(JobScripts.go(tree))
					actions.append(JobScripts.take(WorldState.ground_ref(tree), "log", 1))
					actions.append(_optional(JobScripts.take(WorldState.ground_ref(tree), "bark", 2000)))
					actions.append(JobScripts.go(block.tile))
					actions.append(JobScripts.drop(pile, "log"))
					actions.append(_optional(JobScripts.drop(pile, "bark")))
				return job(55.0, "ww:%d:fell" % hid, actions)
		var firewood := HouseholdPlanner.trade_stock(ctx.world, ctx.household, "firewood")
		if logs >= 1 and axe != null and firewood < ctx.target("firewood", FIREWOOD_TARGET) and ctx.is_free("ww:%d:split" % hid):
			var actions: Array = []
			actions.append_array(axe)
			actions.append(JobScripts.go(block.tile))
			actions.append({"type": "work", "recipe": "split_firewood", "station": block.id, "count": mini(logs, 2)})
			return job(ctx.boosted(54.0, "make", "firewood"), "ww:%d:split" % hid, actions)
		var planks := HouseholdPlanner.trade_stock(ctx.world, ctx.household, "plank")
		if sawpit != null and logs >= 1 and planks < ctx.target("plank", PLANKS_TARGET) and ctx.is_free("ww:%d:saw" % hid):
			return job(ctx.boosted(52.0, "make", "plank"), "ww:%d:saw" % hid, [JobScripts.go(block.tile),
				JobScripts.take("station:%d" % block.id, "log", 1),
				JobScripts.go(sawpit.tile), {"type": "work", "recipe": "saw_planks", "station": sawpit.id}])
		var bench := ctx.home_station("workbench")
		# A flail on the shelf: a farm that loses its only one (a fire) can't thresh without it.
		var flails := HouseholdPlanner.trade_stock(ctx.world, ctx.household, "flail")
		if bench != null and flails < ctx.target("flail", 0) and ctx.home_count("plank") >= 1 and ctx.is_free("ww:%d:flail" % hid):
			var made := _at_bench(ctx, bench, "make_flail")
			if not made.is_empty():
				return job(ctx.boosted(51.0, "make", "flail"), "ww:%d:flail" % hid, made)
		var arrows := HouseholdPlanner.trade_stock(ctx.world, ctx.household, "arrow")
		if bench != null and arrows < ctx.target("arrow", 0) and ctx.home_count("plank") >= 1 and ctx.is_free("ww:%d:arrows" % hid):
			var made := _at_bench(ctx, bench, "make_arrows")
			if not made.is_empty():
				return job(ctx.boosted(51.0, "make", "arrow"), "ww:%d:arrows" % hid, made)
		var charcoal := HouseholdPlanner.trade_stock(ctx.world, ctx.household, "charcoal")
		if clamp != null and clamp.batch.is_empty() and logs >= 4 and charcoal < ctx.target("charcoal", CHARCOAL_TARGET) \
				and ctx.is_free("ww:%d:charcoal" % hid):
			var actions: Array = []
			for i in 4:
				actions.append(JobScripts.go(block.tile))
				actions.append(JobScripts.take("station:%d" % block.id, "log", 1))
				actions.append(JobScripts.go(clamp.tile))
				actions.append(JobScripts.drop("station:%d" % clamp.id, "log", 1))
			actions.append({"type": "work", "recipe": "burn_charcoal", "station": clamp.id})
			return job(ctx.boosted(50.0, "make", "charcoal"), "ww:%d:charcoal" % hid, actions)
		return {}

	## One batch of a recipe at the workbench from a plank at home, with a knife (put back
	## after: hands free for logs). [] without a knife.
	static func _at_bench(ctx: AIContext, bench: Station, recipe_id: String) -> Array:
		var knife: Variant = ctx.fetch_tool("knife")
		if knife == null:
			return []
		var actions: Array = []
		actions.append_array(knife)
		actions.append(JobScripts.go(ctx.household.home_tile))
		actions.append(JobScripts.take(home_ref(ctx), "plank", 1, ctx.household.owner_key()))
		actions.append(JobScripts.go(bench.tile))
		actions.append({"type": "work", "recipe": recipe_id, "station": bench.id})
		if not (knife as Array).is_empty():
			actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.drop(home_ref(ctx), "knife"))
		return actions

	static func _nearest_free_tree(ctx: AIContext, from: Vector2i) -> Vector2i:
		var best := Vector2i(-1, -1)
		var best_d := INF
		var tiles := ctx.world.trees.keys()
		tiles.sort()
		for tile in tiles:
			if ctx.world.trees[tile]["stage"] != "mature" or ctx.claimed_sites.has(tile):
				continue
			var d := Vector2(from).distance_squared_to(Vector2(tile))
			if d < best_d:
				best_d = d
				best = tile
		return best


class Baker extends JobGiver:
	func kind() -> String:
		return "baker"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "baker":
			return {}
		var hid := ctx.household.id
		# Bread for the household (2 days) plus the stock kept to sell (the plan's target holds both).
		var wanted := ctx.target("bread", BREAD_TARGET + ctx.members() * 4)
		if ctx.home_count("bread") >= wanted or not ctx.is_free("bake:%d" % hid):
			return {}
		var boost := ctx.boosted(1.0, "make", "bread")
		var home := home_ref(ctx)
		var dough := ctx.home_count("dough")
		var flour := ctx.home_count("flour")
		var water := ctx.home_count("water")
		var oven := ctx.nearest_usable("oven")
		var quern := ctx.nearest_usable("quern")
		if dough >= DOUGH_PER_BAKE and ctx.home_count("firewood") >= 2 and oven != null:
			return job(56.0 * boost, "bake:%d" % hid, [JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "dough", DOUGH_PER_BAKE),
				JobScripts.take(home, "firewood", 2), JobScripts.go(oven.tile),
				{"type": "work", "recipe": "bake_bread", "station": oven.id},
				JobScripts.take("station:%d" % oven.id, "bread", BREAD_PER_BAKE), JobScripts.go(ctx.household.home_tile),
				JobScripts.drop(home, "bread")])
		# Dough keeps 6 hours: knead a whole baking's worth, and only when it can go
		# straight into the oven (firewood for it, and time to bake before the day ends).
		var kneading := DOUGH_PER_BAKE - dough
		if kneading > 0 and flour >= kneading * 1000 and water >= kneading and oven != null \
				and ctx.home_count("firewood") >= 2 and ctx.work_end() - ctx.hour >= KNEAD_AND_BAKE_HOURS:
			var table := ctx.home_station("table")
			if table != null:
				return job(55.0 * boost, "bake:%d" % hid, [JobScripts.go(table.tile),
					{"type": "work", "recipe": "knead_dough", "station": table.id, "count": kneading}])
		if ctx.home_count("grain") >= 1000 and quern != null and flour < 4000:
			var kg := mini(ctx.home_count("grain") / 1000, 4)
			return job(54.0 * boost, "bake:%d" % hid, [JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "grain", kg * 1000),
				JobScripts.go(quern.tile), {"type": "work", "recipe": "mill_flour", "station": quern.id, "count": kg},
				JobScripts.take("station:%d" % quern.id, "flour", kg * 900), JobScripts.go(ctx.household.home_tile),
				JobScripts.drop(home, "flour")])
		return {}


class Farmer extends JobGiver:
	func kind() -> String:
		return "farmer"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "farmer":
			return {}
		var hid := ctx.household.id
		var tiles := ctx.own_field_tiles()
		# Harvest ripe wheat, carrying the sheaves to the threshing floor.
		var ripe: Array[Vector2i] = []
		for tile in tiles:
			if ctx.world.crops.has(tile) and ctx.world.is_ripe(ctx.world.crops[tile]) and not ctx.claimed_sites.has(tile):
				ripe.append(tile)
		var floor_station := ctx.nearest_usable("threshing_floor")
		if not ripe.is_empty() and floor_station != null:
			var sickle: Variant = ctx.fetch_tool("sickle")
			var n := mini(ripe.size(), floori((ctx.room_kg() - 0.5) / SHEAF_KG))
			if sickle != null and n > 0:
				var actions: Array = []
				actions.append_array(sickle)
				for i in n:
					actions.append_array(JobScripts.work_site("harvest_wheat", ripe[i]))
				actions.append(JobScripts.go(floor_station.tile))
				actions.append(JobScripts.drop("station:%d" % floor_station.id, "wheat_sheaf"))
				return job(ctx.boosted(58.0, "harvest"), "harvest:%d:%d,%d" % [hid, ripe[0].x, ripe[0].y], actions)
		# Pull ripe flax before the frost can take it (D38).
		var pull := _pull_flax(ctx)
		if not pull.is_empty():
			return pull
		# Thresh the household's sheaves, taking the grain to the barn and the straw home.
		if floor_station != null and floor_station.pile.count("wheat_sheaf", ctx.household.owner_key()) > 0 \
				and ctx.is_free("thresh:%d" % hid):
			var flail: Variant = ctx.fetch_tool("flail")
			var barn := ctx.barn()
			if barn != null:
				# Without a flail, beaten out by hand, four times as slow (D52): a harvest isn't lost
				# for want of one (it's still bought first, HouseholdPlanner.KIT).
				var r := ctx.db.recipe("thresh" if flail != null else "thresh_by_hand")
				var n := mini(floor_station.pile.count("wheat_sheaf", ctx.household.owner_key()), 10 if flail != null else 3)
				var actions: Array = []
				if flail != null:
					actions.append_array(flail)
				actions.append(JobScripts.go(floor_station.tile))
				actions.append({"type": "work", "recipe": r.id, "station": floor_station.id, "count": n})
				actions.append(JobScripts.take("station:%d" % floor_station.id, "grain", n * int(r.outputs["grain"])))
				actions.append(JobScripts.go(barn.tile))
				var into_barn := JobScripts.drop("station:%d" % barn.id, "grain")
				into_barn["share"] = true  # the lord's tenth becomes his as it goes in (GDD §25)
				actions.append(into_barn)
				return job(ctx.boosted(57.0, "thresh"), "thresh:%d" % hid, actions)
		# Sow in spring: seed from the barn, a strip of tiles at a time.
		if ctx.world.clock.season() == SimClock.Season.SPRING:
			var unsown: Array[Vector2i] = []
			for tile in tiles:
				if not ctx.world.crops.has(tile) and not ctx.claimed_sites.has(tile):
					unsown.append(tile)
			var barn := ctx.barn()
			if not unsown.is_empty() and barn != null:
				var seed_per_tile := ctx.db.plant("wheat").seed_per_tile
				var in_barn := barn.pile.count("grain", ctx.household.owner_key())
				var n := mini(unsown.size(), mini(40, mini(in_barn / seed_per_tile, floori((ctx.room_kg() - 0.5) * 1000.0 / seed_per_tile))))
				if n > 0:
					var actions: Array = [JobScripts.go(barn.tile), JobScripts.take("station:%d" % barn.id, "grain", n * seed_per_tile)]
					for i in n:
						actions.append_array(JobScripts.work_site("sow_wheat", unsown[i]))
					return job(ctx.boosted(55.0, "sow"), "sow:%d:%d,%d" % [hid, unsown[0].x, unsown[0].y], actions)
		return _flax(ctx)

	## Flax straw and seed a pulled tile gives, in kg.
	const FLAX_TILE_KG := 1.04
	## Flax a load of the retting pit is, and a round of scutching takes (giving 200 g of
	## fibre); rounds of scutching at a time (4 hours).
	const FLAX_LOAD_G := 1000
	const FIBRE_PER_ROUND_G := 200
	const SCUTCH_ROUNDS := 20

	## Ripe flax on the farm's plot, pulled tile by tile and carried home (straw and seed).
	static func _pull_flax(ctx: AIContext) -> Dictionary:
		var hid := ctx.household.id
		var ripe: Array[Vector2i] = []
		for tile in ctx.household.flax_tiles:
			if ctx.world.crops.has(tile) and ctx.world.is_ripe(ctx.world.crops[tile]) and not ctx.claimed_sites.has(tile):
				ripe.append(tile)
		var n := mini(ripe.size(), floori((ctx.room_kg() - 0.5) / FLAX_TILE_KG))
		if n <= 0:
			return {}
		var actions: Array = []
		for i in n:
			actions.append_array(JobScripts.work_site("pull_flax", ripe[i]))
		actions.append(JobScripts.go(ctx.household.home_tile))
		for item_id: String in ["flax_straw", "flax_seed"]:
			actions.append(_optional(JobScripts.drop(home_ref(ctx), item_id)))  # none if the weather took it
		return job(57.0, "pull:%d:%d,%d" % [hid, ripe[0].x, ripe[0].y], actions)

	## The rest of the farm's flax (D38), when its wheat leaves time: sowing the plot in spring
	## from the seed at home; the straw into the farm's retting pit by the stream (6 days) and the
	## retted flax back home; scutched at the table into fibre to sell, toward the plan's target.
	static func _flax(ctx: AIContext) -> Dictionary:
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		if ctx.world.clock.season() == SimClock.Season.SPRING and ctx.is_free("flax:%d:sow" % hid):
			var unsown: Array[Vector2i] = []
			for tile in ctx.household.flax_tiles:
				if not ctx.world.crops.has(tile) and not ctx.claimed_sites.has(tile):
					unsown.append(tile)
			var per_tile := ctx.db.plant("flax").seed_per_tile
			var n := mini(unsown.size(), ctx.home_count("flax_seed") / per_tile)
			if n > 0:
				var actions: Array = [JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "flax_seed", n * per_tile, key)]
				for i in n:
					actions.append_array(JobScripts.work_site("sow_flax", unsown[i]))
				return job(ctx.boosted(54.0, "sow"), "flax:%d:sow" % hid, actions)
		var pit := ctx.home_station("retting_pit")
		if pit != null:
			var retted := pit.pile.count("retted_flax", key)
			if retted > 0 and ctx.is_free("flax:%d:fetch" % hid):
				var n := mini(retted, floori(ctx.room_kg() - 0.5) * 1000)
				if n > 0:
					return job(56.0, "flax:%d:fetch" % hid, haul_home(ctx, pit, "retted_flax", n))
			if pit.batch.is_empty() and retted == 0 and pit.user_id == 0 and ctx.is_free("flax:%d:ret" % hid):
				var loads := mini(mini(ctx.home_count("flax_straw") / FLAX_LOAD_G, ctx.db.workstation(pit.def_id).batch_loads),
					floori((ctx.room_kg() - 0.5) * 1000.0 / FLAX_LOAD_G))
				if loads > 0:
					return job(55.0, "flax:%d:ret" % hid, [JobScripts.go(ctx.household.home_tile),
						JobScripts.take(home, "flax_straw", loads * FLAX_LOAD_G, key), JobScripts.go(pit.tile),
						{"type": "work", "recipe": "ret_flax", "station": pit.id, "count": loads}])
		var table := ctx.home_station("table")
		var short := ctx.target("flax_fibre") - HouseholdPlanner.trade_stock(ctx.world, ctx.household, "flax_fibre")
		if table != null and short > 0 and ctx.is_free("flax:%d:scutch" % hid):
			var rounds := mini(mini(ctx.home_count("retted_flax") / FLAX_LOAD_G, SCUTCH_ROUNDS), ceili(float(short) / FIBRE_PER_ROUND_G))
			if rounds > 0:
				return job(ctx.boosted(53.0, "make", "flax_fibre"), "flax:%d:scutch" % hid, [JobScripts.go(ctx.household.home_tile),
					JobScripts.take(home, "retted_flax", rounds * FLAX_LOAD_G, key), JobScripts.go(table.tile),
					{"type": "work", "recipe": "scutch_flax", "station": table.id, "count": rounds}])
		return {}


## The smith (GDD §24): bring finished tools from the forge home to the shop, repair
## tools left at the forge, and forge axes, sickles and knives toward the plan's targets.
## Iron bars and charcoal are kept on the forge; planks and bought charcoal come from home.
class Smith extends JobGiver:
	const TOOLS := ["sickle", "axe", "knife"]
	const RECIPES := {"axe": "forge_axe", "sickle": "forge_sickle", "knife": "forge_knives"}

	func kind() -> String:
		return "smith"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "smith":
			return {}
		var forge := ctx.home_station("forge")
		if forge == null:
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var pile := "station:%d" % forge.id
		for item_id in TOOLS:
			var made := forge.pile.count(item_id, key)
			if made > 0 and ctx.is_free("smith:%d:home" % hid):
				var put := JobScripts.drop(home, item_id, made)
				put["owner"] = key
				return job(57.0, "smith:%d:home" % hid, [JobScripts.go(forge.tile), JobScripts.take(pile, item_id, made, key),
					JobScripts.go(ctx.household.home_tile), put])
		if not ctx.is_free("smith:%d:forge" % hid):
			return {}
		var waiting := ctx.world.services.waiting_for(hid)
		if not waiting.is_empty():
			var fetch: Variant = _fetch(ctx, forge, {"charcoal": 1})
			if fetch != null:
				var actions: Array = fetch
				actions.append(JobScripts.go(forge.tile))
				actions.append({"type": "work", "recipe": "repair_tool", "station": forge.id, "target": waiting[0]["stack"]})
				return job(56.0, "smith:%d:forge" % hid, actions)
		# The tool furthest below its target that he has the makings of.
		var short_of := []
		for item_id in TOOLS:
			var target := ctx.target(item_id, 0)
			var short := float(target - HouseholdPlanner.trade_stock(ctx.world, ctx.household, item_id)) / maxf(target, 1.0)
			if short > 0.0:
				short_of.append([short, item_id])
		short_of.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
		for entry in short_of:
			var item_id: String = entry[1]
			var r := ctx.db.recipe(RECIPES[item_id])
			if forge.pile.count("iron_bar", key) < int(r.inputs.get("iron_bar", 0)):
				continue
			var needs := {}
			for input_id in r.inputs:
				if input_id != "iron_bar":
					needs[input_id] = int(r.inputs[input_id])
			var fetched: Variant = _fetch(ctx, forge, needs)
			if fetched == null:
				continue
			var actions: Array = fetched
			actions.append(JobScripts.go(forge.tile))
			actions.append({"type": "work", "recipe": r.id, "station": forge.id})
			return job(ctx.boosted(54.0, "make", item_id), "smith:%d:forge" % hid, actions)
		return {}

	## Actions to bring what the forge lacks from home ([] if it has it all), or null if
	## there isn't enough at home either.
	static func _fetch(ctx: AIContext, forge: Station, needs: Dictionary) -> Variant:
		var key := ctx.household.owner_key()
		var actions: Array = []
		for item_id in needs:
			var lacking := int(needs[item_id]) - forge.pile.count(item_id, key) - ctx.pawn.inventory.count(item_id, key)
			if lacking <= 0:
				continue
			if ctx.home_count(item_id) < lacking:
				return null
			if actions.is_empty():
				actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.take(home_ref(ctx), item_id, lacking, key))
		return actions


## The inn (GDD §24): keeps meals cooked to sell, besides its own, from morning to evening.
class Innkeeper extends JobGiver:
	const OPEN_FROM := 6.0
	const COOK_UNTIL := 20.0

	func kind() -> String:
		return "inn"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or ctx.household.role != "inn":
			return {}
		if ctx.hour < OPEN_FROM or ctx.hour >= COOK_UNTIL or not ctx.is_free("inn:%d:cook" % ctx.household.id):
			return {}
		# A meal for each of its own people (kept back from guests, D36), and meals for
		# guests: fewer towards closing, so little is left over at night (pottage keeps a day).
		var for_sale := mini(HouseholdPlanner.INN_MEALS_FOR_SALE, ceili((Shops.INN_CLOSES - ctx.hour) / 2.0))
		var wanted := float(Shops.inn_family(ctx.world, ctx.household) + for_sale)
		var meals := ctx.ready_meals()
		if meals >= wanted:
			return {}
		var hearth: Station = null
		for s in ctx.home_stations("hearth"):
			if s.fuel_hours > 0.5:
				hearth = s
				break
		if hearth == null:
			return {}
		var r := ctx.grain_recipe()  # gruel without a pot (D51)
		var batches := mini(ceili((wanted - meals) / 2.0), mini(ctx.home_count("grain") / int(r.inputs["grain"]), ctx.home_count("water")))
		if batches <= 0:
			return {}
		return job(ctx.boosted(56.0, "make", "pottage"), "inn:%d:cook" % ctx.household.id, [JobScripts.go(hearth.tile),
			{"type": "work", "recipe": r.id, "station": hearth.id, "count": batches}])


## The hunter (GDD §23, §30-31). With the lord's licence he hunts the deer while his plan
## says so (the herd above 10 and his venison below its target), carries the carcass from
## where it fell to his butchering block, butchers it, and smokes the venison: the smokehouse
## takes a whole deer's worth at once (4 loads of 4 kg, 2 firewood each, from home). The rest,
## less than a load, goes home to be roasted, and the smoked venison goes home to his shop.
## Venison butchered while the smokehouse is busy waits at the block for it, all but the rest.
## He picks up arrows that can be found again. A hunt starts only in daylight with a few hours
## of the work day left, with no meat still waiting, and with the firewood to smoke a deer at
## home (otherwise he gathers deadwood first); he gives it up after HUNT_HOURS or at the day's end.
class Hunter extends JobGiver:
	const CARCASS_KG := 40.0
	const VENISON_LOAD_G := 4000
	const SMOKE_FIREWOOD_PER_LOAD := 2
	## Firewood left at home for the hearth when stocking the smokehouse.
	const FIREWOOD_KEPT_HOME := 3
	## A deer's venison is 3 loads for the smokehouse.
	const FIREWOOD_TO_SMOKE_A_DEER := 6
	const ARROWS_CARRIED := 20
	const HUNT_HOURS := 4.0
	const HUNT_MIN_HOURS_LEFT := 3.0
	const HUNT_MIN_SKY := 0.5

	func kind() -> String:
		return "hunter"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "hunter":
			return {}
		var block := ctx.home_station("butchering_block")
		var smokehouse := ctx.home_station("smokehouse")
		if block == null:
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var block_pile := "station:%d" % block.id
		# A carcass at the block (or in his arms): butcher it, before it spoils (a day).
		var carrying := ctx.pawn.inventory.count("deer_carcass", key)
		if (block.pile.count("deer_carcass", key) > 0 or carrying > 0) and ctx.is_free("hunter:%d:butcher" % hid):
			var knife: Variant = ctx.fetch_tool("knife")
			if knife != null:
				var actions: Array = []
				actions.append(JobScripts.go(block.tile))
				if carrying > 0:
					actions.append(JobScripts.drop(block_pile, "deer_carcass"))
				actions.append_array(knife)
				if not (knife as Array).is_empty():
					actions.append(JobScripts.go(block.tile))
				actions.append({"type": "work", "recipe": "butcher_deer", "station": block.id})
				return job(58.0, "hunter:%d:butcher" % hid, actions)
		# A carcass where it fell: carry it to the block (with his hands free of anything else).
		var fallen := _nearest_on_ground(ctx, "deer_carcass")
		if fallen.x >= 0 and ctx.is_free("hunter:%d:carcass" % hid):
			var actions: Array = []
			if ctx.room_kg() < CARCASS_KG:
				actions.append(JobScripts.go(ctx.household.home_tile))
				actions.append(JobScripts.stash(home))
			var there := WorldState.ground_ref(fallen)
			actions.append(JobScripts.go(fallen))
			actions.append(JobScripts.take(there, "deer_carcass", 1, key))
			var arrows := JobScripts.take(there, "arrow", 999, key)
			arrows["optional"] = true
			actions.append(arrows)
			actions.append(JobScripts.go(block.tile))
			actions.append(JobScripts.drop(block_pile, "deer_carcass"))
			return job(58.0, "hunter:%d:carcass" % hid, actions)
		# Smoked venison ready: home to the shop.
		if smokehouse != null and smokehouse.pile.count("venison_smoked", key) > 0 and ctx.is_free("hunter:%d:smoked" % hid):
			var n := mini(smokehouse.pile.count("venison_smoked", key), floori(ctx.room_kg() * 1000.0))
			if n > 0:
				return job(57.0, "hunter:%d:smoked" % hid, haul_home(ctx, smokehouse, "venison_smoked", n))
		# Leather out of the tanning pit: home, to sell (D35).
		var pit := ctx.home_station("tanning_pit")
		if pit != null and pit.batch.is_empty() and pit.pile.count("leather", key) > 0 and ctx.is_free("hunter:%d:leather" % hid):
			var n := mini(pit.pile.count("leather", key), floori(ctx.room_kg() / ctx.db.item("leather").weight_kg(1)))
			if n > 0:
				return job(56.0, "hunter:%d:leather" % hid, haul_home(ctx, pit, "leather", n))
		# Hides into the empty pit, up to four, with their bark and water from home, while tanning pays.
		if pit != null and pit.batch.is_empty() and pit.user_id == 0 and ctx.target("leather") > 0 \
				and ctx.is_free("hunter:%d:tan" % hid):
			var tan: Variant = _tan(ctx, block, pit)
			if tan != null:
				return job(56.0, "hunter:%d:tan" % hid, tan)
		# Venison at the block: into the smokehouse, a load at a time, or home to roast. While the
		# smokehouse is busy, whole loads wait at the block for it; only the rest goes home.
		var raw := block.pile.count("venison_raw", key)
		if raw > 0 and ctx.is_free("hunter:%d:venison" % hid):
			var smoke: Variant = _smoke(ctx, block, smokehouse, raw)
			if smoke != null:
				return job(57.0, "hunter:%d:venison" % hid, smoke)
			var spare := raw % VENISON_LOAD_G if _smokehouse_busy(smokehouse) else raw
			var n := mini(spare, floori(ctx.room_kg() * 1000.0))
			if n > 0:
				return job(56.0, "hunter:%d:venison" % hid, haul_home(ctx, block, "venison_raw", n))
		# Arrows that can be found again.
		var arrows_at := _nearest_on_ground(ctx, "arrow")
		if arrows_at.x >= 0 and ctx.is_free("hunter:%d:arrows" % hid):
			return job(54.0, "hunter:%d:arrows" % hid, [JobScripts.go(arrows_at),
				JobScripts.take(WorldState.ground_ref(arrows_at), "arrow", 999, key)])
		# The hunt itself: while the morning's plan wants venison and none has come in since,
		# with no meat still waiting to be dealt with, and firewood to smoke a deer.
		if ctx.priority("hunt") <= 0.0 or not ctx.is_free("hunter:%d:hunt" % hid):
			return {}
		if HouseholdPlanner.trade_stock(ctx.world, ctx.household, "venison_raw") > 0 or fallen.x >= 0 \
				or HouseholdPlanner.trade_stock(ctx.world, ctx.household, "deer_carcass") > 0:
			return {}
		var wanted: Dictionary = ctx.plan().get("hunt", {})
		if HouseholdPlanner.venison_held(ctx.world, ctx.household) >= int(wanted.get("target_g", 0)):
			return {}
		var wood := ctx.home_count("firewood") + (smokehouse.pile.count("firewood", key) if smokehouse != null else 0)
		if wood < FIREWOOD_KEPT_HOME + FIREWOOD_TO_SMOKE_A_DEER:
			return {}  # firewood first (gathering deadwood), or the meat would spoil
		var hours_left := minf(HUNT_HOURS, ctx.work_end() - ctx.hour)
		if hours_left < HUNT_MIN_HOURS_LEFT or ctx.world.weather.sky_light(ctx.tick) < HUNT_MIN_SKY:
			return {}
		var deer := _nearest_deer(ctx)
		if deer == null:
			return {}
		var bow: Variant = ctx.fetch_tool("hunting_bow")
		if bow == null:
			return {}
		var actions: Array = []
		actions.append_array(bow)
		var carried := ctx.pawn.inventory.count("arrow", key)
		if carried < ARROWS_CARRIED and ctx.home_count("arrow") > 0:
			if (bow as Array).is_empty():
				actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.take(home, "arrow", ARROWS_CARRIED - carried, key))
		elif carried <= 0:
			return {}
		actions.append({"type": "hunt", "animal": deer.id, "until": ctx.tick + SimClock.hours_to_ticks(hours_left)})
		return job(ctx.boosted(52.0, "hunt"), "hunter:%d:hunt" % hid, actions)

	## Actions to smoke the venison at the block (stocking the smokehouse with firewood from
	## home first), or null if the smokehouse can't take a load now.
	static func _smoke(ctx: AIContext, block: Station, smokehouse: Station, raw: int) -> Variant:
		if smokehouse == null or _smokehouse_busy(smokehouse):
			return null
		var key := ctx.household.owner_key()
		var def := ctx.db.workstation(smokehouse.def_id)
		var loads := mini(raw / VENISON_LOAD_G, def.batch_loads)
		var wood_there := smokehouse.pile.count("firewood", key) + ctx.pawn.inventory.count("firewood", key)
		var wood_home := maxi(ctx.home_count("firewood") - FIREWOOD_KEPT_HOME, 0)
		var room := floori(ctx.room_kg() / ctx.db.item("firewood").weight_kg(1))
		var fetch := clampi(loads * SMOKE_FIREWOOD_PER_LOAD - wood_there, 0, mini(wood_home, room))
		loads = mini(loads, (wood_there + fetch) / SMOKE_FIREWOOD_PER_LOAD)
		if loads <= 0:
			return null
		var pile := "station:%d" % smokehouse.id
		var actions: Array = []
		if fetch > 0:
			actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.take(home_ref(ctx), "firewood", fetch, key))
			actions.append(JobScripts.go(smokehouse.tile))
			actions.append(JobScripts.drop(pile, "firewood"))
		actions.append(JobScripts.go(block.tile))
		actions.append(JobScripts.take("station:%d" % block.id, "venison_raw", loads * VENISON_LOAD_G, key))
		actions.append(JobScripts.go(smokehouse.tile))
		actions.append({"type": "work", "recipe": "smoke_venison", "station": smokehouse.id, "count": loads})
		return actions

	## A load of the tanning pit: hides from the block (or home), bark and water from home. null
	## if there's not a hide with its bark and water.
	static func _tan(ctx: AIContext, block: Station, pit: Station) -> Variant:
		var key := ctx.household.owner_key()
		var at_block := block.pile.count("hide", key)
		var hides := at_block + ctx.home_count("hide")
		var def := ctx.db.workstation(pit.def_id)
		var n := mini(mini(hides, def.batch_loads), mini(ctx.home_count("bark") / HouseholdPlanner.BARK_PER_HIDE_G, ctx.home_count("water")))
		var unit := ctx.db.item("hide").weight_kg(1) + 2.0 + ctx.db.item("water").weight_kg(1)
		n = mini(n, floori(ctx.room_kg() / unit))
		if n <= 0:
			return null
		var home := home_ref(ctx)
		var actions: Array = []
		var from_block := mini(at_block, n)
		if from_block > 0:
			actions.append(JobScripts.go(block.tile))
			actions.append(JobScripts.take("station:%d" % block.id, "hide", from_block, key))
		actions.append(JobScripts.go(ctx.household.home_tile))
		if n > from_block:
			actions.append(JobScripts.take(home, "hide", n - from_block, key))
		actions.append(JobScripts.take(home, "bark", n * HouseholdPlanner.BARK_PER_HIDE_G, key))
		actions.append(JobScripts.take(home, "water", n, key))
		actions.append(JobScripts.go(pit.tile))
		actions.append({"type": "work", "recipe": "tan_hide", "station": pit.id, "count": n})
		return actions

	## Whether the smokehouse is smoking a batch or someone is loading it.
	static func _smokehouse_busy(smokehouse: Station) -> bool:
		return smokehouse != null and (not smokehouse.batch.is_empty() or smokehouse.user_id != 0)

	## The nearest tile where the household's goods of a kind lie on the ground, or (-1, -1).
	static func _nearest_on_ground(ctx: AIContext, item_id: String) -> Vector2i:
		var key := ctx.household.owner_key()
		var best := Vector2i(-1, -1)
		var best_d := INF
		for tile: Vector2i in ctx.world.ground:
			if (ctx.world.ground[tile] as Inventory).count(item_id, key) <= 0:
				continue
			var d := Vector2(ctx.pawn.tile).distance_squared_to(Vector2(tile))
			if d < best_d or (d == best_d and (tile.y < best.y or (tile.y == best.y and tile.x < best.x))):
				best_d = d
				best = tile
		return best

	## The nearest deer to the hunter (ties: the lower id), or null.
	static func _nearest_deer(ctx: AIContext) -> Animal:
		var best: Animal = null
		var best_d := INF
		for a in ctx.world.herd("deer"):
			var d := Vector2(ctx.pawn.tile).distance_squared_to(Vector2(a.tile))
			if d < best_d:
				best_d = d
				best = a
		return best


## The shop's leatherwork (GDD §30, D35): shoes and packs made at its workbench from leather
## bought on the board, toward the plan's targets, and carried home to the counter.
class Leatherworker extends JobGiver:
	const RECIPES := {"shoes": "make_shoes", "pack": "make_pack"}
	const LEATHER := {"shoes": 1, "pack": 2}

	func kind() -> String:
		return "leatherwork"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "shop":
			return {}
		var bench := ctx.home_station("workbench")
		if bench == null:
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		for item_id: String in RECIPES:
			if bench.pile.count(item_id, key) > 0 and ctx.is_free("lw:%d:%s_home" % [hid, item_id]):
				return job(57.0, "lw:%d:%s_home" % [hid, item_id], haul_home(ctx, bench, item_id, bench.pile.count(item_id, key)))
		for item_id: String in RECIPES:
			var stock := HouseholdPlanner.trade_stock(ctx.world, ctx.household, item_id)
			var need := int(LEATHER[item_id])
			if stock >= ctx.target(item_id) or ctx.home_count("leather") < need or not ctx.is_free("lw:%d" % hid):
				continue
			var knife: Variant = ctx.fetch_tool("knife")
			if knife == null:
				return {}
			var actions: Array = []
			actions.append_array(knife)
			actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.take(home, "leather", need, key))
			actions.append(JobScripts.go(bench.tile))
			actions.append({"type": "work", "recipe": str(RECIPES[item_id]), "station": bench.id})
			return job(ctx.boosted(54.0, "make", item_id), "lw:%d" % hid, actions)
		return {}


## The shop's linen (D38): it spins flax fibre into yarn at its table (an hour a 100 g), weaves
## the yarn into bolts of linen at its loom and sews tunics, hoods and linen strips at the table,
## toward the plan's targets. Its table and loom are in the shop, so what it makes goes straight
## to its stores.
class Weaver extends JobGiver:
	const SEW := {"tunic": "sew_tunic", "hood": "sew_hoods", "linen_strips": "cut_linen_strips"}
	const YARN_PER_BOLT_G := HouseholdPlanner.FIBRE_PER_BOLT_G
	const SPIN_G := 100
	## Rounds of spinning at a time (4 hours).
	const SPIN_ROUNDS := 4

	func kind() -> String:
		return "weaving"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "shop":
			return {}
		var table := ctx.home_station("table")
		var loom := ctx.home_station("loom")
		var tag := "weave:%d" % ctx.household.id
		if table == null or loom == null or not ctx.is_free(tag):
			return {}
		var bolts := 0
		var first := ""
		for item_id: String in SEW:
			var short := ctx.target(item_id) - HouseholdPlanner.trade_stock(ctx.world, ctx.household, item_id)
			if short > 0:
				bolts += ceili(float(short) / int(HouseholdPlanner.PER_BOLT[item_id]))
				if first == "":
					first = item_id
		if bolts <= 0:
			return {}
		var score := ctx.boosted(54.0, "make", first)
		if ctx.home_count("linen") >= 1:
			return job(score, tag, [JobScripts.go(table.tile), {"type": "work", "recipe": str(SEW[first]), "station": table.id}])
		var yarn := ctx.home_count("linen_yarn")
		if yarn >= YARN_PER_BOLT_G:
			return job(score, tag, [JobScripts.go(loom.tile), {"type": "work", "recipe": "weave_linen", "station": loom.id}])
		var rounds := mini(mini(ctx.home_count("flax_fibre") / SPIN_G, ceili(float(bolts * YARN_PER_BOLT_G - yarn) / SPIN_G)), SPIN_ROUNDS)
		if rounds <= 0:
			return {}
		return job(score - 1.0, tag, [JobScripts.go(table.tile), {"type": "work", "recipe": "spin_yarn", "station": table.id, "count": rounds}])


## The smith's household's pottery (D39): clay dug at the town's pit, pots thrown at its wheel,
## dried on its shelf (2 days) and fired in its kiln (12 hours, a bundle of firewood for every
## two), then taken home to sell at its counter, toward the plan's target. Its yard stations
## stand outside the house, so what they make waits in their piles to be carried on. Its second
## trade: it scores at most POTTERY_CEILING, below the smith's repairs (56) and finished tools
## going home (57), so the farms' sickles aren't left waiting at the forge for pots.
class Potter extends JobGiver:
	const CLAY_PER_POT_G := 2000
	const DIG_G := 10000
	## Digs a trip (20 kg of clay), and pots thrown at a time (5 hours).
	const DIGS := 2
	const THROWS := 10
	## Firewood left at home for the hearth when stocking the kiln.
	const FIREWOOD_KEPT := 3
	const POTTERY_CEILING := 55.0

	func kind() -> String:
		return "pottery"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_work_time() or not ctx.has_home() or ctx.household.role != "smith":
			return {}
		var wheel := ctx.home_station("potters_wheel")
		var shelf := ctx.home_station("drying_shelf")
		var kiln := ctx.home_station("kiln")
		if wheel == null or shelf == null or kiln == null:
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var pot_kg := ctx.db.item("pot").weight_kg(1)
		# Fired pots home, to the counter.
		var fired := kiln.pile.count("pot", key)
		if fired > 0 and ctx.is_free("pots:%d:home" % hid):
			var n := mini(fired, floori(ctx.room_kg() / pot_kg))
			if n > 0:
				return job(POTTERY_CEILING, "pots:%d:home" % hid, haul_home(ctx, kiln, "pot", n))
		# Dried pots into the empty kiln, a bundle of firewood from home for every two.
		var dried := shelf.pile.count("dry_pot", key)
		if dried >= 2 and kiln.batch.is_empty() and kiln.user_id == 0 and ctx.is_free("pots:%d:fire" % hid):
			var load_kg := 2 * ctx.db.item("dry_pot").weight_kg(1) + ctx.db.item("firewood").weight_kg(1)
			var loads := mini(mini(dried / 2, ctx.db.workstation(kiln.def_id).batch_loads),
				mini(ctx.home_count("firewood") - FIREWOOD_KEPT, floori(ctx.room_kg() / load_kg)))
			if loads > 0:
				return job(POTTERY_CEILING, "pots:%d:fire" % hid, [JobScripts.go(ctx.household.home_tile),
					JobScripts.take(home, "firewood", loads, key), JobScripts.go(shelf.tile),
					JobScripts.take("station:%d" % shelf.id, "dry_pot", loads * 2, key), JobScripts.go(kiln.tile),
					{"type": "work", "recipe": "fire_pots", "station": kiln.id, "count": loads}])
		# Wet pots onto the empty shelf.
		var wet := wheel.pile.count("raw_pot", key)
		if wet > 0 and shelf.batch.is_empty() and shelf.user_id == 0 and ctx.is_free("pots:%d:dry" % hid):
			var n := mini(mini(wet, ctx.db.workstation(shelf.def_id).batch_loads), floori(ctx.room_kg() / ctx.db.item("raw_pot").weight_kg(1)))
			if n > 0:
				return job(POTTERY_CEILING, "pots:%d:dry" % hid, [JobScripts.go(wheel.tile),
					JobScripts.take("station:%d" % wheel.id, "raw_pot", n, key), JobScripts.go(shelf.tile),
					{"type": "work", "recipe": "dry_pots", "station": shelf.id, "count": n}])
		# Throw pots toward the target, digging the clay for them first.
		var short := ctx.target("pot") - HouseholdPlanner.pots_in_hand(ctx.world, ctx.household)
		if short <= 0 or not ctx.is_free("pots:%d" % hid):
			return {}
		var score := minf(ctx.boosted(50.0, "make", "pot"), POTTERY_CEILING)
		var room_g := floori((ctx.room_kg() - 0.5) * 1000.0)
		var clay := ctx.home_count("clay")
		if clay >= CLAY_PER_POT_G:
			var n := mini(mini(short, THROWS), mini(clay, room_g) / CLAY_PER_POT_G)
			if n > 0:
				return job(score, "pots:%d" % hid, [JobScripts.go(ctx.household.home_tile),
					JobScripts.take(home, "clay", n * CLAY_PER_POT_G, key), JobScripts.go(wheel.tile),
					{"type": "work", "recipe": "throw_pot", "station": wheel.id, "count": n}])
		var pit := ctx.nearest_usable("clay_pit")
		var digs := mini(DIGS, room_g / DIG_G)
		if pit == null or digs <= 0:
			return {}
		return job(score - 1.0, "pots:%d" % hid, [JobScripts.go(pit.tile),
			{"type": "work", "recipe": "dig_clay", "station": pit.id, "count": digs},
			JobScripts.take("station:%d" % pit.id, "clay", digs * DIG_G, key), JobScripts.go(ctx.household.home_tile),
			JobScripts.drop(home, "clay")])
