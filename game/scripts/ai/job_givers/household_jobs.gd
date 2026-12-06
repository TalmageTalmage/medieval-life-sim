extends RefCounted
## Household chores any adult can do: cooking pottage (and roasting raw venison), fetching water, bringing
## grain home from the lord's barn, keeping the hearth going, gathering deadwood,
## and resting when there's nothing to do.

const WATER_TARGET := 3
const BAKER_EXTRA_WATER := 4
const FIREWOOD_LOW := 15
const DEADWOOD_RANGE := 200.0


class Cook extends JobGiver:
	func kind() -> String:
		return "cook"

	## On a feast morning the manor cooks a meal for everyone at each of its hearths (D64), a few
	## batches at a time.
	const FEAST_BATCHES := 4

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home():
			return {}
		var feast := Feasts.cooking(ctx.world, ctx.household, ctx.hour)
		var tag := "cook:%d" % ctx.household.id
		if not feast and not ctx.is_free(tag):
			return {}
		var hearth: Station = null
		for s in ctx.home_stations("hearth"):
			if s.fuel_hours > 0.5 and (not feast or ctx.is_free("cook:%d:%d" % [ctx.household.id, s.id])):
				hearth = s
				break
		if hearth == null:
			return {}
		if feast:
			tag = "cook:%d:%d" % [ctx.household.id, hearth.id]
		# Raw venison keeps a day and roast venison two: it's roasted as soon as it's home.
		var raw_kg := ctx.home_count("venison_raw") / 1000
		if raw_kg > 0:
			return job(72.0, "cook:%d" % ctx.household.id, [JobScripts.go(hearth.tile),
				{"type": "work", "recipe": "roast_venison", "station": hearth.id, "count": raw_kg}])
		# For the members who would eat now, not a pot kept ready; leftovers keep a day.
		var wanted := float(ctx.eaters_now())
		var meals := ctx.ready_meals()
		if feast:  # the feast's pottage, beside the household's own food
			wanted = float(Feasts.meals_wanted(ctx.world))
			meals = float(Feasts.pottage_left(ctx.world, ctx.household))
		if meals >= wanted:
			return {}
		var r := ctx.grain_recipe()  # pottage in a pot (D39), gruel without one (D51)
		var batches := mini(ceili((wanted - meals) / 2.0), mini(ctx.home_count("grain") / int(r.inputs["grain"]), ctx.home_count("water")))
		if feast:
			batches = mini(batches, FEAST_BATCHES)
		if batches <= 0:
			return {}
		return job(72.0, tag, [JobScripts.go(hearth.tile),
			{"type": "work", "recipe": r.id, "station": hearth.id, "count": batches}])


class Water extends JobGiver:
	func kind() -> String:
		return "water"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		var target := WATER_TARGET + (BAKER_EXTRA_WATER if ctx.household.role in ["baker", "inn"] else 0)
		if Feasts.cooking(ctx.world, ctx.household, ctx.hour):  # water for the feast's pottage (D64)
			var to_cook := ceili((Feasts.meals_wanted(ctx.world) - Feasts.pottage_left(ctx.world, ctx.household)) / Feasts.MEALS_PER_KG)
			target = maxi(target, mini(to_cook, ctx.home_count("grain") / 1000))
		var have := ctx.home_count("water")
		if have >= target or not ctx.is_free("water:%d" % ctx.household.id):
			return {}
		var cooks := ctx.home_count("grain") >= 1000 or ctx.home_count("flour") >= 1000
		if not cooks:
			return {}
		var bucket: Variant = ctx.fetch_tool("bucket")
		var well := ctx.nearest_usable("well")
		if well == null:
			return {}
		# With no bucket of its own (one burned, say), the household draws with one of the well's
		# and leaves it there.
		var borrow := bucket == null
		if borrow and well.pile.count("bucket") <= 0:
			return {}
		var n := mini(target - have, maxi(floori((ctx.room_kg() - 1.0) / 10.0), 1))
		var home := "home:%d" % ctx.household.id
		var at_well := "station:%d" % well.id
		var actions: Array = []
		if not borrow:
			actions.append_array(bucket)
		actions.append(JobScripts.go(well.tile))
		if borrow:
			actions.append(JobScripts.take(at_well, "bucket", 1))
		actions.append({"type": "work", "recipe": "draw_water", "station": well.id, "count": n})
		actions.append(JobScripts.take(at_well, "water", n))
		if borrow:
			actions.append(JobScripts.drop(at_well, "bucket"))
		actions.append(JobScripts.go(ctx.household.home_tile))
		actions.append(JobScripts.drop(home, "water"))
		if not borrow and not (bucket as Array).is_empty():
			actions.append(JobScripts.drop(home, "bucket"))
		return job(64.0, "water:%d" % ctx.household.id, actions)


class BarnGrain extends JobGiver:
	func kind() -> String:
		return "barn"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		if ctx.home_count("grain") >= 2000 or not ctx.is_free("barn:%d" % ctx.household.id):
			return {}
		var barn := ctx.barn()
		if barn == null:
			return {}
		# The seed corn is eaten only when someone is starving and there's nothing else (GDD §33).
		var seed := ctx.seed_reserve()
		var reserve := seed
		if ctx.pawn.hunger <= 20.0 and ctx.ready_food_at_home() == "" and ctx.home_count("grain") < 1000:
			reserve = 0
		var in_barn := barn.pile.count("grain", ctx.household.owner_key())
		var qty := mini(in_barn - reserve, mini(5000, floori(ctx.room_kg() * 1000.0)))
		if qty < 1000:
			return {}
		var take := JobScripts.take("station:%d" % barn.id, "grain", qty)
		var into_seed := qty - maxi(in_barn - seed, 0)
		if into_seed > 0:
			take["seed_corn"] = into_seed  # a dev count of seed corn eaten (JobSystem._take)
		return job(66.0, "barn:%d" % ctx.household.id, [JobScripts.go(barn.tile), take, JobScripts.go(ctx.household.home_tile),
			JobScripts.drop("home:%d" % ctx.household.id, "grain")])


class Fuel extends JobGiver:
	func kind() -> String:
		return "fuel"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or ctx.is_night():
			return {}
		var evening := ctx.hour >= 19.0
		var firewood := ctx.home_count("firewood")
		var rationing := ctx.fuel_rationing()
		for hearth in ctx.home_stations("hearth"):
			if firewood <= 0 or not ctx.is_free("fuel:%d" % hearth.id):
				continue
			if rationing:
				# Nearly out of fuel: light the hearth only to cook a meal that's needed now.
				var must_cook := ctx.ready_meals() < ctx.eaters_now() and ctx.home_count("grain") >= 1000 \
					and ctx.home_count("water") >= 1
				if hearth.fuel_hours >= 0.5 or not must_cook:
					continue
				return job(70.0, "fuel:%d" % hearth.id, [JobScripts.go(hearth.tile),
					{"type": "fuel", "station": hearth.id, "units": 1}])
			var low := 10.0 if evening else 3.0
			if hearth.fuel_hours >= low:
				continue
			var units := mini(2 if evening else 1, firewood)
			return job(70.0, "fuel:%d" % hearth.id, [JobScripts.go(hearth.tile),
				{"type": "fuel", "station": hearth.id, "units": units}])
		return {}


class Deadwood extends JobGiver:
	func kind() -> String:
		return "deadwood"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or not ctx.is_adult():
			return {}
		# The more urgent the household's fuel, the harder and farther people look.
		var urgency := ctx.fuel_urgency()
		if ctx.household.role == "woodward" and urgency <= 0.0:
			return {}  # it splits its own, unless it has none (D36)
		var urgent := urgency >= 0.5
		if not (ctx.is_work_time() or (urgent and ctx.is_daytime())):
			return {}
		if ctx.home_count("firewood") >= FIREWOOD_LOW and urgency <= 0.0:
			return {}
		var room := floori(ctx.room_kg() / 5.0)
		if room <= 0:
			return {}
		var best := Vector2i(-1, -1)
		var best_d := INF if urgent else DEADWOOD_RANGE * DEADWOOD_RANGE
		var tiles := ctx.world.deadwood.keys()
		tiles.sort()
		for tile in tiles:
			if ctx.claimed_sites.has(tile):
				continue
			var d := Vector2(ctx.pawn.tile).distance_squared_to(Vector2(tile))
			if d < best_d:
				best_d = d
				best = tile
		if best.x < 0:
			return {}
		var n := mini(int(ctx.world.deadwood[best]), room)
		var score := 45.0 * (1.0 + HouseholdPlanner.AGENDA_BOOST * maxf(urgency, ctx.priority("gather", "firewood")))
		if urgent:
			score = 62.0 + 10.0 * urgency  # above the trade, below meals and chores
		return job(score, "deadwood:%d,%d" % [best.x, best.y], [JobScripts.go(best),
			{"type": "work", "recipe": "gather_deadwood", "station": 0, "site": best, "count": n},
			JobScripts.go(ctx.household.home_tile), JobScripts.drop("home:%d" % ctx.household.id, "firewood")])


## Torches (GDD §4): a household keeps TORCHES_KEPT at home for walks after dark, made at
## its lit hearth from a bundle of firewood (2 torches), unless it's short of fuel.
class Torches extends JobGiver:
	const TORCHES_KEPT := 2
	const FIREWOOD_SPARE := 3

	func kind() -> String:
		return "torches"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime() or ctx.fuel_rationing():
			return {}
		var tag := "torches:%d" % ctx.household.id
		if ctx.home_count("torch") >= TORCHES_KEPT or ctx.home_count("firewood") < FIREWOOD_SPARE or not ctx.is_free(tag):
			return {}
		for hearth in ctx.home_stations("hearth"):
			if hearth.fuel_hours > 0.5:
				return job(48.0, tag, [JobScripts.go(hearth.tile),
					{"type": "work", "recipe": "make_torches", "station": hearth.id, "count": 1}])
		return {}


## Evenings (D64, step 13a): after supper and the day's work, an adult with nothing else to do
## goes to the settlement's gathering place (the hamlet's cross, Hale Market's square) and spends
## the rest of the evening there with whoever comes, until ENDS, then walks home to bed. An
## evening together raises each one's opinion of the others (OpinionSystem.evening_together).
## Not while the household rations its food to one meal a day.
class Evening extends JobGiver:
	const FROM := 18.5  # after supper (eaten from 17:30)
	const LAST_START := 19.5
	const ENDS := 20.25

	func kind() -> String:
		return "evening"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or ctx.ration() == "minimal":
			return {}
		if ctx.hour < maxf(FROM, ctx.work_end()) or ctx.hour >= LAST_START:
			return {}
		var settlement := ctx.household.settlement
		if not ctx.world.market.has_board(settlement):
			return {}
		var spot := ctx.world.market.board_tile(ctx.world, settlement)
		var until := ctx.world.clock.day_index() * SimClock.TICKS_PER_DAY + SimClock.hours_to_ticks(ENDS)
		var home := JobScripts.go(ctx.household.home_tile)
		home["after_gather"] = until  # still counted there as the others' evening ends (evening_together)
		return job(3.0, "evening:%d" % ctx.pawn.id, [JobScripts.go(spot), {"type": "gather", "until": until, "spot": spot}, home])


class Rest extends JobGiver:
	func kind() -> String:
		return "rest"

	func offer(ctx: AIContext) -> Dictionary:
		var actions: Array = []
		if ctx.has_home() and not ctx.household.is_at_home(ctx.pawn.tile) and (ctx.hour >= 18.0 or not ctx.is_adult()):
			actions.append(JobScripts.go(ctx.household.home_tile))
		actions.append({"type": "wait", "ticks": 300})
		return job(1.0, "rest:%d" % ctx.pawn.id, actions)


## Leftovers: someone with nothing else to do (it scores just above resting), in their own
## settlement by day, who carries the household's tools, coin or goods takes them home, so the
## others can find them there. A job cut short (by hunger, a fire or a failure) can leave a tool
## in someone's hands; tools are fetched from home, so nobody else could use it (the woodward's
## only axe, once). Grain left in hand isn't cooked either (the woodward's household starved
## with 10 kg of it in one member's hands, D36).
class PutAway extends JobGiver:
	func kind() -> String:
		return "put_away"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or not ctx.is_daytime() \
				or ctx.world.settlement_at(ctx.pawn.tile) != ctx.household.settlement:
			return {}
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var actions: Array = []
		var goods := false  # coin and goods (the stash puts them away): grain left in hand after a
		for stack in ctx.pawn.inventory.stacks:  # carry that failed isn't food the cook can find (D36)
			if stack.owner != key:
				continue
			if ctx.db.item(stack.item_id).slot == ItemDef.Slot.NONE:
				goods = true
			elif ctx.db.item(stack.item_id).category == ItemDef.Category.TOOL and not ctx.pawn.worn_clothing().has(stack):
				var drop := JobScripts.drop(home, stack.item_id, 1)
				drop["stack"] = stack.id
				drop["optional"] = true
				actions.append(drop)
		if actions.is_empty() and not goods:
			return {}
		actions.push_front(JobScripts.go(ctx.household.home_tile))
		actions.append(JobScripts.stash(home))
		return job(2.0, "put_away:%d" % ctx.pawn.id, actions)


## Someone else's things in hand (a hired day cut short: the farm's flail, the woodward's axe):
## taken back to that household's home, unless the day's hire there still needs them. A chore,
## so the owner isn't left without its tools.
class ReturnGoods extends JobGiver:
	func kind() -> String:
		return "return_goods"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home():
			return {}
		var own := ctx.household.owner_key()
		var hire := Labour.hire_of(ctx.world, ctx.pawn)
		var working_for := ""
		if Labour.at_work(ctx.world, ctx.pawn):
			working_for = Ownership.household(int(hire["employer"]))
		var owner := ""
		for stack in ctx.pawn.inventory.stacks:
			if Ownership.kind_of(stack.owner) == "household" and stack.owner != own and stack.owner != working_for:
				owner = stack.owner
				break
		if owner == "":
			return {}
		var to: Household = ctx.world.households.get(Ownership.id_of(owner).to_int())
		if to == null or to.home_tile.x < 0:
			return {}
		var place := "home:%d" % to.id
		var actions: Array = [JobScripts.go(to.home_tile)]
		for stack in ctx.pawn.inventory.stacks:
			if stack.owner == owner:
				var back := JobScripts.drop(place, stack.item_id, stack.quantity)
				back["stack"] = stack.id
				back["optional"] = true
				actions.append(back)
		return job(63.0, "return:%d" % ctx.pawn.id, actions)


## Changing out of worn-out clothes when the household has new ones in its stores.
class Dress extends JobGiver:
	func kind() -> String:
		return "dress"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or not ctx.is_daytime():
			return {}
		for old in ctx.pawn.worn_clothing():
			if old.durability > 0:
				continue
			for stack in ctx.household.stores.stacks:
				if stack.item_id == old.item_id and stack.durability > 0 and ctx.world.ownership.belongs_to(ctx.pawn, stack.owner):
					return job(45.0, "dress:%d" % ctx.pawn.id, [JobScripts.go(ctx.household.home_tile), {"type": "dress"}])
		return {}
