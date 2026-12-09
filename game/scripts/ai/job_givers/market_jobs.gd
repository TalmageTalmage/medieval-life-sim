extends RefCounted
## Jobs for the market (GDD §11): collecting what the household bought on a board,
## and going to the other settlement's board when a need is urgent.

const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")


## Pay for and carry home goods the household bought: take the coin from home, pay
## at the seller's, carry away what can be carried, and put it in the stores.
class Collect extends JobGiver:
	const SCORE := 65.0
	## Don't set out for the other settlement this late.
	const LAST_FAR_START := 15.0

	func kind() -> String:
		return "collect"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		for deal in ctx.world.market.deals_for(key):
			var tag := "collect:%d" % deal["id"]
			if not ctx.is_free(tag) or int(deal["qty"]) <= int(deal["collected"]) or _on_its_way(ctx, int(deal["id"])):
				continue
			if deal["settlement"] != ctx.household.settlement and ctx.hour >= LAST_FAR_START:
				continue
			var actions: Array = []
			if not deal["paid"]:
				var owed := int(deal["total_f"]) - ctx.pawn.inventory.count("coin", key)
				if owed > 0:
					if ctx.home_count("coin") < owed:
						continue
					actions.append(JobScripts.go(ctx.household.home_tile))
					actions.append(JobScripts.take(home, "coin", owed, key))
				actions.append(JobScripts.go(ctx.world.place_tile(str(deal["pay_place"]))))
				actions.append({"type": "pay", "deal": deal["id"]})
			actions.append(JobScripts.go(ctx.world.place_tile(str(deal["place"]))))
			actions.append({"type": "collect", "deal": deal["id"]})
			actions.append(JobScripts.go(ctx.household.home_tile))
			actions.append(JobScripts.stash(home))
			return job(SCORE, tag, actions)
		return {}

	## Someone in the household already has paying for or collecting this deal in their queue
	## (a trip to the other board puts them there itself).
	static func _on_its_way(ctx: AIContext, deal_id: int) -> bool:
		for pawn_id in ctx.household.member_ids:
			var p: Pawn = ctx.world.people[pawn_id]
			if p == ctx.pawn:
				continue
			for a in p.actions:
				if (a["type"] == "pay" or a["type"] == "collect") and int(a["deal"]) == deal_id:
					return true
		return false


## The plan's trip: one adult takes coin to the other settlement's board, bids there,
## pays for and collects what they buy, and brings it home.
class Trip extends JobGiver:
	## Leave by early afternoon: the walk is about 1.3 hours each way.
	const LAST_START := 14.0

	func kind() -> String:
		return "trip"

	func offer(ctx: AIContext) -> Dictionary:
		var trip: Dictionary = ctx.plan().get("trip", {})
		if trip.is_empty() or trip.get("done", false) or not ctx.is_adult() or not ctx.has_home():
			return {}
		var hauler := Labour.hired_for(ctx.world, ctx.household, "haul")
		if hauler != 0 and hauler != ctx.pawn.id:
			return {}  # a hand makes it for them
		if not ctx.is_daytime() or ctx.hour >= LAST_START or not ctx.is_free("trip:%d" % ctx.household.id):
			return {}
		var market := ctx.world.market
		var key := ctx.household.owner_key()
		var budget := 0
		var urgency := 0.0
		for b in trip["buy"]:
			budget += ceili(int(b["qty"]) * float(b["price"]))
			urgency = maxf(urgency, float(b["urgency"]))
		budget = mini(budget, mini(ctx.home_count("coin"), market.free_coin(ctx.world, key)))
		if budget <= 0:
			return {}
		var home := home_ref(ctx)
		return job(64.0 + 8.0 * urgency, "trip:%d" % ctx.household.id, [
			JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "coin", budget, key),
			JobScripts.go(market.board_tile(ctx.world, str(trip["to"]))),
			{"type": "trade", "settlement": trip["to"], "buy": trip["buy"]},
			JobScripts.go(ctx.household.home_tile), JobScripts.stash(home)])


## The plan's shopping: one adult takes the coin to a shop that has the item and is open
## (in the settlement if one has it, otherwise the other's), buys it and brings it home.
class Shopping extends JobGiver:
	const LAST_FAR_START := 13.0

	func kind() -> String:
		return "shop"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		for entry in ctx.plan().get("shopping", []):
			if entry.get("done", false):
				continue
			var item_id := str(entry["item"])
			var tag := "shop:%d:%s" % [ctx.household.id, item_id]
			if not ctx.is_free(tag):
				continue
			var found := _find_shop(ctx, item_id)
			if found.is_empty():
				continue
			var shop: Household = found[0]
			var where: String = found[1]
			if where != ctx.household.settlement and ctx.hour >= LAST_FAR_START:
				continue
			var budget := mini(ceili(int(entry["qty"]) * float(entry["max"])), ctx.home_count("coin"))
			# A tool it can't do without (D51): paid in grain if its coin falls short, carried to the
			# counter from home or from its grain in the lord's barn (as much as one person can carry).
			var by_grain := false
			var fetch: Array = []
			if bool(entry.get("kit", false)):
				var price := Shops.unit_price(ctx.world, shop, ctx.pawn, item_id)
				if floori(ctx.home_count("coin") / price + 0.000001) < 1:  # as the counter reckons it
					var short_f := maxi(roundi(price), 1) - ctx.home_count("coin")
					var need := ceili(maxi(short_f, 0) / maxf(ctx.world.price_of("grain", where), 0.0001))
					if need / 1000.0 > ctx.room_kg() - 2.0:
						continue  # more than one can carry (an axe, a sickle)
					var barn := ctx.barn()
					if need <= 0 or ctx.home_count("grain") >= need:
						if need > 0:
							fetch.append(JobScripts.take(home, "grain", need, key))
					elif barn != null and barn.pile.count("grain", key) >= need:
						fetch.append(JobScripts.go(barn.tile))
						fetch.append(JobScripts.take("station:%d" % barn.id, "grain", need, key))
					else:
						continue
					by_grain = true
			if budget <= 0 and not by_grain:
				continue
			var actions: Array = [JobScripts.go(ctx.household.home_tile)]
			if budget > 0:
				actions.append(JobScripts.take(home, "coin", budget, key))
			actions.append_array(fetch)
			actions.append_array([JobScripts.go(Shops.counter_tile(ctx.world, shop, where)),
				{"type": "buy", "shop": shop.id, "item": item_id, "qty": entry["qty"], "max": entry["max"], "grain": by_grain},
				JobScripts.go(ctx.household.home_tile), JobScripts.stash(home)])
			if ctx.db.item(item_id).slot != ItemDef.Slot.NONE:
				var put_away := JobScripts.drop(home, item_id, int(entry["qty"]))
				put_away["owner"] = key
				put_away["optional"] = true
				actions.append(put_away)
			var urgency := float(entry.get("urgency", 0.0))
			return job(52.0 + 16.0 * urgency, tag, actions)
		return {}

	## [household, settlement] of an open shop or stall with the item: at home first. [] if none.
	static func _find_shop(ctx: AIContext, item_id: String) -> Array:
		var settlements: Array = [ctx.household.settlement]
		for s in ctx.world.market.settlements():
			if s != ctx.household.settlement:
				settlements.append(s)
		for settlement in settlements:
			for shop in Shops.sellers(ctx.world, settlement, item_id):
				if shop != ctx.household and Shops.for_sale(ctx.world, shop, item_id, settlement) > 0 \
						and Shops.is_open(ctx.world, shop, settlement):
					return [shop, settlement]
		return []


## Tools for the smith: collect repaired ones from the forge (or, if the smith's household
## is gone, take them back unmended), and take worn ones there (paying the fee at the smith's
## home first).
class Repair extends JobGiver:
	const LAST_START := 14.0

	func kind() -> String:
		return "repair"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime() or ctx.hour >= LAST_START:
			return {}
		var world := ctx.world
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var orders := world.services.orders_of(key)
		for order in orders:
			var tag := "repair:%d" % order["id"]
			# Mended, or never to be (the smith's household is gone, or it has waited 2 days unmended,
			# D53): fetch it back.
			if (order["done"] or not Services.can_be_done(world, order)) and ctx.is_free(tag):
				var forge: Station = world.stations[int(order["forge"])]
				var put_away := JobScripts.drop(home, str(order["item"]), 1)
				put_away["stack"] = order["stack"]
				put_away["optional"] = true
				return job(54.0, tag, [JobScripts.go(forge.tile), {"type": "collect_repair", "order": order["id"]},
					JobScripts.go(ctx.household.home_tile), put_away])
		for stack_id in ctx.plan().get("repairs", []):
			var at_forge := false
			for order in orders:
				at_forge = at_forge or int(order["stack"]) == int(stack_id)
			var tag := "repair:stack:%d" % stack_id
			if at_forge or not ctx.is_free(tag):
				continue
			var actions: Array = []
			var stack := ctx.pawn.inventory.find(int(stack_id))
			if stack == null:
				stack = ctx.household.stores.find(int(stack_id))
				if stack == null:
					continue  # someone else in the household has it
				actions.append(JobScripts.go(ctx.household.home_tile))
				var fetch := JobScripts.take(home, stack.item_id, 1, key)
				fetch["stack"] = stack.id
				actions.append(fetch)
			var smith := Services.any_repairer(world, ctx.household.settlement)
			if smith == null:
				return {}
			var fee := Services.REPAIR_FEE_F
			var short := fee - ctx.pawn.inventory.count("coin", key)
			if short > 0:
				if ctx.home_count("coin") < short:
					continue
				if actions.is_empty():
					actions.append(JobScripts.go(ctx.household.home_tile))
				actions.append(JobScripts.take(home, "coin", short, key))
			var forge := JobScripts.household_station(world, smith.id, "forge")
			actions.append_array([JobScripts.go(smith.home_tile),
				{"type": "give", "place": "home:%d" % smith.id, "item": "coin", "qty": fee, "to": smith.owner_key()},
				JobScripts.go(forge.tile), {"type": "drop_off", "stack": stack.id, "provider": smith.id},
				JobScripts.go(ctx.household.home_tile), JobScripts.stash(home)])
			return job(53.0, tag, actions)
		return {}


## Dues owed (GDD §25): carry the coin to the reeve or the steward, oldest first.
class Dues extends JobGiver:
	const LAST_START := 15.0

	func kind() -> String:
		return "dues"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime() or ctx.hour >= LAST_START:
			return {}
		var tag := "dues:%d" % ctx.household.id
		if not ctx.is_free(tag):
			return {}
		var owed := Obligations.owed(ctx.world, ctx.household)
		if owed.is_empty():
			return {}
		var due: Dictionary = owed[0]
		var key := ctx.household.owner_key()
		var amount := int(due["amount_f"])
		var short := amount - ctx.pawn.inventory.count("coin", key)
		if short > 0 and ctx.home_count("coin") < short:
			return {}  # can't pay yet: in arrears
		var collector := Obligations.collector_of(ctx.world, ctx.household, str(due["to"]))
		if collector == null:
			return {}
		var home := home_ref(ctx)
		var actions: Array = []
		if short > 0:
			actions.append_array([JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "coin", short, key)])
		actions.append_array([JobScripts.go(collector.home_tile), {"type": "pay_due", "index": due["index"]},
			JobScripts.go(ctx.household.home_tile), JobScripts.stash(home)])
		return job(60.0 + (5.0 if due["overdue"] else 0.0), tag, actions)


## Alms (GDD §33): a household with no food and no coin asks the lord's officer for a day's
## grain from the lord's barn, and carries it home. Above the trade, below fuel and cooking.
class Alms extends JobGiver:
	func kind() -> String:
		return "alms"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		var tag := "alms:%d" % ctx.household.id
		if not ctx.is_free(tag):
			return {}
		var qty := HouseholdPlanner.alms_due(ctx.world, ctx.household)
		if qty <= 0:
			return {}
		var officer := Obligations.officer_of(ctx.world, ctx.household.settlement)
		var barn := HouseholdPlanner.settlement_barn(ctx.world, ctx.household.settlement)
		if officer == null or barn == null:
			return {}
		var key := ctx.household.owner_key()
		return job(68.0, tag, [JobScripts.go(officer.home_tile), {"type": "alms", "barn": barn.id, "qty": qty},
			JobScripts.go(barn.tile), JobScripts.take("station:%d" % barn.id, "grain", qty, key),
			JobScripts.go(ctx.household.home_tile), JobScripts.drop(home_ref(ctx), "grain")])


## The reeve carries the lord's coin beyond his working fund to the steward at the manor.
class Remit extends JobGiver:
	const LAST_START := 13.0
	const SLACK_F := 40

	func kind() -> String:
		return "remit"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or ctx.household.role != "reeve" or not ctx.is_adult() or not ctx.is_daytime() \
				or ctx.hour >= LAST_START or not ctx.is_free("remit:%d" % ctx.household.id):
			return {}
		var lord := Ownership.faction(ctx.household.faction_id)
		var have := ctx.household.stores.count("coin", lord)
		if have <= Obligations.REEVE_FUND_F + SLACK_F:
			return {}
		var manor := Obligations.collector_of(ctx.world, ctx.household, "steward")
		if manor == null:
			return {}
		var excess := have - Obligations.REEVE_FUND_F
		var hand_in := JobScripts.drop("home:%d" % manor.id, "coin", excess)
		hand_in["owner"] = lord
		return job(58.0, "remit:%d" % ctx.household.id, [JobScripts.go(ctx.household.home_tile),
			JobScripts.take(home_ref(ctx), "coin", excess, lord), JobScripts.go(manor.home_tile), hand_in,
			JobScripts.go(ctx.household.home_tile)])


## The carter (GDD §24.1): drives the cart on its schedule (taking the household's spare
## coin along to trade with), unloads at home what he bought and offers it on his board,
## and while the cart waits at the other stop, buys there for resale (CarterTrade).
class Carter extends JobGiver:
	const DRIVE_LEAD_HOURS := 0.3
	## Past its hour by this much, a run's driver may be any adult of the household, not only the
	## nearest (who may be held up).
	const ANYONE_AFTER_HOURS := 0.5
	const BUY_BEFORE_HOURS := 0.6
	const NEAR_CART_TILES := 80.0
	## Keeping to the cart (D68 a): within this many tiles of it, an adult of the household is in
	## reach of it (a few minutes' walk; the carter's home is about 15 tiles from the town's stop).
	const REACH_TILES := 40.0
	## One adult stays in reach of the standing cart in the hours before its next run (D68 a).
	const KEEP_NEAR_HOURS := 2.0
	## A job that leaves reach is reckoned at the walk there and back, plus this long.
	const AWAY_SLACK_HOURS := 0.5
	## Jobs not held back for the cart: the needs (eating keeps to the cart on its own, in
	## NeedsJobs.Eat), fire, theft and the carter's own work.
	const UNTETHERED := ["sleep", "eat", "steal", "escape", "keep_away", "fight", "return_bucket", "carter"]

	func kind() -> String:
		return "carter"

	## Whether these actions would keep an adult of the carter's household out of reach of the
	## standing cart in the 2 hours before its next run while nobody else of the household stays in
	## reach of it (D68 a). Never for anyone else, or while the cart is on the road (its driver is
	## aboard) or can't leave (the mule unfed).
	static func keeps_away(ctx: AIContext, actions: Array) -> bool:
		if ctx.household == null or ctx.household.role != "carter" or not ctx.is_adult():
			return false
		var cart := CartSystem.cart_of(ctx.world, ctx.household.id)
		if cart == null or cart.at == "" or not cart.mule_fed:
			return false
		var departure := cart.next_departure()
		if departure.is_empty():
			return false
		# How far the job goes from the cart, and how long it keeps them away: the walk from
		# where they stand through its places and back to the cart.
		var at := Vector2(cart.tile)
		var from := Vector2(ctx.pawn.tile)
		var walk := 0.0
		var farthest := from.distance_to(at)
		for a: Dictionary in actions:
			if str(a.get("type", "")) != "move":
				continue
			var to := Vector2(a["to"] as Vector2i)
			walk += from.distance_to(to)
			farthest = maxf(farthest, to.distance_to(at))
			from = to
		if farthest <= REACH_TILES:
			return false
		walk += from.distance_to(at)
		var tiles_per_hour := JobSystem.WALK_TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS * SimClock.TICKS_PER_HOUR \
			* ctx.pawn.speed_factor()
		var back_at := ctx.hour + walk / maxf(tiles_per_hour, 1.0) + AWAY_SLACK_HOURS
		if back_at <= float(departure[1]) - KEEP_NEAR_HOURS:
			return false  # back in reach before the run's last 2 hours
		return not _another_stays(ctx, cart)

	## Whether an adult of the household other than this one is in reach of the cart and not
	## about to leave it (nothing in their queue goes out of reach).
	static func _another_stays(ctx: AIContext, cart: Cart) -> bool:
		var at := Vector2(cart.tile)
		for pawn_id in ctx.household.member_ids:
			var p: Pawn = ctx.world.people[pawn_id]
			if p == ctx.pawn or not p.alive or p.age_years(ctx.day) < AIContext.ADULT_AGE \
					or Vector2(p.tile).distance_to(at) > REACH_TILES:
				continue
			var leaving := false
			for a: Dictionary in p.actions:
				if str(a.get("type", "")) == "move" and Vector2(a["to"] as Vector2i).distance_to(at) > REACH_TILES:
					leaving = true
					break
			if not leaving:
				return true
		return false

	## A meal for one kept to the cart in the other settlement (D68 a): food bought at an open
	## counter there (within NEAR_CART_TILES of the cart) with the coin they carry, and eaten (what's left of it is carried along for
	## the next meal). {} if there's none to be had.
	static func meal_by_cart(ctx: AIContext, score: float) -> Dictionary:
		var cart := CartSystem.cart_of(ctx.world, ctx.household.id)
		if cart == null or cart.at == "":
			return {}
		var settlement := cart.at
		var coin := ctx.pawn.inventory.count("coin", ctx.pawn.owner_key())
		for item_id: String in AIContext.FOOD_PREFERENCE:
			var d := ctx.db.item(item_id)
			var qty := ceili(d.units_per_display_unit() / d.meals)
			for shop in Shops.sellers(ctx.world, settlement, item_id):
				if shop == ctx.household or not Shops.is_open(ctx.world, shop, settlement) \
						or Shops.for_sale(ctx.world, shop, item_id, settlement) < qty:
					continue
				var unit := Shops.unit_price(ctx.world, shop, ctx.pawn, item_id)
				var counter := Shops.counter_tile(ctx.world, shop, settlement)
				if coin < maxi(roundi(qty * unit), 1) or Vector2(counter).distance_to(Vector2(cart.tile)) > NEAR_CART_TILES:
					continue  # not a counter far out (the hunter's home is halfway to town)
				return job(score, "eat:%d" % ctx.pawn.id, [JobScripts.go(counter),
					{"type": "buy", "shop": shop.id, "item": item_id, "qty": qty, "max": unit, "meal": true},
					{"type": "eat", "item": item_id}])
		return {}

	## Who may drive the cart's next run: an adult of the household in reach of it, or, when none
	## is, the one nearest it (alive and awake; ties to the first listed). So one waiting by the cart
	## in the other settlement isn't held up by one setting out from home (step 15b), and two by it
	## at home don't each leave it to the other.
	static func may_drive(world: WorldState, household: Household, cart: Cart, p: Pawn) -> bool:
		var at := Vector2(cart.tile)
		if Vector2(p.tile).distance_to(at) <= REACH_TILES:
			return true
		var day := world.clock.day_index()
		var best: Pawn = null
		var best_d := INF
		for pawn_id in household.member_ids:
			var q: Pawn = world.people[pawn_id]
			if not q.alive or q.asleep or q.age_years(day) < AIContext.ADULT_AGE:
				continue
			var d := Vector2(q.tile).distance_to(at)
			if d <= REACH_TILES:
				return false  # someone's by the cart
			if d < best_d:
				best_d = d
				best = q
		return best == p

	## Whether an adult of the carter's household, busy at something else, should drop it for the
	## cart's run now due (D68 a; AISystem's interrupts): the cart stands with nobody to drive it,
	## the run is due, nobody else of the household is on the way to drive, and they may drive it.
	static func drive_due(world: WorldState, p: Pawn) -> bool:
		if p.household_id == 0 or p.asleep or UNTETHERED.has(p.job_kind):
			return false
		var household: Household = world.households.get(p.household_id)
		if household == null or household.role != "carter" or p.age_years(world.clock.day_index()) < AIContext.ADULT_AGE:
			return false
		var cart := CartSystem.cart_of(world, household.id)
		if cart == null or cart.at == "" or cart.driver_id != 0 or not cart.mule_fed:
			return false
		var departure := cart.next_departure()
		var hour := world.clock.hour_of_day()
		if departure.is_empty() or hour < float(departure[1]) - DRIVE_LEAD_HOURS:
			return false
		var tag := "drive:%d" % cart.id
		for pawn_id in household.member_ids:
			if (world.people[pawn_id] as Pawn).job == tag:
				return false
		return hour >= float(departure[1]) + ANYONE_AFTER_HOURS or may_drive(world, household, cart, p)

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or ctx.household.role != "carter":
			return {}
		var world := ctx.world
		var cart := CartSystem.cart_of(world, ctx.household.id)
		if cart == null or cart.at == "" or CartSystem.riding(world, ctx.pawn) != null:
			return {}
		var hid := ctx.household.id
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var departure := cart.next_departure()
		# Time to drive: from wherever the carter is (a cart left at the other stop is fetched), by
		# one of the household who may (may_drive: in reach of the cart, or the nearest when nobody
		# is), or by anyone once the run is half an hour late.
		if not departure.is_empty() and cart.driver_id == 0 and cart.mule_fed \
				and ctx.hour >= float(departure[1]) - DRIVE_LEAD_HOURS and ctx.is_free("drive:%d" % cart.id) \
				and (ctx.hour >= float(departure[1]) + ANYONE_AFTER_HOURS or may_drive(world, ctx.household, cart, ctx.pawn)):
			var actions: Array = []
			if cart.at == ctx.household.settlement:
				var purse := mini(ctx.home_count("coin"), world.market.free_coin(world, key) - CarterTrade.KEEP_COIN_F)
				if purse > 0:
					actions.append_array([JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "coin", purse, key)])
				# A meal to take along, so hunger at the other stop doesn't mean walking home.
				var food := ctx.ready_food_at_home()
				if food != "" and ctx.ready_food_carried() == "":
					var d := ctx.db.item(food)
					var lunch := JobScripts.take(home, food, ceili(d.units_per_display_unit() / d.meals), key)
					lunch["optional"] = true
					if purse <= 0:
						actions.append(JobScripts.go(ctx.household.home_tile))
					actions.append(lunch)
			actions.append(JobScripts.go(cart.tile))
			actions.append({"type": "ride", "cart": cart.id, "driver": true})
			return job(88.0, "drive:%d" % cart.id, actions)
		if Vector2(ctx.pawn.tile).distance_to(Vector2(cart.tile)) > NEAR_CART_TILES:
			return {}
		var place := "cart:%d" % cart.id
		if cart.at == ctx.household.settlement and ctx.is_free("carter:%d:unload" % hid):
			for stack in cart.inventory.stacks:
				if stack.owner != key:
					continue
				var put := JobScripts.drop(home, stack.item_id, 0)
				put["owner"] = key
				var actions: Array = [JobScripts.go(cart.tile), JobScripts.take(place, stack.item_id, stack.quantity, key),
					JobScripts.go(ctx.household.home_tile), put]
				if CarterTrade.GOODS.has(stack.item_id):
					actions.append(JobScripts.go(world.market.board_tile(world, cart.at)))
					actions.append({"type": "trade", "settlement": cart.at, "sell": [stack.item_id]})
				return job(60.0, "carter:%d:unload" % hid, actions)
		# Away from home, the carter stays with the cart until it leaves: buying while there's
		# time, otherwise waiting by it (above gathering and trade work, below meals).
		if cart.at != ctx.household.settlement and not departure.is_empty() and ctx.is_free("carter:%d:away" % hid):
			if ctx.hour < float(departure[1]) - BUY_BEFORE_HOURS \
					and ctx.plan().get("carter_visit", "") != "%d:%s" % [ctx.day, departure[1]]:
				return job(79.0, "carter:%d:away" % hid, [JobScripts.go(world.market.board_tile(world, cart.at)),
					{"type": "carter_buy", "cart": cart.id}])
			var wait_ticks := SimClock.hours_to_ticks(float(departure[1]) - DRIVE_LEAD_HOURS - ctx.hour)
			if wait_ticks > 0:
				return job(79.0, "carter:%d:away" % hid, [JobScripts.go(cart.tile),
					{"type": "wait", "ticks": mini(wait_ticks, 300)}])
		return {}


## Market day (GDD §24): the hamlet baker rides the morning cart to Hale Market with
## bread, pays the 1f stall fee at the manor, keeps a stall in the square until the
## afternoon cart, and rides home. If the cart isn't there or doesn't go, they walk.
class Stall extends JobGiver:
	const FROM_HOUR := 7.5
	const LAST_START := 9.8
	const UNTIL_RIDE := 13.75
	const UNTIL_WALK := 15.0
	const LOAD := 24

	func kind() -> String:
		return "stall"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or ctx.household.role != "baker":
			return {}
		var world := ctx.world
		if not Shops.is_market_day(world) or ctx.hour < FROM_HOUR or ctx.hour >= LAST_START:
			return {}
		var hid := ctx.household.id
		var town := ""
		for settlement in world.market.settlements():
			if settlement != ctx.household.settlement and Shops.has_stalls(world, settlement):
				town = settlement
		if town == "" or not ctx.is_free("stall:%d" % hid) or Shops.stall_keeper(world, ctx.household, town) != null:
			return {}
		var n := mini(Shops.for_sale(world, ctx.household, "bread"), LOAD)
		if n < 8:
			return {}
		var manor: Household = null
		for household_id in world.households:
			var other: Household = world.households[household_id]
			if other.role == "manor" and other.settlement == town:
				manor = other
		if manor == null:
			return {}
		var key := ctx.household.owner_key()
		var home := home_ref(ctx)
		var cart: Cart = null
		for cart_id in world.carts:
			cart = world.carts[cart_id]
		var departure := cart.next_departure() if cart != null else []
		var ride := cart != null and cart.at == ctx.household.settlement and not departure.is_empty() \
			and str(departure[0]) == town and float(departure[1]) <= LAST_START + 0.5
		var coin := Shops.STALL_FEE_F + (2 * Cart.FARE_F if ride else 0)
		if ctx.home_count("coin") < coin:
			return {}
		var actions: Array = [JobScripts.go(ctx.household.home_tile), JobScripts.take(home, "bread", n, key),
			JobScripts.take(home, "coin", coin, key)]
		if ride:
			actions.append(JobScripts.go(cart.tile))
			actions.append({"type": "ride", "cart": cart.id, "to": town, "optional": true})
		var lord := Ownership.faction(ctx.household.faction_id)
		actions.append_array([JobScripts.go(manor.home_tile),
			{"type": "give", "place": "home:%d" % manor.id, "item": "coin", "qty": Shops.STALL_FEE_F, "to": lord},
			JobScripts.go(world.market.board_tile(world, town) + Vector2i(1, 1)),
			{"type": "stall", "settlement": town, "until": UNTIL_RIDE if ride else UNTIL_WALK}])
		if ride:
			actions.append(JobScripts.go(cart.stops[town]))
			actions.append({"type": "ride", "cart": cart.id, "to": ctx.household.settlement, "optional": true})
		actions.append(JobScripts.go(ctx.household.home_tile))
		actions.append(JobScripts.stash(home))
		return job(63.0, "stall:%d" % hid, actions)


## Credit (GDD §C3, Credit): coin lent to the household at dawn waits at the lender's home;
## someone fetches it, before alms and before paying for the day's deals.
class Borrow extends JobGiver:
	func kind() -> String:
		return "borrow"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime():
			return {}
		var tag := "borrow:%d" % ctx.household.id
		if not ctx.is_free(tag):
			return {}
		var key := ctx.household.owner_key()
		var ids := ctx.world.households.keys()
		ids.sort()
		for household_id in ids:
			var lender: Household = ctx.world.households[household_id]
			if lender == ctx.household:
				continue
			var n := lender.stores.count("coin", key)
			if n > 0:
				return job(69.0, tag, [JobScripts.go(lender.home_tile), JobScripts.take("home:%d" % lender.id, "coin", n, key),
					JobScripts.go(ctx.household.home_tile), JobScripts.stash(home_ref(ctx))])
		return {}


## Credit: today's repayments (the plan's, from coin above the day's needs), carried to the
## lender's home, oldest loan first. Above the trade, below the chores.
class Repay extends JobGiver:
	const LAST_START := 16.0

	func kind() -> String:
		return "repay"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.is_adult() or not ctx.has_home() or not ctx.is_daytime() or ctx.hour >= LAST_START:
			return {}
		var credit: Dictionary = ctx.plan().get("credit", {})
		var done: Dictionary = credit.get("repaid_today", {})
		var key := ctx.household.owner_key()
		for entry: Dictionary in credit.get("repay", []):
			var loan_id := int(entry["loan"])
			var tag := "repay:%d" % loan_id
			if done.has(loan_id) or not ctx.is_free(tag):
				continue
			var loan: Dictionary = ctx.world.loans.get(loan_id, {})
			var lender: Household = ctx.world.households.get(int(loan.get("lender", 0)))
			if lender == null or not Services.is_going(ctx.world, lender):
				continue
			var amount := mini(int(entry["amount_f"]), int(loan["amount_f"]) - int(loan["repaid_f"]))
			var short := amount - ctx.pawn.inventory.count("coin", key)
			if amount <= 0 or (short > 0 and ctx.home_count("coin") < short):
				continue
			var actions: Array = []
			if short > 0:
				actions.append_array([JobScripts.go(ctx.household.home_tile), JobScripts.take(home_ref(ctx), "coin", short, key)])
			actions.append_array([JobScripts.go(lender.home_tile), {"type": "repay", "loan": loan_id, "qty": amount},
				JobScripts.go(ctx.household.home_tile), JobScripts.stash(home_ref(ctx))])
			return job(63.0, tag, actions)
		return {}


## Hired work (GDD §34, Labour): someone hired for the day does the employer's work as one of
## its own: the job the employer's trade would give one of its members, with every action
## marked for the employer (what's made is the employer's) and with the hire (the day counts as
## worked). Nothing to do for the employer just now: nothing here (the worker's own trade waits).
class HiredWork extends JobGiver:
	var _tasks := {"farm": TradeJobs.Farmer.new(), "fell": TradeJobs.Woodward.new(), "haul": Trip.new(), "carry": Carry.new()}

	func kind() -> String:
		return "hired"

	func offer(ctx: AIContext) -> Dictionary:
		if not Labour.at_work(ctx.world, ctx.pawn):
			return {}
		var hire := Labour.hire_of(ctx.world, ctx.pawn)
		var employer: Household = ctx.world.households.get(int(hire["employer"]))
		if employer == null or not _tasks.has(str(hire["task"])):
			return {}
		var for_employer := AIContext.new(ctx.world, ctx.pawn, ctx.tick, ctx.claims, ctx.claimed_sites)
		for_employer.household = employer
		var work: Dictionary = (_tasks[str(hire["task"])] as JobGiver).offer(for_employer)
		if work.is_empty():
			return {}
		for a: Dictionary in work["actions"]:
			a["for"] = employer.owner_key()
			a["hire"] = int(hire["id"])
			if a["type"] == "take" and not a.has("owner"):
				a["owner"] = employer.owner_key()  # the employer's seed and grain, not anyone else's
		return job(float(work["score"]), str(work["tag"]), work["actions"])


## A carrier's day for the woodward (D62, Woodpiles.to_carry), offered through HiredWork with the
## woodward's household as the context's: a load of firewood, as much as one can carry, from his
## stock at home to his town woodpile, again and again until 17:00 or there's no more to carry.
class Carry extends JobGiver:
	func kind() -> String:
		return "carry"

	func offer(ctx: AIContext) -> Dictionary:
		var h := ctx.household
		var town := Woodpiles.away(ctx.world, h)
		if town == "" or not ctx.is_daytime() or not ctx.is_free("carry:%d" % h.id):
			return {}
		var key := h.owner_key()
		var n := mini(Woodpiles.to_carry(ctx.world, h, h.plan), floori(ctx.room_kg() / ctx.db.item(Woodpiles.ITEM).weight_kg(1)))
		if n <= 0:
			return {}
		var dest := Woodpiles.pile_in(ctx.world, h, town)
		var down := JobScripts.drop("station:%d" % dest.id, Woodpiles.ITEM, n)
		down["owner"] = key
		var actions: Array = [JobScripts.go(h.home_tile), JobScripts.take("home:%d" % h.id, Woodpiles.ITEM, n, key),
			JobScripts.go(dest.tile), down]
		return job(58.0, "carry:%d" % h.id, actions)


## Paid for a hired day (Labour.pay): after 17:00 the worker brings the employer's things back to
## its home and is paid there, then goes home. A day never started isn't paid, but anything of
## the employer's in hand still goes back (HouseholdJobs.ReturnGoods too, after the day).
class Wages extends JobGiver:
	func kind() -> String:
		return "wages"

	func offer(ctx: AIContext) -> Dictionary:
		var hire := Labour.hire_of(ctx.world, ctx.pawn)
		if hire.is_empty() or bool(hire["paid"]) or ctx.hour < Labour.PAY_HOUR or not ctx.has_home():
			return {}
		var employer: Household = ctx.world.households.get(int(hire["employer"]))
		if employer == null:
			return {}
		var holding := false
		for stack in ctx.pawn.inventory.stacks:
			holding = holding or stack.owner == employer.owner_key()
		if not bool(hire["worked"]) and not holding:
			return {}  # a day never started: nothing to be paid for or to bring back
		var place := "home:%d" % employer.id
		var actions: Array = [JobScripts.go(employer.home_tile)]
		for stack in ctx.pawn.inventory.stacks:
			if stack.owner == employer.owner_key():
				var back := JobScripts.drop(place, stack.item_id, stack.quantity)
				back["stack"] = stack.id
				back["optional"] = true
				actions.append(back)
		actions.append_array([{"type": "wage", "hire": int(hire["id"])}, JobScripts.go(ctx.household.home_tile),
			JobScripts.stash(home_ref(ctx))])
		return job(66.0, "wages:%d" % int(hire["id"]), actions)
