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
		if block_firewood > 0 and ctx.is_free("ww:%d:firewood_home" % hid):
			var n := mini(block_firewood, floori(ctx.room_kg() / 5.0))
			if n > 0:
				return job(57.0, "ww:%d:firewood_home" % hid, haul_home(ctx, block, "firewood", n))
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
				for i in 2:
					actions.append(JobScripts.go(tree))
					actions.append(JobScripts.take(WorldState.ground_ref(tree), "log", 1))
					actions.append(JobScripts.go(block.tile))
					actions.append(JobScripts.drop(pile, "log"))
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
		# Thresh the household's sheaves, taking the grain to the barn and the straw home.
		if floor_station != null and floor_station.pile.count("wheat_sheaf", ctx.household.owner_key()) > 0 \
				and ctx.is_free("thresh:%d" % hid):
			var flail: Variant = ctx.fetch_tool("flail")
			var barn := ctx.barn()
			if flail != null and barn != null:
				var n := mini(floor_station.pile.count("wheat_sheaf", ctx.household.owner_key()), 10)
				var actions: Array = []
				actions.append_array(flail)
				actions.append(JobScripts.go(floor_station.tile))
				actions.append({"type": "work", "recipe": "thresh", "station": floor_station.id, "count": n})
				actions.append(JobScripts.take("station:%d" % floor_station.id, "grain", n * 1000))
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
		# Its own people who'd eat now, and meals for guests: fewer towards closing, so
		# little is left to spoil overnight (pottage keeps 12 hours).
		var for_sale := mini(HouseholdPlanner.INN_MEALS_FOR_SALE, ceili((Shops.INN_CLOSES - ctx.hour) / 2.0))
		var wanted := float(ctx.eaters_now() + for_sale)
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
		var batches := mini(ceili((wanted - meals) / 2.0), mini(ctx.home_count("grain") / 1000, ctx.home_count("water")))
		if batches <= 0:
			return {}
		return job(ctx.boosted(56.0, "make", "pottage"), "inn:%d:cook" % ctx.household.id, [JobScripts.go(hearth.tile),
			{"type": "work", "recipe": "cook_pottage", "station": hearth.id, "count": batches}])
