extends RefCounted
## Jobs for a person's own needs: sleeping in their bed and eating.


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

	## When to eat, by the household's ration (GDD §33): about 2 meals a day normally,
	## 1.5 on a reduced ration, 1 on a minimal one. Hunger drains 4 an hour; a meal gives 50.
	const EAT_BELOW := {"normal": 50.0, "reduced": 38.0, "minimal": 25.0}

	func offer(ctx: AIContext) -> Dictionary:
		var hunger := ctx.pawn.hunger
		var ration := ctx.ration()
		var score := 0.0
		if hunger < 20.0:
			score = 95.0
		elif hunger < float(EAT_BELOW.get(ration, 50.0)):
			score = 80.0
		elif ration == "normal" and ctx.is_mealtime() and hunger < 75.0:
			score = 75.0
		# A comfort on market day (GDD §33): a meal at the inn, while the plan's budget allows.
		if int(ctx.plan().get("comforts", {}).get("inn_meals", 0)) > 0 and hunger < 75.0:
			var treat := _eat_out(ctx, maxf(score, 76.0))
			if not treat.is_empty():
				return treat
		if score <= 0.0:
			return {}
		var carried := ctx.ready_food_carried()
		if carried != "":
			return job(score, "eat:%d" % ctx.pawn.id, [{"type": "eat", "item": carried}])
		var food := ctx.ready_food_at_home() if ctx.has_home() else ""
		if food != "":
			return job(score, "eat:%d" % ctx.pawn.id, [JobScripts.go(ctx.household.home_tile), {"type": "eat", "item": food}])
		return _eat_out(ctx, score)

	## Nothing ready to eat at home or in hand: a meal at an open inn nearby, with coin
	## carried or fetched from home in the same settlement.
	const EAT_OUT_RANGE := 60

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
