extends RefCounted
## Jobs for a person's own needs: sleeping in their bed and eating.

const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")


class Sleep extends JobGiver:
	func kind() -> String:
		return "sleep"

	func offer(ctx: AIContext) -> Dictionary:
		var p := ctx.pawn
		var urgent := p.rest < 15.0
		if not urgent and not ctx.is_night():
			return {}
		var actions := []
		var beds := ctx.home_stations("bed")
		if not beds.is_empty():
			# Two to a bed, in the order the household's people were born into it.
			var index := ctx.household.member_ids.find(p.id)
			var bed: Station = beds[mini(maxi(index, 0) / 2, beds.size() - 1)]
			actions.append(JobScripts.go(bed.tile))
		actions.append({"type": "sleep", "until_rest": 95.0, "wake_hour": AIContext.WAKE_HOUR})
		return job(100.0 if urgent else 90.0, "sleep:%d" % p.id, actions)


class Eat extends JobGiver:
	func kind() -> String:
		return "eat"

	## When to eat: AIContext.would_eat (GDD §33).
	func offer(ctx: AIContext) -> Dictionary:
		var hunger := ctx.pawn.hunger
		var ration := ctx.ration()
		var score := 0.0
		if hunger < AIContext.STARVING_BELOW:
			score = 95.0
		elif hunger < float(AIContext.EAT_BELOW.get(ration, 50.0)):
			score = 80.0
		elif ration == "normal" and ctx.is_mealtime() and hunger < AIContext.TOP_UP_BELOW:
			score = 75.0
		# A feast day (D64): a bowl at the manor, while the feast lasts.
		if Feasts.serving(ctx.world, ctx.hour) and hunger < AIContext.TOP_UP_BELOW:
			var bowl := _feast(ctx, maxf(score, 76.0))
			if not bowl.is_empty() and not _kept(ctx, bowl):
				return bowl
		# A comfort on market day (GDD §33): a meal at the inn, while the plan's budget allows; at
		# the other settlement's inn when its own has none (D60's wants trip).
		if inn_meals_left(ctx) > 0 and hunger < AIContext.TOP_UP_BELOW:
			var treat := _eat_out(ctx, maxf(score, 76.0))
			if treat.is_empty() or _kept(ctx, treat):
				treat = _wants_trip(ctx, maxf(score, 76.0))
			if not treat.is_empty() and not _kept(ctx, treat):
				return treat
		if score <= 0.0:
			return {}
		var carried := ctx.ready_food_carried()
		if carried != "":
			return job(score, "eat:%d" % ctx.pawn.id, [{"type": "eat", "item": carried}])
		var food := ctx.ready_food_at_home() if ctx.has_home() else ""
		var meal := {}
		if food != "":
			meal = job(score, "eat:%d" % ctx.pawn.id, [JobScripts.go(ctx.household.home_tile), {"type": "eat", "item": food}])
		else:
			meal = _eat_out(ctx, score)
		# The carter's household keeps to its cart (D68 a): the one by it in the other settlement
		# buys food there (the meal taken along is eaten first, above) rather than walk home.
		if not meal.is_empty() and _kept(ctx, meal):
			return MarketJobs.Carter.meal_by_cart(ctx, score)
		return meal

	## Whether a meal would take one of the carter's household away from the cart before its run
	## (D68 a, MarketJobs.Carter.keeps_away).
	static func _kept(ctx: AIContext, meal: Dictionary) -> bool:
		return MarketJobs.Carter.keeps_away(ctx, meal["actions"])

	## Nothing ready to eat at home or in hand: a meal at an open inn nearby, with coin
	## carried or fetched from home in the same settlement.
	const EAT_OUT_RANGE := 60
	## A feast day (D64, Feasts): a bowl of the lord's pottage at the manor, and home again; from
	## the other settlement, setting out by Feasts.LAST_FAR_START.
	func _feast(ctx: AIContext, score: float) -> Dictionary:
		var manor := Feasts.manor(ctx.world)
		if manor == null or Feasts.pottage_left(ctx.world, manor) < 1:
			return {}
		var far := ctx.household == null or ctx.household.settlement != manor.settlement
		if far and ctx.hour >= Feasts.LAST_FAR_START:
			return {}
		var actions: Array = [JobScripts.go(manor.home_tile), {"type": "feast", "manor": manor.id}]
		if ctx.has_home():
			actions.append(JobScripts.go(ctx.household.home_tile))
		return job(score, "eat:%d" % ctx.pawn.id, actions)

	## The inn meals the household's comfort budget still allows (GDD §33): the plan's, less those
	## its other members are on their way to (a meal in their queue, not yet served: serving one
	## counts it off the plan, JobSystem._meal).
	static func inn_meals_left(ctx: AIContext) -> int:
		var left := int(ctx.plan().get("comforts", {}).get("inn_meals", 0))
		if left <= 0:
			return 0
		for pawn_id in ctx.household.member_ids:
			var p: Pawn = ctx.world.people.get(pawn_id)
			if p == null or p.id == ctx.pawn.id or not p.alive:
				continue
			for a: Dictionary in p.actions:
				if str(a.get("type", "")) == "meal" and not a.has("end_tick"):
					left -= 1
					break
		return left

	## The wants trip (D60, D63): set out after the work day and by this hour, so as to reach the
	## inn before it closes (21:00) and be home by about 21:00.
	const LAST_EVENING_START := 18.5

	## A wants trip (D60): the market day's meal at the inn its comfort budget allows, at an open
	## inn in the other settlement when its own has none: the coin from home, the walk there, the
	## meal, and home again. After the day's work (D63), and not while the household rations its food.
	func _wants_trip(ctx: AIContext, score: float) -> Dictionary:
		if not ctx.has_home() or ctx.hour < ctx.work_end() or ctx.hour >= LAST_EVENING_START or ctx.ration() != "normal":
			return {}  # a household short of food doesn't walk to town for a treat
		var inn := Shops.open_inn_elsewhere(ctx.world, ctx.household.settlement)
		if inn == null:
			return {}
		var key := ctx.pawn.owner_key()
		var actions: Array = []
		if ctx.pawn.inventory.count("coin", key) < Shops.MEAL_PRICE_F:
			if ctx.home_count("coin") < Shops.MEAL_PRICE_F:
				return {}
			actions.append_array([JobScripts.go(ctx.household.home_tile), JobScripts.take(home_ref(ctx), "coin", Shops.MEAL_PRICE_F, key)])
		actions.append_array([JobScripts.go(inn.home_tile), {"type": "meal", "inn": inn.id}, JobScripts.go(ctx.household.home_tile)])
		return job(score, "eat:%d" % ctx.pawn.id, actions)

	func _eat_out(ctx: AIContext, score: float) -> Dictionary:
		var inn := Shops.open_inn_near(ctx.world, ctx.pawn.tile, EAT_OUT_RANGE)
		if inn == null or (ctx.household != null and inn == ctx.household):
			return {}
		var key := ctx.pawn.owner_key()
		var meal := {"type": "meal", "inn": inn.id}
		if ctx.pawn.inventory.count("coin", key) >= Shops.MEAL_PRICE_F:
			return job(score, "eat:%d" % ctx.pawn.id, [JobScripts.go(inn.home_tile), meal])
		if ctx.has_home() and ctx.household.settlement == inn.settlement and ctx.home_count("coin") >= Shops.MEAL_PRICE_F:
			return job(score, "eat:%d" % ctx.pawn.id, [JobScripts.go(ctx.household.home_tile),
				JobScripts.take(home_ref(ctx), "coin", Shops.MEAL_PRICE_F, key), JobScripts.go(inn.home_tile), meal])
		return {}


## The NPC food theft rule (GDD §17, Theft): someone starving whose household has no food, no
## alms to ask for and no coin to buy any goes to the nearest place with food that isn't theirs,
## takes a day's food for the household if they think nobody sees them (or are desperate), and
## carries it home, where they eat. Thieves keep to the dark: no torch, and a lit one is put out.
class Steal extends JobGiver:
	func kind() -> String:
		return "steal"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or not Theft.wants_to_steal(ctx.world, ctx.pawn):
			return {}
		var where := Theft.target(ctx.world, ctx.pawn, ctx.household)
		if where.is_empty():
			return {}
		var actions := []
		if ctx.pawn.has_lit_torch(ctx.tick):
			actions.append({"type": "douse_torch"})
		actions.append(JobScripts.go(where["tile"]))
		actions.append({"type": "steal", "place": where["place"], "items": where["items"]})
		actions.append(JobScripts.go(ctx.household.home_tile))
		for item_id: String in where["items"]:
			actions.append({"type": "drop", "place": home_ref(ctx), "item": item_id, "qty": 0,
				"owner": ctx.household.owner_key(), "optional": true})
		return job(95.0, "steal:%d" % ctx.pawn.id, actions)
