class_name HouseholdPlanner
extends SimSystem
## The household planner (GDD §10, §33). Every dawn each household looks at what
## it has and what it will need, and writes a plan the AI follows:
##   food    meals needed until the next harvest (farm households) or for the next
##           2 days (households that buy their food), what it has, and rationing:
##           1.5 meals a day below the need, 1 a day below 0.6x the need
##   seed    grain kept for sowing (eaten only by the starving, when nothing else is left)
##   fuel    days of fuel left, need through the end of next winter, and fuel
##           rationing (let the hearth go out between meals) below 2 days
##   tools   tools worn below 20%, to mend or replace (with wants, below 40% when the coin
##           beyond the savings target covers it)
##   coin    dues coming up (GDD §25), the savings target (with wants, D30: 4 days of food
##           spending, x2 if Greedy, with the dues due in 8 days and loans owed on top; with the
##           comforts: half a year's coin costs) and spare coin for wants or comforts
##   targets for a trade, the stock it keeps: its own use plus its stock space while it
##           has seen buyers on the boards (one lot if not), while making it pays
##   agenda  tasks with a priority 0-1, which add up to 50% to the job scores of matching work
##   orders  bids for what it's short of (whole lots, at a price that rises with urgency,
##           within its coin) and asks for its surplus, posted on its own board
##   trip    when a need is urgent and its own board couldn't fill it this morning, a
##           member goes to the other settlement's board, if it's known to sell it there
## Goods already bought but not yet carried home count as had. Prices are its own
## board's reference prices. Urgency = clamp(1 - days of supply / 4, 0, 1).

const RUN_HOUR := 5
const MEALS_PER_DAY := 2.0
const FOOD_MARGIN := 1.15
const FUEL_MARGIN := 1.1
const SURPLUS_MARGIN := 1.1
const BUYER_FOOD_DAYS := 2
const URGENCY_DAYS := 4.0
const REDUCED_RATION_BELOW := 1.0
const MINIMAL_RATION_BELOW := 0.6
const FUEL_RATION_DAYS := 2.0
const FUEL_BUY_DAYS := 4.0
const TOOL_REPLACE_BELOW := 0.2
const MAX_BID := 2.5
## The lowest bid a household short of coin makes, x the reference price.
const MIN_BID := 0.75
## Households that don't farm (or bake) buy bread for about this share of their meals,
## and cook grain as pottage for the rest; all bread when they can't keep a fire.
const BREAD_SHARE := 0.5
const AGENDA_BOOST := 0.5
## Boosted work scores stop here: below water (64), the barn (66), fuel (70), cooking (72),
## gathering deadwood when fuel is urgent (67+) and eating (75+).
const WORK_CEILING := 62.0
## Meals per kg when planning: grain as pottage, flour as bread, raw venison roasted.
const GRAIN_MEALS_PER_KG := 2.0
## Grain cooked as gruel, without a pot (D51): half the meals a kilo.
const GRUEL_MEALS_PER_KG := 1.0
const FLOUR_MEALS_PER_KG := 2.0
const RAW_MEAT_MEALS_PER_KG := 2.0
## Most of each good a trade keeps for sale (its stock space), in base units. Half of
## it is the guess at demand before the boards have any history.
const STOCK_SPACE := {
	"woodward": {"firewood": 400, "plank": 20, "charcoal": 30, "arrow": 16, "bark": 20000, "flail": 1},
	"baker": {"bread": 24},
	"hunter": {"venison_smoked": 10000, "leather": 6},
	"smith": {"axe": 2, "sickle": 2, "knife": 4, "pot": 6},
	"shop": {"shoes": 6, "pack": 2, "tunic": 6, "hood": 6, "linen_strips": 10},
	"farmer": {"flax_fibre": 10000},
}
## A trade stocks up to its stock space while it has seen bids in the last DEMAND_DAYS days.
const DEMAND_DAYS := 3
## Goods that keep only a few days (bread: 3) are made to sales instead: SALES_STOCK_DAYS
## days of what the household sold over the last SALES_DAYS days, between a lot and the space.
const SOLD_TO_ORDER_HOURS := 96.0
const SALES_DAYS := 3
const SALES_STOCK_DAYS := 1.5
## A trip to the other board: for food or fuel this urgent, if the price known there
## (x1.1 for the walk) is within the bid.
const TRIP_URGENCY := 0.5
const TRIP_MARKUP := 1.1
const TRIP_GOODS := ["grain", "bread", "firewood"]
## The recipe that makes each good for sale.
const MADE_BY := {"firewood": "split_firewood", "plank": "saw_planks", "charcoal": "burn_charcoal",
	"bread": "bake_bread", "venison_smoked": "smoke_venison", "axe": "forge_axe", "sickle": "forge_sickle", "arrow": "make_arrows",
	"knife": "forge_knives", "bark": "fell_tree", "leather": "tan_hide", "shoes": "make_shoes", "pack": "make_pack",
	"flax_fibre": "scutch_flax", "tunic": "sew_tunic", "hood": "sew_hoods", "linen_strips": "cut_linen_strips",
	"pot": "fire_pots", "flail": "make_flail"}
## Flax fibre a bolt of linen takes (spun into yarn, then woven; D38), and what a bolt makes.
const FIBRE_PER_BOLT_G := 1000
const PER_BOLT := {"tunic": 1, "hood": 2, "linen_strips": 20}
## Bark a hide takes in the tanning pit (tan_hide), and leather a pair of shoes and a pack take.
const BARK_PER_HIDE_G := 2000
const READY_FOOD := ["pottage", "venison_roast", "bread", "venison_smoked", "venison_salted"]
## The hunter hunts while the herd is above this (GDD §31).
const HUNT_ABOVE := 10
## Venison in a carcass, once butchered (butcher_deer), for the hunter's planning.
const CARCASS_VENISON_G := 15000
const VENISON_MEALS_PER_KG := 2.0


func get_id() -> StringName:
	return &"planner"


func run(world: WorldState, _tick: int) -> void:
	plan_all(world)


## Plans every household, posts their orders (and the lord's) on their own boards,
## matches the boards, then plans shop visits and trips for what the boards didn't fill.
static func plan_all(world: WorldState) -> void:
	var household_ids := world.households.keys()
	household_ids.sort()
	var day := world.clock.day_index()
	for household_id in household_ids:
		mark_down_unsold(world, world.households[household_id])
	Credit.dawn(world)
	for household_id in household_ids:
		var h: Household = world.households[household_id]
		if h.role == "manor":
			_manor_keep(world, h)
		if world.market.has_board(h.settlement):
			h.known_boards[h.settlement] = {"day": day, "offered": null}
		h.plan = plan_household(world, h)
	Credit.arrange(world)  # those short of coin borrow, then plan their bids again
	for household_id in household_ids:
		Feasts.plan_eve(world, world.households[household_id])  # the feast's grain, on its eve (D64)
		post_orders(world, world.households[household_id])
	_lord_orders(world)
	for settlement in world.market.settlements():
		world.market.match_board(world, settlement)
	for household_id in household_ids:
		var h: Household = world.households[household_id]
		plan_shopping(world, h)
		plan_trip(world, h)
		plan_comforts(world, h)
	Labour.clear(world)  # the day's hires, the trips planned too


## The steward gives the lord's household its keep each dawn from the lord's coin at the
## manor: its own purse is topped up to MANOR_KEEP_F. The lord's coffer target of 300d
## governs what he spends beyond that: on market days, comforts (plan_comforts).
const MANOR_KEEP_F := 60
const LORD_COFFER_TARGET_F := 1200


## Comforts (GDD §33) or wants (§C3, D30), on market days: a household spends up to half its
## coin beyond its savings target (with the comforts, half a year's coin costs; with wants, twice
## its 4 days of food, D30), the dues it owes and, with wants, its bids still open and the tools
## it mends or replaces today, x its head's comfort spending (Frugal 0.5, Spendthrift 2): 40% on
## clothes (worn-out ones first, then any below 60% of their life), 40% on meals at the inn
## (one each), 20% put toward a better tool, a new one
## for its trade when its best is below 75% (saved up over market days until it can be
## bought). What those don't spend goes on a better table: tasty food (smoked venison) from
## a shop in its settlement, or bread where there's none, up to TABLE_DAYS days of the
## household's meals. The lord's household spends half the lord's coin beyond his coffer
## target, handed to it by the steward.
const COMFORT_SHARE := 0.5
## Wants (§C3, D30; 14e2), when WorldState.wants is on: the savings target is SAVINGS_FOOD_DAYS
## days of the household's food spending (x2 if Greedy), with the dues due in the next
## DUES_AHEAD_DAYS days and what it owes on loans on top; it spends on wants (the same clothes,
## inn meals, better tool and better table as the comforts) only beyond WANTS_ABOVE x the food
## part. Once its savings are met it mends or replaces a tool below TOOL_WANTED_BELOW.
const SAVINGS_FOOD_DAYS := 4.0
const DUES_AHEAD_DAYS := 8
const WANTS_ABOVE := 2.0
const TOOL_WANTED_BELOW := 0.4
const TABLE_DAYS := 2
## The savings target: this much of a year's expected coin costs.
const SAVINGS_YEAR_SHARE := 0.5
const CLOTHES_SHARE := 0.4
const MEALS_SHARE := 0.4
const CLOTHES_WORN_BELOW := 0.6
const BETTER_TOOL_BELOW := 0.75
## The tool a better one is bought of, by trade (everyone else: a knife).
const TRADE_TOOL := {"farmer": "sickle", "woodward": "axe"}


static func plan_comforts(world: WorldState, h: Household) -> void:
	var plan := h.plan
	if not plan.has("coin") or not Shops.is_market_day(world):
		plan["comforts"] = {}
		return
	var key := h.owner_key()
	var budget := 0.0
	if h.role == "manor":
		var lord := Ownership.faction(h.faction_id)
		var excess := Market.coin_held(world, lord) - LORD_COFFER_TARGET_F
		budget = maxf(excess, 0.0) * COMFORT_SHARE * _head_multiplier(world, h, "comfort_spend_mult")
		var handed := mini(floori(budget), h.stores.count("coin", lord))
		if handed > 0:
			Shops._hand_over(world, h.stores, h.stores, "coin", handed, lord, key)
		budget = handed
	else:
		var owed := 0
		for o in plan.get("owed", []):
			owed += int(o["amount_f"])
		var spare := float(world.market.free_coin(world, key)) - float(plan["coin"].get("wants_above", plan["coin"]["savings_target"])) \
			- owed - float(plan["coin"].get("tools_f", 0.0))
		if world.wants:  # and what its bids still open on the board would take, each at its price
			for o: Dictionary in world.market.orders(h.settlement):
				if o["owner"] == key and o["side"] == "bid":
					spare -= int(o["qty"]) * float(o["price"])
			spare -= winter_fuel_f(world, h, plan)  # needs before wants (D63)
		budget = maxf(spare, 0.0) * COMFORT_SHARE * _head_multiplier(world, h, "comfort_spend_mult")
	var shopping: Array = plan.get("shopping", [])
	# A better tool: is one wanted? If so its share is saved toward it.
	var tool_id := str(TRADE_TOOL.get(h.role, "knife"))
	var best := -1.0
	var d_tool := world.content.item(tool_id)
	for tool in plan.get("tools", []):
		if tool["item"] == tool_id:
			best = maxf(best, float(tool["left"]))
	var tool_wanted := best < BETTER_TOOL_BELOW and d_tool != null
	var tool_share := budget * (1.0 - CLOTHES_SHARE - MEALS_SHARE) if tool_wanted else 0.0
	# Clothes: worn-out ones first, then the most worn, unless new ones wait at home.
	var clothes_budget := budget * CLOTHES_SHARE
	var clothes_spent := 0.0
	var worn_list := []
	for pawn_id in h.member_ids:
		var p: Pawn = world.people[pawn_id]
		if not p.alive:
			continue
		for worn in p.worn_clothing():
			var left := float(worn.durability) / maxf(worn.max_durability, 1.0)
			if left < CLOTHES_WORN_BELOW and not _has_spare(h, worn.item_id):
				worn_list.append([left, worn.item_id, worn.id])
	worn_list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[2] < b[2]))
	var buying := {}
	for entry in worn_list:
		if buying.has(entry[1]):
			continue  # one of each kind a market day
		var price := _town_price(world, h, str(entry[1]))
		if clothes_spent + price <= clothes_budget:
			shopping.append({"item": entry[1], "qty": 1, "max": price * 1.1, "urgency": 0.0, "comfort": true})
			clothes_spent += price
			buying[entry[1]] = true
	# Meals at the inn, one each, from their share and what the clothes left.
	var meals_budget := budget - tool_share - clothes_spent
	var meals := mini(int(plan["members"]), floori(meals_budget / Shops.MEAL_PRICE_F))
	# The better tool, once enough has been put by for it.
	if tool_wanted:
		h.tool_fund += tool_share
		var price := _town_price(world, h, tool_id)
		if h.tool_fund >= price:
			shopping.append({"item": tool_id, "qty": 1, "max": price * 1.1, "urgency": 0.0, "comfort": true})
			h.tool_fund -= price
	else:
		h.tool_fund = 0.0
	# A better table with what's left: tasty food if a shop here has it, else bread.
	var table_budget := meals_budget - meals * Shops.MEAL_PRICE_F
	var table := {}
	if h.role != "hunter" and h.role != "baker":
		for food_id in ["venison_smoked", "bread"]:
			if Shops.stock_in(world, h.settlement, food_id) <= 0:
				continue
			var d := world.content.item(food_id)
			var unit := world.price_of(food_id, h.settlement) * Shops.RETAIL_MARKUP
			var wanted := ceili(int(plan["members"]) * MEALS_PER_DAY * TABLE_DAYS / d.meals * d.units_per_display_unit())
			var qty := mini(wanted, floori(table_budget / unit))
			if qty * d.weight_kg(1) >= 0.5:  # a loaf or half a kg at least
				shopping.append({"item": food_id, "qty": qty, "max": unit * 1.1, "urgency": 0.0, "comfort": true})
				table = {"item": food_id, "qty": qty}
			break
	plan["shopping"] = shopping
	plan["comforts"] = {"budget": budget, "inn_meals": meals, "clothes": clothes_spent, "tool_fund": h.tool_fund, "table": table}


## Coin for the firewood still to buy toward winter, kept from the wants (D63: needs before
## wants, as D55 for tools): in summer and autumn, all of winter's burn and 4 days' more, less
## what the household has, at its board's price. Not the woodward's, who makes his own.
static func winter_fuel_f(world: WorldState, h: Household, plan: Dictionary) -> float:
	var season := world.clock.season()
	var fuel: Dictionary = plan.get("fuel", {})
	if h.role == "woodward" or float(fuel.get("daily", 0.0)) <= 0.0 \
			or (season != SimClock.Season.SUMMER and season != SimClock.Season.AUTUMN):
		return 0.0
	var daily := float(fuel["daily"])
	var still := daily * FUEL_BUY_DAYS + daily * 2.0 * SimClock.DAYS_PER_SEASON - float(fuel["have"])
	return maxf(still, 0.0) * world.price_of("firewood", h.settlement)


static func _has_spare(h: Household, item_id: String) -> bool:
	for stack in h.stores.stacks:
		if stack.item_id == item_id and stack.durability > 0:
			return true
	return false


## The counter price of a good in the market town (where clothes and tools are sold).
static func _town_price(world: WorldState, h: Household, item_id: String) -> float:
	var where := h.settlement
	for settlement in world.market.settlements():
		if Shops.has_stalls(world, settlement):
			where = settlement
	return world.price_of(item_id, where) * world.content.item(item_id).units_per_display_unit() * Shops.RETAIL_MARKUP


static func _manor_keep(world: WorldState, h: Household) -> void:
	var lord := Ownership.faction(h.faction_id)
	var short := MANOR_KEEP_F - Market.coin_held(world, h.owner_key())
	var n := mini(short, h.stores.count("coin", lord))
	if n > 0:
		Shops._hand_over(world, h.stores, h.stores, "coin", n, lord, h.owner_key())


## The lord's reserve rule (GDD §23, §34), run by the reeve and the steward: the lord's
## grain in each settlement's barn beyond a 20 kg reserve is offered on that board; above
## 2x base the reserve is sold too; below 0.5x base they bid to fill the reserve.
const LORD_RESERVE_G := 20000
const LORD_SELL_ABOVE := 2.0
const LORD_BUY_BELOW := 0.5


static func _lord_orders(world: WorldState) -> void:
	var market := world.market
	for faction_id in world.factions:
		var lord := Ownership.faction(faction_id)
		for settlement in market.settlements():
			market.cancel(settlement, lord)
			var barn := settlement_barn(world, settlement)
			if barn == null:
				continue
			var base := world.content.item("grain").base_price_per_unit()
			var ref := world.price_of("grain", settlement)
			var have := barn.pile.count("grain", lord)
			var lot := world.content.item("grain").bulk_lot
			var keep := 0 if ref > base * LORD_SELL_ABOVE else LORD_RESERVE_G
			var lots := (have - keep) / lot
			if lots > 0:
				market.post(world, settlement, "ask", lord, "grain", lots * lot, ref * Market.ASK_MULT, "station:%d" % barn.id)
			elif ref < base * LORD_BUY_BELOW and have < LORD_RESERVE_G:
				market.post(world, settlement, "bid", lord, "grain", ceili(float(LORD_RESERVE_G - have) / lot) * lot, ref)


## The lord's barn in a settlement: the barn nearest its board.
static func settlement_barn(world: WorldState, settlement: String) -> Station:
	var tile := world.market.board_tile(world, settlement)
	var best: Station = null
	var best_d := INF
	for s in world.stations_of("barn"):
		var d := Vector2(tile).distance_squared_to(Vector2(s.tile))
		if d < best_d:
			best_d = d
			best = s
	return best


## The hunter buys arrows at the woodward's counter when he's down to ARROWS_LOW.
const ARROWS_LOW := 12
const ARROWS_WANTED := 20


## After the morning's matching, what to buy at shops: tools worn past repair, arrows, and
## food or fuel still wanted urgently that a shop sells (at up to the bid x1.25): in the
## settlement first, before anyone sets off for the other settlement; else at a shop in the
## other settlement, unless its board is known to sell it within the bid (a trip goes there
## instead, plan_trip). Worn tools still worth mending go to the smith instead, while he has room
## for them (D55: charcoal beyond the tools waiting at his forge and those others plan to take him
## today); until then they stay at home in use.
static func plan_shopping(world: WorldState, h: Household) -> void:
	var plan := h.plan
	if not plan.has("orders"):
		return
	var key := h.owner_key()
	var shopping := []
	var repairs := []
	var smith := Services.any_repairer(world, h.settlement)
	var room := Services.repair_room(world, smith) - repairs_planned(world, smith, h) if smith != null else 0
	for tool in plan["tools"]:
		if not tool["replace"]:
			continue
		if tool["repairable"]:
			if room > 0:
				repairs.append(tool["stack"])
				room -= 1
			elif bool(tool.get("fee_kept", false)) and plan.has("coin"):  # its fee needn't be kept from the wants
				plan["coin"]["tools_f"] = maxf(float(plan["coin"].get("tools_f", 0.0)) - Services.REPAIR_FEE_F, 0.0)
		elif not bool(tool.get("spare", false)):
			var unit := world.price_of(str(tool["item"]), h.settlement) * Shops.RETAIL_MARKUP * 1.2
			shopping.append({"item": tool["item"], "qty": 1, "max": unit, "urgency": 0.0})
	for item_id: String in plan.get("missing", []):
		# A tool it can't do without and has none of: a pot to cook in (D39), the farm's flail.
		shopping.append({"item": item_id, "qty": 1, "max": kit_budget(world, h, item_id), "urgency": TRIP_URGENCY,
			"kit": true})  # paid in grain if its coin falls short (D51)
	if not world.pots_needed and not _has_item(world, h, "pot"):
		# Pots not needed (D40): one is still bought when there's coin, like a worn tool.
		shopping.append({"item": "pot", "qty": 1, "max": kit_budget(world, h, "pot") / 1.25, "urgency": 0.0})
	var food_instead := false
	for o in plan["orders"]["buy"]:
		var item_id := str(o["item"])
		var u := float(plan["fuel"]["urgency"]) if item_id == "firewood" else float(plan["food"]["urgency"])
		var open := world.market.open_qty(h.settlement, key, item_id, "bid")
		if u < TRIP_URGENCY or open <= 0:
			continue
		if Shops.stock_in(world, h.settlement, item_id) > 0:
			shopping.append({"item": item_id, "qty": open, "max": float(o["price"]) * Shops.RETAIL_MARKUP, "urgency": u})
			continue
		var elsewhere := _shop_elsewhere(world, h, item_id, open, float(o["price"]))
		if elsewhere.is_empty() and item_id != "firewood" and not food_instead and not o.get("feast", false):
			var instead := _food_instead(world, h, float(o["bid_mult"]), shopping)
			food_instead = not instead.is_empty()
			if food_instead:
				instead["urgency"] = u
				_add_food(shopping, instead)
			elif READY_FOOD.has(item_id):
				plan["no_ready_food"] = true  # none to be had anywhere: tomorrow, grain for all of it
			continue
		if not elsewhere.is_empty():
			elsewhere["urgency"] = u
			shopping.append(elsewhere)
	# Food wanted urgently with no bid for it at all (its coin short of a whole lot on the board):
	# a ready food at a counter, as far as its coin goes (a counter sells any quantity), as above.
	var food: Dictionary = plan["food"]
	if float(food.get("urgency", 0.0)) >= TRIP_URGENCY and not _bids_for_food(plan) \
			and float(plan["orders"].get("left_f", 0.0)) >= 1.0:
		var instead := _food_instead(world, h, minf(1.0 + 1.5 * float(food["urgency"]), MAX_BID), shopping)
		if not instead.is_empty():
			instead["urgency"] = float(food["urgency"])
			_add_food(shopping, instead)
	if h.role == "hunter":
		var arrows := 0
		for inv in _household_inventories(world, h):
			arrows += inv.count("arrow", key)
		if arrows < ARROWS_LOW:
			shopping.append({"item": "arrow", "qty": ARROWS_WANTED - arrows,
				"max": world.price_of("arrow", h.settlement) * Shops.RETAIL_MARKUP * 1.2, "urgency": 0.0})
	plan["shopping"] = shopping
	plan["repairs"] = repairs


## What to buy at a shop in another settlement instead (D36), or {}: the item itself, at up to
## the bid x1.25; for ready food none of the other settlement's shops have, another ready food
## (the hunter's venison) for as many meals, at the same price a meal. Not where a trip to the
## board goes for it (plan_trip). So a household starving with coin walks to the other
## settlement's baker or hunter rather than wait at home.
static func _shop_elsewhere(world: WorldState, h: Household, item_id: String, qty: int, bid: float) -> Dictionary:
	var head := Market.head(world, h.owner_key())
	var options: Array = [item_id]
	if AIContext.FOOD_PREFERENCE.has(item_id):
		for food_id in AIContext.FOOD_PREFERENCE:
			if food_id != item_id:
				options.append(food_id)
	var meals_each := _meals_per_unit(world, item_id)
	for option: String in options:
		var max_unit := bid * Shops.RETAIL_MARKUP
		var n := qty
		if option != item_id:
			var ratio := _meals_per_unit(world, option) / meals_each
			max_unit *= ratio
			n = ceili(qty / ratio)
		for settlement in world.market.settlements():
			if settlement == h.settlement or _trip_buys(world, h, str(settlement), item_id, bid):
				continue
			for shop in Shops.sellers(world, str(settlement), option):
				if shop != h and Shops.for_sale(world, shop, option, str(settlement)) > 0 \
						and Shops.unit_price(world, shop, head, option) <= max_unit:
					return {"item": option, "qty": n, "max": max_unit}
	return {}


## Whether today's orders bid for its own food: grain or a ready food (not the lord's feast grain).
static func _bids_for_food(plan: Dictionary) -> bool:
	for o in plan["orders"]["buy"]:
		if (str(o["item"]) == "grain" or READY_FOOD.has(str(o["item"]))) and not o.get("feast", false):
			return true
	return false


## When no shop sells the food it bids for, nor one in the other settlement a ready food for
## it (_shop_elsewhere): a ready food for the meals it's short of (less ready food already on its
## shopping list), at up to what a meal of bread would cost at a counter at its bid (the bid's
## multiple of the bread's reference price, x1.25), at a shop in its own settlement first, then
## the other's; or {}. So a household that buys grain to cook or bake, in a year when nobody
## sells grain, buys the hunter's venison rather than starve with coin (the hamlet's bakers on
## seed 15, step 15b).
static func _food_instead(world: WorldState, h: Household, bid_mult: float, shopping: Array) -> Dictionary:
	var food: Dictionary = h.plan.get("food", {})
	var meals := float(food.get("need_meals", 0.0)) - float(food.get("have_meals", 0.0))
	for entry: Dictionary in shopping:  # less the ready food already to be bought
		if READY_FOOD.has(str(entry["item"])) and not entry.get("comfort", false):
			meals -= int(entry["qty"]) * _meals_per_unit(world, str(entry["item"]))
	if meals <= 0.0:
		return {}
	var per_meal := world.price_of("bread", h.settlement) * bid_mult * Shops.RETAIL_MARKUP / _meals_per_unit(world, "bread")
	var head := Market.head(world, h.owner_key())
	var places: Array = [h.settlement]
	for settlement in world.market.settlements():
		if settlement != h.settlement:
			places.append(settlement)
	for settlement: String in places:
		for option: String in AIContext.FOOD_PREFERENCE:
			var each := _meals_per_unit(world, option)
			var max_unit := per_meal * each
			for shop in Shops.sellers(world, settlement, option):
				if shop != h and Shops.for_sale(world, shop, option, settlement) > 0 \
						and Shops.unit_price(world, shop, head, option) <= max_unit:
					return {"item": option, "qty": ceili(meals / each), "max": max_unit}
	return {}


## Adds food to the shopping list, to an entry for the same food if there is one (one purchase
## marks every entry for its item done).
static func _add_food(shopping: Array, entry: Dictionary) -> void:
	for other: Dictionary in shopping:
		if other["item"] == entry["item"] and not other.get("comfort", false):
			other["qty"] = int(other["qty"]) + int(entry["qty"])
			other["max"] = maxf(float(other["max"]), float(entry["max"]))
			other["urgency"] = maxf(float(other.get("urgency", 0.0)), float(entry["urgency"]))
			return
	shopping.append(entry)


## Meals in one base unit of a food (a loaf: 1; a gram of smoked venison: 0.002).
static func _meals_per_unit(world: WorldState, item_id: String) -> float:
	var d := world.content.item(item_id)
	return d.meals / d.units_per_display_unit()


## Whether a trip to the settlement's board would go for the item at this bid: the household
## knows it's sold there at a price within the bid (x1.1 for the walk).
static func _trip_buys(world: WorldState, h: Household, settlement: String, item_id: String, bid: float) -> bool:
	var known := world.market.known_price(h, settlement, item_id)
	return known > 0.0 and known * TRIP_MARKUP <= bid \
		and world.market.known_offered(h, settlement, item_id, world.clock.day_index())


## Replaces the household's orders on its own board with today's plan.
static func post_orders(world: WorldState, h: Household) -> void:
	var market := world.market
	if not market.has_board(h.settlement) or not h.plan.has("orders"):
		return
	var key := h.owner_key()
	market.cancel(h.settlement, key)
	for o in h.plan["orders"]["buy"]:
		market.post(world, h.settlement, "bid", key, o["item"], int(o["qty"]), float(o["price"]))
	for o in h.plan["orders"]["sell"]:
		market.post(world, h.settlement, "ask", key, o["item"], int(o["qty"]), float(o["price"]), str(o["place"]))
	for o in h.plan["orders"].get("sell_away", []):  # from its woodpile on the other board (D45)
		market.cancel(str(o["settlement"]), key, str(o["item"]), "ask")
		market.post(world, str(o["settlement"]), "ask", key, o["item"], int(o["qty"]), float(o["price"]), str(o["place"]))


## After the morning's matching: food or fuel still wanted urgently is sought at the
## other settlement's board, if the household knows it sells it there at a price
## within its bid (x1.1 for the walk). In summer and autumn, so is firewood toward winter's
## stock at any urgency (D57): a town household lays in its winter fuel at the hamlet when it's
## cheaper there with the walk.
static func plan_trip(world: WorldState, h: Household) -> void:
	var plan := h.plan
	if not plan.has("orders"):
		return
	var market := world.market
	var key := h.owner_key()
	var to := ""
	var buys := []
	for o in plan["orders"]["buy"]:
		var item_id := str(o["item"])
		if not TRIP_GOODS.has(item_id):
			continue
		var u := float(plan["fuel"]["urgency"]) if item_id == "firewood" else float(plan["food"]["urgency"])
		var open := market.open_qty(h.settlement, key, item_id, "bid")
		var for_winter := item_id == "firewood" and winter_stock(world, 1.0) > 0.0  # D57
		if (u < TRIP_URGENCY and not for_winter) or open <= 0 or Shops.stock_in(world, h.settlement, item_id) > 0:
			continue  # not urgent, bought already, or a shop at home has some to try first
		for settlement in market.settlements():
			if settlement == h.settlement or (to != "" and settlement != to):
				continue
			if not _trip_buys(world, h, str(settlement), item_id, float(o["price"])):
				continue
			to = settlement
			buys.append({"item": item_id, "qty": open, "price": o["price"], "urgency": u})
			break
	if not buys.is_empty():
		plan["trip"] = {"to": to, "buy": buys, "done": false}


static func plan_household(world: WorldState, h: Household) -> Dictionary:
	var day := world.clock.day_index()
	var key := h.owner_key()
	var members := 0
	for pawn_id in h.member_ids:
		if (world.people[pawn_id] as Pawn).alive:
			members += 1
	var plan := {"day": day, "members": members}
	if members == 0:
		return plan
	# Yesterday's shopping found no ready food anywhere (planned again today for a loan: today's note).
	var before: Dictionary = h.plan
	plan["no_ready_food_seen"] = bool(before.get("no_ready_food_seen", false)) if int(before.get("day", -1)) == day \
		else bool(before.get("no_ready_food", false))
	var farm := not h.field_tiles.is_empty()
	var incoming := world.market.incoming(key)

	# Seed and food.
	var seed_g := seed_reserve(world, h)
	plan["seed"] = {"reserve_g": seed_g}
	var horizon := maxi(next_harvest_day(world, h) - day, 1) if farm else BUYER_FOOD_DAYS
	var daily_meals := members * MEALS_PER_DAY
	var need := daily_meals * horizon
	var have := food_meals(world, h, seed_g) + meals_in_goods(world, incoming)
	var ratio := have / need
	var ration := "normal"
	if ratio < MINIMAL_RATION_BELOW:
		ration = "minimal"
	elif ratio < REDUCED_RATION_BELOW:
		ration = "reduced"
	var food_days := have / daily_meals
	plan["food"] = {"horizon_days": horizon, "need_meals": need * FOOD_MARGIN, "have_meals": have, "days": food_days,
		"urgency": urgency(food_days), "ration": ration}

	# Fuel.
	var hearths := 0
	var fuel_have := float(h.stores.count("firewood", key) + int(incoming.get("firewood", 0)))
	if h.role == "woodward":
		fuel_have += woodward_wood(world, h)
	var per_unit := world.content.workstation("hearth").fuel_hours_per_unit
	for s in world.stations_of("hearth"):
		if s.household_id == h.id:
			hearths += 1
			fuel_have += s.fuel_hours / per_unit
	var winter := world.clock.season() == SimClock.Season.WINTER
	var daily_fuel := hearths * StationSystem.HEARTH_HOURS_PER_DAY / per_unit * (2.0 if winter else 1.0)
	var fuel_days := fuel_have / daily_fuel if daily_fuel > 0.0 else INF
	var to_winter_end := _fuel_until_end_of_winter(world, hearths * StationSystem.HEARTH_HOURS_PER_DAY / per_unit) * FUEL_MARGIN
	plan["fuel"] = {"daily": daily_fuel, "have": fuel_have, "days": fuel_days, "need_to_end_of_winter": to_winter_end,
		"urgency": urgency(fuel_days), "ration": daily_fuel > 0.0 and fuel_days < FUEL_RATION_DAYS}

	# Tools: one worn past TOOL_REPLACE_BELOW is mended, or replaced unless the household has a
	# good one of the kind besides (a pot bought before the old one breaks).
	var tools := []
	var best := {}
	for inv in _household_inventories(world, h):
		for stack in inv.stacks:
			if stack.max_durability > 0 and stack.owner == key and world.content.item(stack.item_id).category == ItemDef.Category.TOOL:
				var left := float(stack.durability) / world.content.item(stack.item_id).max_durability
				best[stack.item_id] = maxf(float(best.get(stack.item_id, 0.0)), left)
				tools.append({"item": stack.item_id, "stack": stack.id, "left": left, "repairable": Services.repairable(world, stack),
					"top": float(stack.max_durability) / world.content.item(stack.item_id).max_durability})
	for tool: Dictionary in tools:
		tool["replace"] = float(tool["left"]) < TOOL_REPLACE_BELOW
		tool["spare"] = float(best[tool["item"]]) >= TOOL_REPLACE_BELOW
	plan["tools"] = tools
	plan["pot"] = best.has("pot") or not world.pots_needed  # it can cook pottage (D40)
	# A tool worn to nothing is as good as none (step 15c): the woodward's axe worn out at home,
	# with no smith able to mend it (no charcoal), was never replaced, and his firewood stopped.
	var kit_had := {}
	for item_id: String in best:
		if float(best[item_id]) > 0.0:
			kit_had[item_id] = best[item_id]
	for order: Dictionary in world.services.orders_of(key):
		kit_had[str(order["item"])] = 1.0  # at the smith's for repair: still the household's
	plan["missing"] = missing_kit(world, h, kit_had)

	# Coin: dues, savings, spare. Coin lent to it and waiting at the lender's counts (Credit).
	var coin := Credit.to_collect_f(world, h)
	for inv in _household_inventories(world, h):
		coin += inv.count("coin", key)
	var dues := []
	var dues_year := 0
	for due in h.dues:
		var due_day := _next_day_of_year(day, int(due["due_day_of_year"]))
		dues.append({"what": due["what"], "amount_f": due["amount_f"], "in_days": due_day - day})
		dues_year += int(due["amount_f"])
	plan["owed"] = Obligations.owed(world, h)
	var yearly := float(dues_year)
	if not farm and h.role != "baker":
		yearly += members * MEALS_PER_DAY * SimClock.DAYS_PER_YEAR * world.price_of("bread", h.settlement)
	if h.role != "woodward":
		yearly += hearths * StationSystem.HEARTH_HOURS_PER_DAY / per_unit * 20.0 * world.price_of("firewood", h.settlement)  # 16 days, winter counted double
	var savings := yearly * SAVINGS_YEAR_SHARE * _head_multiplier(world, h, "savings_mult")
	var wants_above := savings
	if world.wants:  # §C3's savings target (D30)
		var food_f := SAVINGS_FOOD_DAYS * members * Labour.day_food_f(world, h) * _head_multiplier(world, h, "savings_mult")
		var aside := float(Credit.owed_f(world, h))
		for due: Dictionary in dues:
			if int(due["in_days"]) > 0 and int(due["in_days"]) <= DUES_AHEAD_DAYS:  # on its day it's owed (plan["owed"])
				aside += int(due["amount_f"])
		savings = food_f + aside
		wants_above = food_f * WANTS_ABOVE + aside
	var committed := world.market.committed_coin(key)
	plan["coin"] = {"have": coin, "committed": committed, "dues": dues, "savings_target": savings,
		"wants_above": wants_above, "spare": maxf(coin - committed - savings, 0.0)}

	# What the trade makes for sale: its own use plus the demand it has seen.
	var targets := {}
	var space: Dictionary = STOCK_SPACE.get(h.role, {})
	for item_id in space:
		if profitable(world, world.content.recipe(MADE_BY[item_id]), h.settlement, h):
			targets[item_id] = own_use(plan, item_id) + _sale_target(world, h, item_id, int(space[item_id]))
	plan["targets"] = targets

	# Agenda.
	var agenda := []
	if farm:
		_farm_agenda(world, h, agenda)
	for item_id in targets:
		var stock := trade_stock(world, h, item_id)
		var target: int = targets[item_id]
		if stock < target and _has_makings(world, h, item_id):
			agenda.append({"task": "make", "item": item_id, "priority": float(target - stock) / target})
	var fuel_u: float = plan["fuel"]["urgency"]
	if fuel_u > 0.0:
		agenda.append({"task": "gather", "item": "firewood", "priority": fuel_u})
	if h.role == "hunter":
		_hunt_agenda(world, h, plan, agenda)
	plan["agenda"] = agenda

	plan["ship"] = Woodpiles.to_ship(world, h, plan)  # firewood for the town's woodpile (D45)
	plan["long_days"] = long_days(world, h)  # the woodward's (D47)
	plan["orders"] = _orders(world, h, plan, seed_g, need)
	if world.wants:
		_tools_wanted(world, h, plan)
	plan["credit"] = Credit.plan(world, h, plan)
	plan["alms"] = alms_wanted(world, h, plan)
	return plan


## Wants (§C3, D30) and the coin tools take. First the needs (below TOOL_REPLACE_BELOW): a mend
## while the smith has room (D55), or a new tool when one is past mending with no good one
## besides; their cost is kept back from the wants. Then, once its savings are met, each kind of
## tool worn below TOOL_WANTED_BELOW (with none of the kind at least that good) is seen to, the
## most worn first: a mend if one of the kind can be mended and the smith has room (D53); else,
## if none of the kind is worth mending, a new one, the old ones kept and worn out first. A mend
## that would leave the tool's maximum below MEND_LEAVES of a new one's is left for the need, at
## 20% (it would win a few uses). A worn-out tool kept as a spare blocks nothing. Each is done
## only while the coin left after its bids, beyond its savings target, the dues it owes and the
## needs, covers the fee or the counter price. All this is kept from the wants ("tools_f"), and
## from what it lends and pays in wages.
const MEND_LEAVES := 0.5


static func _tools_wanted(world: WorldState, h: Household, plan: Dictionary) -> void:
	var spare := float(plan["orders"]["left_f"]) - float(plan["coin"]["savings_target"])
	for due: Dictionary in plan.get("owed", []):
		spare -= int(due["amount_f"])
	var smith := Services.any_repairer(world, h.settlement)
	var room := Services.repair_room(world, smith) if smith != null else 0
	var tools: Array = plan["tools"]
	var worn := tools.duplicate()
	worn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["left"]) < float(b["left"]) or (float(a["left"]) == float(b["left"]) and int(a["stack"]) < int(b["stack"])))
	var best := {}
	var spent := 0.0
	var needed := {}
	for tool: Dictionary in worn:
		var item_id := str(tool["item"])
		best[item_id] = maxf(float(best.get(item_id, 0.0)), float(tool["left"]))
		if not bool(tool["replace"]):
			continue
		if bool(tool["repairable"]):
			if room > 0:
				room -= 1
				spent += Services.REPAIR_FEE_F
				tool["fee_kept"] = true
				needed[item_id] = true
		elif not bool(tool.get("spare", false)):
			spent += _counter_price(world, h, item_id)
			needed[item_id] = true
	var kinds: Array[String] = []
	var mend := {}
	var buy := {}
	var wait := {}
	for tool: Dictionary in worn:
		var item_id := str(tool["item"])
		if needed.has(item_id) or bool(tool["replace"]) or float(tool["left"]) >= TOOL_WANTED_BELOW \
				or float(best[item_id]) >= TOOL_WANTED_BELOW:
			continue  # needed already, worn out and kept as a spare, not worn enough, or a good one besides
		if not kinds.has(item_id):
			kinds.append(item_id)
		if bool(tool["repairable"]):
			if float(tool["top"]) * (1.0 - JobSystem.REPAIR_MAX_LOSS) >= MEND_LEAVES:
				if not mend.has(item_id):
					mend[item_id] = tool
			else:
				wait[item_id] = true  # its last mend waits for the need
		elif not buy.has(item_id):
			buy[item_id] = tool
	for item_id in kinds:
		var pick: Dictionary = mend.get(item_id, {})
		if pick.is_empty() and not wait.has(item_id):
			pick = buy.get(item_id, {})
		if pick.is_empty():
			continue
		var mending := bool(pick["repairable"])
		if mending and room <= 0:
			continue  # a want waits for a smith who could mend it now
		var cost := float(Services.REPAIR_FEE_F) if mending else _counter_price(world, h, item_id)
		if spent + cost > spare:
			continue
		pick["replace"] = true
		pick["spare"] = false
		pick["wanted"] = true
		if mending:
			pick["fee_kept"] = true
			room -= 1
		spent += cost
	plan["coin"]["tools_f"] = spent


## What a household will pay at a counter for a worn tool (as plan_shopping bids it).
static func _counter_price(world: WorldState, h: Household, item_id: String) -> float:
	return world.price_of(item_id, h.settlement) * Shops.RETAIL_MARKUP * 1.2


## Tools other households have planned today to take to a smith (plan["repairs"]), not yet at his
## forge. At dawn the households planned before this one have theirs; the rest have none yet.
static func repairs_planned(world: WorldState, smith: Household, except: Household = null) -> int:
	var at_forge := {}
	for order: Dictionary in world.services.waiting_for(smith.id):
		at_forge[int(order["stack"])] = true
	var n := 0
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var other: Household = world.households[household_id]
		if other == except or other.plan.get("repairs", []).is_empty() or Services.any_repairer(world, other.settlement) != smith:
			continue
		for stack_id in other.plan["repairs"]:
			if not at_forge.has(int(stack_id)):
				n += 1
	return n


## The tools a household can't do without: a cooking pot (D39), and its trade's (a farm's
## sickle and flail, the woodward's axe). One it has none of (burned, broken, lost) is bought
## first: kept aside for, borrowed for, and for a farm paid in grain (_orders). Seed 3: a fire took
## the hamlet farm's only flail on day 4, and its whole harvest spoiled unthreshed.
const KIT := {"": ["pot"], "farmer": ["sickle", "flail"], "woodward": ["axe"]}


static func missing_kit(world: WorldState, h: Household, have: Dictionary) -> Array:
	var out := []
	for item_id: String in (KIT[""] as Array) + (KIT.get(h.role, []) as Array):
		if item_id == "pot" and not world.pots_needed:
			continue  # pots aren't needed until the balance pass (D40)
		if not have.has(item_id):
			out.append(item_id)
	return out


## Whether the household wants a pot (D39): it has none, or its pot is worn below
## TOOL_REPLACE_BELOW with no good one besides.
static func pot_wanted(plan: Dictionary) -> bool:
	if not bool(plan.get("pot", true)):
		return true
	for tool: Dictionary in plan.get("tools", []):
		if tool["item"] == "pot" and bool(tool["replace"]) and not bool(tool.get("spare", false)):
			return true
	return false


static func _has_item(world: WorldState, h: Household, item_id: String) -> bool:
	for inv in _household_inventories(world, h):
		if inv.count(item_id, h.owner_key()) > 0:
			return true
	return false


## What a household will pay at a counter for a tool it can't do without (the shopping's most).
static func kit_budget(world: WorldState, h: Household, item_id: String) -> float:
	return world.price_of(item_id, h.settlement) * Shops.RETAIL_MARKUP * 1.5


static func pot_budget(world: WorldState, h: Household) -> float:
	return kit_budget(world, h, "pot")


## The smith's pots made and in the making (D39): its pots, wet and dried pots, and those drying
## on its shelf or in its kiln.
static func pots_in_hand(world: WorldState, h: Household) -> int:
	return trade_stock(world, h, "pot") + trade_stock(world, h, "raw_pot") + trade_stock(world, h, "dry_pot") \
		+ in_batches(world, h, "dry_pots", "dry_pot") + in_batches(world, h, "fire_pots", "pot")


## What the household's batches of a recipe (on its stations) will give of an item.
static func in_batches(world: WorldState, h: Household, recipe_id: String, item_id: String) -> int:
	var n := 0
	for station_id in world.stations:
		var s: Station = world.stations[station_id]
		if s.household_id == h.id and str(s.batch.get("recipe", "")) == recipe_id:
			n += int(world.content.recipe(recipe_id).outputs.get(item_id, 0)) * int(s.batch.get("loads", 1))
	return n


## Goods a trade makes only from what it has bought or grown, and what it makes them from: the
## task of making them is on its agenda only while some of that is at hand (D38). A farm without
## retted flax has no fibre to scutch, so it isn't kept from hiring out its people (Labour) all year.
const MAKINGS := {"flax_fibre": ["retted_flax"], "tunic": ["linen", "linen_yarn", "flax_fibre"],
	"hood": ["linen", "linen_yarn", "flax_fibre"], "linen_strips": ["linen", "linen_yarn", "flax_fibre"],
	"shoes": ["leather"], "pack": ["leather"]}


static func _has_makings(world: WorldState, h: Household, item_id: String) -> bool:
	if not MAKINGS.has(item_id):
		return true
	for input_id: String in MAKINGS[item_id]:
		if trade_stock(world, h, input_id) > 0:
			return true
	return false


## The woodward's firewood beyond its home (D36): what's at its chopping block, and its logs
## there as the firewood they split into while it has an axe to split them with. Its home
## counts as everyone's does.
static func woodward_wood(world: WorldState, h: Household) -> float:
	var key := h.owner_key()
	var wood := 0.0
	var has_axe := false
	for inv in _household_inventories(world, h):
		if inv.count("axe", key) > 0:
			has_axe = true
	for s in world.stations_of("chopping_block"):
		if s.household_id != h.id:
			continue
		wood += s.pile.count("firewood", key)
		if has_axe:
			wood += s.pile.count("log", key) * int(world.content.recipe("split_firewood").outputs.get("firewood", 0))
	return wood


## The hunter (GDD §31): he hunts while the lord's herd is above HUNT_ABOVE and his venison
## (smoked, salted and raw, and any carcass waiting at his block) is below its target: his
## own table, and what he keeps for sale while selling it pays.
static func _hunt_agenda(world: WorldState, h: Household, plan: Dictionary, agenda: Array) -> void:
	var herd := world.herd("deer").size()
	var target := int(plan["targets"].get("venison_smoked", own_use(plan, "venison_smoked")))
	var venison := venison_held(world, h)
	plan["hunt"] = {"herd": herd, "venison_g": venison, "target_g": target}
	if herd > HUNT_ABOVE and venison < target:
		agenda.append({"task": "hunt", "priority": float(target - venison) / target})


## The hunter's venison, in grams: smoked, salted and raw at home and on his stations, in
## the smokehouse, and in any carcass at his block or lying where it fell.
static func venison_held(world: WorldState, h: Household) -> int:
	var key := h.owner_key()
	var total := trade_stock(world, h, "venison_smoked") + trade_stock(world, h, "venison_salted") \
		+ trade_stock(world, h, "venison_raw") + trade_stock(world, h, "deer_carcass") * CARCASS_VENISON_G
	for s in world.stations_of("smokehouse"):
		if s.household_id == h.id and not s.batch.is_empty():
			var r := world.content.recipe(str(s.batch["recipe"]))
			total += int(r.outputs.get("venison_smoked", 0)) * int(s.batch.get("loads", 1))
	for tile: Vector2i in world.ground:
		total += (world.ground[tile] as Inventory).count("deer_carcass", key) * CARCASS_VENISON_G
	for pawn_id in h.member_ids:
		total += (world.people[pawn_id] as Pawn).inventory.count("deer_carcass", key) * CARCASS_VENISON_G
	return total


## Alms (GDD §33): a household with less than a day's food it can eat or cook now (eatable_meals,
## its seed corn counted; not flour or dough), and
## too little coin to buy a day's grain (or a lot of it, the least the board sells) asks the lord's officer (the reeve, or the steward at the
## manor) and is given a day's grain from the lord's barn in its settlement: 1 kg a member.
## Not the lord's own household or his officers. Returns the grams to ask for (0: none).
static func alms_wanted(world: WorldState, h: Household, plan: Dictionary, free_coin: float = NAN) -> int:
	if h.role in ["manor", "reeve"]:
		return 0
	if is_nan(free_coin):
		free_coin = float(plan["coin"]["have"]) - float(plan["coin"]["committed"])
	var members := int(plan["members"])
	var day_meals := members * MEALS_PER_DAY
	if eatable_meals(world, h) >= day_meals:
		return 0  # food at hand (what's bought but not yet home may never come)
	var day_grain_g := ceili(day_meals / GRAIN_MEALS_PER_KG) * 1000
	var smallest_buy := maxi(day_grain_g, world.content.item("grain").bulk_lot)  # grain comes by the lot
	if free_coin >= world.price_of("grain", h.settlement) * smallest_buy:
		return 0
	var barn := settlement_barn(world, h.settlement)
	var officer := Obligations.officer_of(world, h.settlement)
	if barn == null or officer == null or not Services.is_going(world, officer):
		return 0
	return mini(day_grain_g, barn.pile.count("grain", Ownership.faction(h.faction_id)))


## The alms the household can ask for now (grams of grain; 0 once given today): what its plan
## asked for at dawn, or, if it has run short since, what it would ask for now. Alms come before
## theft (GDD §10), so they're not left until the next dawn.
static func alms_due(world: WorldState, h: Household) -> int:
	if h.plan.is_empty() or h.plan.get("alms_given", false):
		return 0
	var planned := int(h.plan.get("alms", 0))
	if planned > 0:
		return planned
	return alms_wanted(world, h, h.plan, float(world.market.free_coin(world, h.owner_key())))  # with lent coin


## How urgent a shortage is, from the days of supply left: 0 at 4 or more days, 1 at none.
static func urgency(days: float) -> float:
	return clampf(1.0 - days / URGENCY_DAYS, 0.0, 1.0)


## Grain a farm household keeps for sowing: all its tiles' worth while nothing grows,
## the still-unsown tiles' worth during sowing, and nothing once the seed is in the ground.
static func seed_reserve(world: WorldState, h: Household) -> int:
	if h.field_tiles.is_empty():
		return 0
	var per_tile := world.content.plant("wheat").seed_per_tile
	var growing := 0
	for tile in h.field_tiles:
		if world.crops.has(tile):
			growing += 1
	if growing == 0:
		return h.field_tiles.size() * per_tile
	if world.clock.season() == SimClock.Season.SPRING:
		return (h.field_tiles.size() - growing) * per_tile
	return 0


## The day the household's food has to last until: when its growing wheat is all ripe,
## or, with nothing growing, this year's harvest (if it can still sow) or next year's.
static func next_harvest_day(world: WorldState, h: Household) -> int:
	var day := world.clock.day_index()
	var grow := int(world.content.plant("wheat").grow_days)
	var last := -1
	for tile in h.field_tiles:
		if world.crops.has(tile):
			last = maxi(last, int(world.crops[tile]["sown_day"]) + grow)
	if last >= 0:
		return last
	if world.clock.season() == SimClock.Season.SPRING:
		return day + grow + 1
	var next_year := (day / SimClock.DAYS_PER_YEAR + 1) * SimClock.DAYS_PER_YEAR
	return next_year + grow + 1


## Meals the household could eat now, or cook at its hearth: ready food, grain (with its seed)
## as pottage, raw meat roasted; not flour or dough, which need the oven and its firewood.
## For alms. Includes its grain in the barns.
static func eatable_meals(world: WorldState, h: Household) -> float:
	var key := h.owner_key()
	var meals := 0.0
	var grain := 0
	for inv in _household_inventories(world, h):
		for item_id in READY_FOOD:
			meals += world.content.item(item_id).meals_in(inv.count(item_id, key))
		grain += inv.count("grain", key)
		meals += inv.count("venison_raw", key) / 1000.0 * RAW_MEAT_MEALS_PER_KG
	for s in world.stations_of("barn"):
		grain += s.pile.count("grain", key)
	return meals + grain / 1000.0 * grain_meals_per_kg(world, h)


## Meals a kilo of grain gives the household: as pottage, or as gruel at half that while it has
## no pot and pots are needed (D51).
static func grain_meals_per_kg(world: WorldState, h: Household) -> float:
	if world.pots_needed and not _has_item(world, h, "pot"):
		return GRUEL_MEALS_PER_KG
	return GRAIN_MEALS_PER_KG


## Meals the household could make from what it owns: ready food, grain (less seed)
## as pottage, flour as bread, dough, raw meat roasted. Includes its grain in the barns.
static func food_meals(world: WorldState, h: Household, seed_g: int) -> float:
	var key := h.owner_key()
	var meals := 0.0
	var grain := 0
	for inv in _household_inventories(world, h):
		for item_id in READY_FOOD:
			meals += world.content.item(item_id).meals_in(inv.count(item_id, key))
		grain += inv.count("grain", key)
		meals += inv.count("flour", key) / 1000.0 * FLOUR_MEALS_PER_KG
		meals += inv.count("dough", key) * 2.0
		meals += inv.count("venison_raw", key) / 1000.0 * RAW_MEAT_MEALS_PER_KG
	for s in world.stations_of("barn"):
		grain += s.pile.count("grain", key)
	meals += maxi(grain - seed_g, 0) / 1000.0 * grain_meals_per_kg(world, h)
	return meals


## How much of a good the trade has on hand: at home and on its own stations' piles.
static func trade_stock(world: WorldState, h: Household, item_id: String) -> int:
	var key := h.owner_key()
	var total := h.stores.count(item_id, key)
	for station_id in world.stations:
		var s: Station = world.stations[station_id]
		if s.household_id == h.id:
			total += s.pile.count(item_id, key)
	return total


## Making it pays when its outputs are worth more than its inputs at known prices
## (a settlement's board, or base prices). For a household, inputs it makes itself are
## costed through their own recipes (a baker's dough from flour from grain).
static func profitable(world: WorldState, r: RecipeDef, settlement: String = "", h: Household = null) -> bool:
	if r == null:
		return false
	var value := 0.0
	for item_id in r.outputs:
		value += world.price_of(item_id, settlement) * r.outputs[item_id]
	for item_id in r.inputs:
		var unit := unit_cost(world, h, item_id) if h != null else world.price_of(item_id, settlement)
		value -= unit * r.inputs[item_id]
	return value > 0.0


## Prices follow sales (GDD §34): a trade that has sold none of a good it sells on the boards for
## UNSOLD_DAYS days, has some for sale and had no ask for it standing on its board, marks it
## down: the board's reference price drops as an unsold ask's would (a quarter a day for goods
## that spoil, a tenth otherwise), never below the trade's cost or the board's floor (0.25x
## base; grain 0.6x, the lord's assize, D44). Its counter
## price, 1.25x the reference, follows. A household with nobody left alive marks nothing down.
const UNSOLD_DAYS := 2


static func mark_down_unsold(world: WorldState, h: Household) -> void:
	var day := world.clock.day_index()
	if day < UNSOLD_DAYS or not world.market.has_board(h.settlement) or not h.plan.has("fuel") \
			or not Services.is_going(world, h):
		return
	var key := h.owner_key()
	for item_id in STOCK_SPACE.get(h.role, {}):
		var d := world.content.item(item_id)
		if d.bulk_lot <= 0 or not Shops.sells(h, item_id) or h.sold_since(item_id, day - UNSOLD_DAYS) > 0:
			continue
		if h.stores.count(item_id, key) - own_use(h.plan, item_id) <= 0:
			continue  # nothing for sale
		if world.market.unsold_ask(h.settlement, key, item_id) > 0.0:
			continue  # its ask was on the board: the ask's own markdown does it
		var mult := UNSOLD_PERISHABLE_ASK_MULT if d.spoil_hours > 0.0 else UNSOLD_ASK_MULT
		var ref: Dictionary = world.market.boards[h.settlement]["reference"]
		var lowest := maxf(cost_floor(world, h, item_id), world.market.price_floor(item_id))
		var now := world.price_of(item_id, h.settlement)
		if now > lowest:
			ref[item_id] = maxf(now * mult, lowest)


## The goods each trade makes itself, and the recipe that makes each one (for costing).
## What it doesn't make (grain, logs, iron, water) is costed at its board's price.
const IN_HOUSE := {
	"baker": ["bread", "dough", "flour"],
	"woodward": ["firewood", "plank", "charcoal", "arrow", "quarterstaff", "club", "flail"],
	"smith": ["axe", "sickle", "knife", "pot", "dry_pot", "raw_pot"],
	"hunter": ["venison_smoked", "venison_salted"],
	"farmer": ["flax_fibre", "retted_flax"],
	"shop": ["tunic", "hood", "linen_strips", "linen", "linen_yarn"],
}
const RECIPE_FOR := {"bread": "bake_bread", "dough": "knead_dough", "flour": "mill_flour", "firewood": "split_firewood",
	"plank": "saw_planks", "charcoal": "burn_charcoal", "arrow": "make_arrows", "quarterstaff": "make_quarterstaff",
	"club": "make_clubs", "flail": "make_flail", "axe": "forge_axe", "sickle": "forge_sickle", "knife": "forge_knives",
	"venison_smoked": "smoke_venison", "venison_salted": "salt_venison", "flax_fibre": "scutch_flax",
	"retted_flax": "ret_flax", "tunic": "sew_tunic", "hood": "sew_hoods", "linen_strips": "cut_linen_strips",
	"linen": "weave_linen", "linen_yarn": "spin_yarn", "pot": "fire_pots", "dry_pot": "dry_pots", "raw_pot": "throw_pot"}
## Never selling below cost: a trade asks at least its cost plus this much for what it makes.
const COST_MARKUP := 1.1
## Sellers compete: what didn't sell yesterday is asked for this much of yesterday's ask.
const UNSOLD_ASK_MULT := 0.9
## Goods that spoil can't wait: unsold, they're asked for a quarter less each day.
const UNSOLD_PERISHABLE_ASK_MULT := 0.75


## What one base unit of a good costs the household to make: the inputs at the prices it
## knows on its board, through the steps it does itself. A good it doesn't make costs its price.
static func unit_cost(world: WorldState, h: Household, item_id: String, depth: int = 0) -> float:
	var price := world.price_of(item_id, h.settlement)
	if depth > 4 or not (IN_HOUSE.get(h.role, []) as Array).has(item_id) or not RECIPE_FOR.has(item_id):
		return price
	var r := world.content.recipe(RECIPE_FOR[item_id])
	if r == null or not r.outputs.has(item_id):
		return price
	var cost := 0.0
	for input_id in r.inputs:
		cost += r.inputs[input_id] * unit_cost(world, h, input_id, depth + 1)
	return cost / r.outputs[item_id]


## The least a trade asks for a good it makes (per base unit): its cost plus 10%. For the
## carter, what he resells: the other board's price plus his freight, plus 10%. 0 otherwise.
static func cost_floor(world: WorldState, h: Household, item_id: String) -> float:
	if h.role == "carter" and CarterTrade.GOODS.has(item_id):
		for settlement in world.market.settlements():
			if settlement != h.settlement:
				var freight := world.content.item(item_id).weight_kg(1) / Cart.FREIGHT_KG_PER_F
				return (world.price_of(item_id, settlement) + freight) * COST_MARKUP
	if not (IN_HOUSE.get(h.role, []) as Array).has(item_id):
		return 0.0
	return unit_cost(world, h, item_id) * COST_MARKUP


## What the household keeps of a good it makes for its own use.
static func own_use(plan: Dictionary, item_id: String) -> int:
	match item_id:
		"firewood":
			return ceili(float(plan["fuel"]["daily"]) * FUEL_BUY_DAYS)
		"bread":
			return ceili(int(plan["members"]) * MEALS_PER_DAY * BUYER_FOOD_DAYS)
		"venison_smoked":  # the hunter's own table: 2 days of meals, 2 meals to the kg
			return ceili(int(plan["members"]) * MEALS_PER_DAY * BUYER_FOOD_DAYS / VENISON_MEALS_PER_KG * 1000.0)
	return 0


## Stock to keep for sale (GDD §10: a trade keeps working while there are buyers or
## stock space): its full stock space while it has seen bids for the good on a board
## it knows in the last few days, otherwise a single lot. With no history yet, half.
## Goods that spoil: a lot with no history yet, and the space less what spoiled on the
## household in the last few days (at least a lot). Goods that keep only a few days (bread)
## are made to recent sales instead (sales_target).
static func _sale_target(world: WorldState, h: Household, item_id: String, space: int) -> int:
	if world.content.item(item_id).bulk_lot <= 0:
		return space  # sold only at the counter (tools): keep the shelf stocked
	var lot := maxi(world.content.item(item_id).bulk_lot, 1)
	var keeps := world.content.item(item_id).spoil_hours
	if keeps > 0.0 and keeps <= SOLD_TO_ORDER_HOURS:
		return sales_target(world, h, item_id, space, lot)
	var demand := -1.0
	for settlement in world.market.settlements():
		var seen: Dictionary = h.known_boards.get(settlement, {})
		if seen.is_empty():
			continue
		var d := world.market.demand_per_day(settlement, item_id, DEMAND_DAYS, int(seen["day"]))
		if d >= 0.0:
			demand = maxf(demand, 0.0) + d
	var perishable := world.content.item(item_id).spoil_hours > 0.0
	if demand < 0.0:
		# No history yet: about what it sold last year, or a lot of what doesn't keep.
		return mini(lot, space) if perishable else space / 2
	if demand <= 0.0:
		return mini(lot, space)
	if perishable:
		var spoiled := h.spoiled_since(item_id, world.clock.day_index() - DEMAND_DAYS)
		return mini(maxi(space - spoiled, lot), space)
	return space


## Stock for sale of a good that keeps only a few days (bread): SALES_STOCK_DAYS days of
## what the household sold in the last SALES_DAYS days (on the boards, at its counter and
## stall), at least a lot and at most its stock space. With no days behind it yet, a lot.
static func sales_target(world: WorldState, h: Household, item_id: String, space: int, lot: int) -> int:
	var day := world.clock.day_index()
	var days := mini(SALES_DAYS, day)
	if days <= 0:
		return mini(lot, space)
	var per_day := h.sold_since(item_id, day - days) / float(days)
	return clampi(ceili(per_day * SALES_STOCK_DAYS), mini(lot, space), space)


## Meals in a set of goods {item: qty}, cooked the usual way.
static func meals_in_goods(world: WorldState, goods: Dictionary) -> float:
	var meals := 0.0
	for item_id in goods:
		var qty := int(goods[item_id])
		if READY_FOOD.has(item_id):
			meals += world.content.item(item_id).meals_in(qty)
		elif item_id == "grain":
			meals += qty / 1000.0 * GRAIN_MEALS_PER_KG
		elif item_id == "flour":
			meals += qty / 1000.0 * FLOUR_MEALS_PER_KG
		elif item_id == "venison_raw":
			meals += qty / 1000.0 * RAW_MEAT_MEALS_PER_KG
	return meals


## The household's stores and what its members carry.
static func _household_inventories(world: WorldState, h: Household) -> Array[Inventory]:
	var out: Array[Inventory] = [h.stores]
	for pawn_id in h.member_ids:
		out.append((world.people[pawn_id] as Pawn).inventory)
	return out


static func _head_multiplier(world: WorldState, h: Household, key: String) -> float:
	if h.member_ids.is_empty():
		return 1.0
	return (world.people[h.member_ids[0]] as Pawn).trait_multiplier(world.content, key)


static func _next_day_of_year(day: int, day_of_year: int) -> int:
	var year_start := (day / SimClock.DAYS_PER_YEAR) * SimClock.DAYS_PER_YEAR
	var due := year_start + day_of_year - 1
	return due if due >= day else due + SimClock.DAYS_PER_YEAR


## The woodward's long days (D47): from summer to the end of autumn, while firewood is dearer than
## its base price on either board (as his household knows them) and his stock (with what's at his
## woodpiles) is below his stock space, his household works LONG_DAY_HOURS longer (to 19:00).
const LONG_DAY_HOURS := 2.0


static func long_days(world: WorldState, h: Household) -> bool:
	if h.role != "woodward":
		return false
	var season := world.clock.season()
	if season != SimClock.Season.SUMMER and season != SimClock.Season.AUTUMN:
		return false
	if trade_stock(world, h, "firewood") >= int(STOCK_SPACE["woodward"]["firewood"]):
		return false
	var base := world.content.item("firewood").base_price_per_unit()
	for settlement in world.market.settlements():
		if world.market.known_price(h, str(settlement), "firewood") > base + 0.000001:
			return true
	return false


## Winter's fuel (GDD §33, D46), laid in over summer and autumn so it's all in stock by winter's
## start: on the nth of those WINTER_STOCK_DAYS days, n of them in shares of what winter's hearths
## burn (twice the daily need, every winter day). 0 in winter and spring. Spread over the 8 days,
## summer's spare firewood goes into it, and autumn's buying isn't all at once.
const WINTER_STOCK_DAYS := 2 * SimClock.DAYS_PER_SEASON


static func winter_stock(world: WorldState, daily: float) -> float:
	var season := world.clock.season()
	if season != SimClock.Season.SUMMER and season != SimClock.Season.AUTUMN:
		return 0.0
	var n := world.clock.day_of_season() + (SimClock.DAYS_PER_SEASON if season == SimClock.Season.AUTUMN else 0)
	var winter_burn := daily * 2.0 * SimClock.DAYS_PER_SEASON
	return winter_burn * float(n) / WINTER_STOCK_DAYS


## The planner's check (GDD §42): has each household kept its seed and got its winter's fuel in
## stock? Meant for the start of winter. One row per household with anyone alive, in id order:
## {"name", "role", "settlement", "seed_g" (grain it owns), "seed_need_g", "fuel" (firewood in its
## stores, bought and waiting to be fetched, and burning in its hearths; as the plan counts it),
## "fuel_need" (its hearths' burning to the end of winter, without the planner's 10% margin)}.
static func winter_readiness(world: WorldState) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var per_unit := world.content.workstation("hearth").fuel_hours_per_unit
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		var living := false
		for pawn_id in h.member_ids:
			living = living or (world.people[pawn_id] as Pawn).alive
		if not living:
			continue
		var key := h.owner_key()
		var grain := 0
		for inv in _household_inventories(world, h):
			grain += inv.count("grain", key)
		for barn in world.stations_of("barn"):
			grain += barn.pile.count("grain", key)
		var hearths := 0
		var fuel := float(h.stores.count("firewood", key) + int(world.market.incoming(key).get("firewood", 0)))
		for hearth in world.stations_of("hearth"):
			if hearth.household_id == h.id:
				hearths += 1
				fuel += hearth.fuel_hours / per_unit
		rows.append({"name": h.name, "role": h.role, "settlement": h.settlement, "seed_g": grain,
			"seed_need_g": seed_reserve(world, h), "fuel": fuel,
			"fuel_need": _fuel_until_end_of_winter(world, hearths * StationSystem.HEARTH_HOURS_PER_DAY / per_unit)})
	return rows


## One line for winter_readiness(): how many kept their seed and have their fuel, and who's short.
static func winter_readiness_text(rows: Array[Dictionary]) -> String:
	var farms := 0
	var seeded := 0
	var fueled := 0
	var short := PackedStringArray()
	for row in rows:
		if int(row["seed_need_g"]) > 0:
			farms += 1
			if int(row["seed_g"]) >= int(row["seed_need_g"]):
				seeded += 1
			else:
				short.append("%s seed %.0f of %.0f kg" % [row["name"], int(row["seed_g"]) / 1000.0, int(row["seed_need_g"]) / 1000.0])
		if float(row["fuel"]) >= float(row["fuel_need"]):
			fueled += 1
		else:
			short.append("%s fuel %.0f of %.0f" % [row["name"], row["fuel"], row["fuel_need"]])
	return "seed kept %d of %d farms, winter fuel in %d of %d households%s" % [seeded, farms, fueled, rows.size(),
		("; short: " + ", ".join(short)) if not short.is_empty() else ""]


## Hearth fuel from today to the end of the year (the end of winter), winter days double.
static func _fuel_until_end_of_winter(world: WorldState, per_day: float) -> float:
	var day := world.clock.day_index()
	var year_end := (day / SimClock.DAYS_PER_YEAR + 1) * SimClock.DAYS_PER_YEAR
	var total := 0.0
	for d in range(day, year_end):
		var season := (d % SimClock.DAYS_PER_YEAR) / SimClock.DAYS_PER_SEASON
		total += per_day * (2.0 if season == SimClock.Season.WINTER else 1.0)
	return total


static func _farm_agenda(world: WorldState, h: Household, agenda: Array) -> void:
	var unsown := 0
	var ripe := 0
	for tile in h.field_tiles:
		if not world.crops.has(tile):
			unsown += 1
		elif world.is_ripe(world.crops[tile]):
			ripe += 1
	if world.clock.season() == SimClock.Season.SPRING and unsown > 0:
		var day_in_spring := world.clock.day_of_season()
		agenda.append({"task": "sow", "priority": clampf(float(unsown) / h.field_tiles.size() + (day_in_spring - 1) / 4.0, 0.0, 1.0)})
	if ripe > 0:
		agenda.append({"task": "harvest", "priority": 1.0})
	var sheaves := 0
	for s in world.stations_of("threshing_floor"):
		sheaves += s.pile.count("wheat_sheaf", h.owner_key())
	if sheaves > 0:
		agenda.append({"task": "thresh", "priority": 0.8})


## Orders for its board: bids for shortfalls (whole lots, at the reference price x
## (1 + 1.5 x urgency) up to 2.5x, within the coin it has free: a household that can't
## pay that for a lot bids what it can, down to 0.75x), asks for its surplus (whole lots
## from where the goods are, at 1.05x, or 0.9x for a large surplus, +15% if the head is
## Greedy), and tools to buy at a shop (step 5b). Food is bought as grain, the cheapest
## meal; as bread when there's no fuel to cook with. A household with food it can't
## cook (out of fuel, and little ready food) also bids for a day's bread.
static func _orders(world: WorldState, h: Household, plan: Dictionary, seed_g: int, need_meals: float) -> Dictionary:
	var key := h.owner_key()
	var buy := []
	var sell := []
	var purse := float(world.market.free_coin(world, key))  # with coin lent to it, waiting at the lender's
	# Coin short of what it needs (urgent food and fuel, its trade's inputs): what it would borrow.
	var short := 0.0
	# Tools it can't do without and has none of come first (KIT): a pot, else its grain can't be
	# cooked (D39); a farm's flail, else its harvest can't be threshed. Their price is kept aside;
	# what it can't pay is borrowed (Credit), and a farm offers grain for it too (below). A worn
	# tool is replaced at the counter when there's coin.
	var pot_short := 0.0
	var kit_cost := 0.0
	for item_id: String in plan.get("missing", []):
		kit_cost += kit_budget(world, h, item_id)
	if kit_cost > 0.0:
		pot_short = maxf(kit_cost - purse, 0.0)
		short += pot_short
		purse = maxf(purse - kit_cost, 0.0)
	var food: Dictionary = plan["food"]
	var fuel: Dictionary = plan["fuel"]
	var can_cook := not bool(fuel["ration"]) or h.role == "baker"  # without a pot, as gruel (D51)
	var short_meals: float = float(food["need_meals"]) - float(food["have_meals"])
	if short_meals > 0.0:
		var bid := minf(1.0 + 1.5 * float(food["urgency"]), MAX_BID)
		var bread_share := 0.0 if h.role == "baker" or not h.field_tiles.is_empty() else BREAD_SHARE
		var ready := ready_food(world, h, float(food["urgency"]))
		var ready_id := str(ready["item"])
		if not can_cook:
			bread_share = 1.0
		elif ready_meal_price(world, h, ready) - taste_extra(world, h, ready_id) > READY_FOOD_DEAR * pottage_meal_cost(world, h.settlement):
			bread_share = 0.0  # ready food too dear: cook grain instead
		elif bool(plan.get("no_ready_food_seen", false)) and float(food["urgency"]) >= TRIP_URGENCY:
			bread_share = 0.0  # no ready food to be had yesterday, in either settlement: grain for all of it
		var bread_meals := ceili(short_meals * bread_share)
		var grain_meals := short_meals - bread_meals
		var urgent := float(food["urgency"]) >= Credit.URGENT
		if bread_meals > 0:
			var qty := bread_meals if ready_id == "bread" else ceili(bread_meals / VENISON_MEALS_PER_KG) * 1000
			if urgent:
				short += _short(world, h, ready_id, qty, bid, purse, float(ready["price"]))
			purse = _bid(world, h, buy, ready_id, qty, bid, purse, float(ready["price"]))
		if grain_meals > 0.0:
			var grain_g := ceili(grain_meals / grain_meals_per_kg(world, h)) * 1000
			if urgent:
				short += _short(world, h, "grain", grain_g, bid, purse)
			purse = _bid(world, h, buy, "grain", grain_g, bid, purse)
	elif float(fuel["days"]) < 1.0 and h.role != "baker":  # no pot: it cooks gruel instead (D51)
		var ready := 0.0
		for item_id in READY_FOOD:
			ready += world.content.item(item_id).meals_in(h.stores.count(item_id, key))
		var day_meals := float(plan["members"]) * MEALS_PER_DAY
		if ready < day_meals:
			short += _short(world, h, "bread", ceili(day_meals - ready), MAX_BID * 0.8, purse)
			purse = _bid(world, h, buy, "bread", ceili(day_meals - ready), MAX_BID * 0.8, purse)
	if float(fuel["daily"]) > 0.0:
		var want := float(fuel["daily"]) * FUEL_BUY_DAYS + winter_stock(world, float(fuel["daily"]))
		want -= float(fuel["have"])
		if want > 0.0:
			var fuel_bid := minf(1.0 + 1.5 * float(fuel["urgency"]), MAX_BID)
			if float(fuel["urgency"]) >= Credit.URGENT:
				short += _short(world, h, "firewood", ceili(want), fuel_bid, purse)
			purse = _bid(world, h, buy, "firewood", ceili(want), fuel_bid, purse)
	var inputs := _trade_inputs(world, h, plan)
	for item_id in inputs:
		short += _short(world, h, item_id, int(inputs[item_id]), INPUT_BID, purse)
		purse = _bid(world, h, buy, item_id, int(inputs[item_id]), INPUT_BID, purse)
	# Surplus: farm grain above seed and food need x 1.1; a trade's goods above its own use.
	if not h.field_tiles.is_empty():
		var grain := 0
		for s in world.stations_of("barn"):
			grain += s.pile.count("grain", key)
		grain += h.stores.count("grain", key)
		var keep := seed_g + ceili(need_meals * FOOD_MARGIN * SURPLUS_MARGIN / grain_meals_per_kg(world, h) * 1000.0)
		if pot_short > 0.0:
			# Grain for the tools it can't pay for, out of its food grain if need be (not its seed).
			var lot := world.content.item("grain").bulk_lot
			var for_pot := ceili(pot_short / maxf(world.price_of("grain", h.settlement), 0.0001) / lot) * lot
			keep = mini(keep, maxi(grain - for_pot, seed_g))
		_ask(world, h, sell, "grain", grain - keep)
	for item_id in plan["targets"]:
		var offered := trade_stock(world, h, item_id) - own_use(plan, item_id)
		if item_id == Woodpiles.ITEM:  # not what's at its woodpile away or still to be stacked for it (D45)
			offered -= Woodpiles.away_stock(world, h) + int(plan.get("ship", 0))
		_ask(world, h, sell, item_id, offered)
	if h.role == "carter":
		for item_id in CarterTrade.GOODS:
			_ask(world, h, sell, item_id, CarterTrade.for_sale(world, h, item_id, plan))
	return {"buy": buy, "sell": sell, "sell_away": Woodpiles.asks_away(world, h), "short_f": short, "left_f": purse}


## Ready food (the share of meals not cooked from grain) is bought as bread or as smoked
## venison, whichever is better value a meal, venison only where the household can get it:
##   here: some was left unsold on its board yesterday, or a shop in its settlement has it,
##     at its board's reference price;
##   through the carter: someone of the household saw it offered on the other board in the
##     last OFFER_MEMORY_DAYS days, at what the carter would need to bring it, the price seen
##     there plus his freight, over (1 - his margin). It's bid for at that price on the
##     household's own board, where the carter sees the bid and brings it (CarterTrade). Only
##     while the household isn't short (urgency below TRIP_URGENCY): it takes a day or two.
## Taste counts (the stand-in for Mood): a tasty food is worth TASTY_EXTRA_F more a meal,
## times the head's comfort spending (Frugal 0.5, Spendthrift 2). The hunter doesn't buy his own.
## Returns {"item", "price"}: the price to bid from per base unit, or -1 for the board's own.
static func ready_food(world: WorldState, h: Household, urgency: float = -1.0) -> Dictionary:
	var out := {"item": "bread", "price": -1.0}
	if h.role == "hunter":
		return out
	var venison := "venison_smoked"
	var d := world.content.item(venison)
	var per_meal := d.units_per_display_unit() / d.meals
	var extra := taste_extra(world, h, venison)
	var best := meal_price(world, "bread", h.settlement) - taste_extra(world, h, "bread")
	if world.market.left_unsold(h.settlement, venison) or Shops.stock_in(world, h.settlement, venison) > 0:
		var here := world.price_of(venison, h.settlement) * per_meal - extra
		if here < best:
			best = here
			out = {"item": venison, "price": -1.0}
	var day := world.clock.day_index()
	if urgency < 0.0:
		urgency = float(h.plan.get("food", {}).get("urgency", 0.0))
	var urgent := urgency >= TRIP_URGENCY
	for other in world.market.settlements():
		if other == h.settlement or h.role == "carter" or urgent:  # the carter buys his own where it's sold
			continue
		var seen: Dictionary = h.known_boards.get(other, {})
		var offered: Variant = seen.get("offered", null)
		if offered == null or not (offered as Dictionary).has(venison) or day - int(seen["day"]) > Market.OFFER_MEMORY_DAYS:
			continue
		var landed := (world.market.known_price(h, other, venison) + d.weight_kg(1) / Cart.FREIGHT_KG_PER_F) \
			/ (1.0 - CarterTrade.MARGIN)
		if landed * per_meal - extra < best:
			best = landed * per_meal - extra
			out = {"item": venison, "price": landed}
	return out


## Which ready food the household buys (see ready_food).
static func ready_food_to_buy(world: WorldState, h: Household) -> String:
	return str(ready_food(world, h)["item"])


## Ready food is too dear when a meal of it costs more than this many times a meal of pottage
## cooked at home (GDD §33): households that can cook then buy grain for all their meals.
const READY_FOOD_DEAR := 3.0


## What a meal of pottage costs a household to cook: half a kg of grain at its board's price,
## and the firewood the cooking burns (half an hour of a hearth for a 2-meal batch).
static func pottage_meal_cost(world: WorldState, settlement: String) -> float:
	var r := world.content.recipe("cook_pottage")
	var meals := float(r.outputs["pottage"])
	var grain := world.price_of("grain", settlement) * int(r.inputs["grain"]) / meals
	var fuel_units := r.work_minutes / 60.0 / world.content.workstation("hearth").fuel_hours_per_unit / meals
	return grain + fuel_units * world.price_of("firewood", settlement)


## What a meal of the ready food chosen (ready_food) costs, at the price it would be bid from.
static func ready_meal_price(world: WorldState, h: Household, ready: Dictionary) -> float:
	var d := world.content.item(str(ready["item"]))
	var unit := float(ready["price"]) if float(ready["price"]) > 0.0 else world.price_of(d.id, h.settlement)
	return unit * d.units_per_display_unit() / d.meals


## What a household will pay above a plain food's price for a meal of this food: TASTY_EXTRA_F
## for tasty food, times its head's comfort spending; nothing for plain or dull food.
const TASTY_EXTRA_F := 0.5


static func taste_extra(world: WorldState, h: Household, item_id: String) -> float:
	if not world.content.item(item_id).mood_tags.has("tasty"):
		return 0.0
	return TASTY_EXTRA_F * _head_multiplier(world, h, "comfort_spend_mult")


## A meal's worth of a food at a board's reference price, in farthings.
static func meal_price(world: WorldState, item_id: String, settlement: String) -> float:
	var d := world.content.item(item_id)
	return world.price_of(item_id, settlement) * d.units_per_display_unit() / d.meals


## What a trade buys to keep working toward its targets, beyond its own food and fuel:
## the bakers grain (two bakings ahead, after flour and dough) and oven firewood, the smith
## planks and charcoal for the tools it's short of, the inn grain for the meals it sells.
const INPUT_BID := 1.1
const GRAIN_PER_BAKING_G := 4500
const OVEN_FIREWOOD := 2
const INN_MEALS_FOR_SALE := 6


static func _trade_inputs(world: WorldState, h: Household, plan: Dictionary) -> Dictionary:
	var key := h.owner_key()
	var out := {}
	var targets: Dictionary = plan["targets"]
	match h.role:
		"baker":
			var short_bread := maxi(int(targets.get("bread", 0)) - trade_stock(world, h, "bread"), 0)
			var bakings := ceili(short_bread / 8.0) + 2
			var grain_like := h.stores.count("grain", key) + h.stores.count("flour", key) * 10 / 9 + h.stores.count("dough", key) * 1110
			out["grain"] = bakings * GRAIN_PER_BAKING_G - grain_like
			var spare_fuel := maxi(int(plan["fuel"]["have"]) - own_use(plan, "firewood"), 0)
			out["firewood"] = bakings * OVEN_FIREWOOD - spare_fuel
		"smith":
			var tools_short := 0
			var planks_needed := 0
			for item_id in ["axe", "sickle", "knife"]:
				var short := maxi(int(targets.get(item_id, 0)) - trade_stock(world, h, item_id), 0)
				if item_id == "knife":
					short = ceili(short / 2.0)  # two to a forging
				else:
					planks_needed += short
				tools_short += short
			var repairs := world.services.waiting_for(h.id).size()
			out["charcoal"] = tools_short * 2 + repairs + 4 - trade_stock(world, h, "charcoal")
			out["plank"] = planks_needed - trade_stock(world, h, "plank")
			# Firewood for the kiln: a bundle fires two pots (D39), for the pots it's short of
			# that aren't in the kiln yet, beyond the fuel its hearth needs.
			if targets.has("pot"):
				var fired := trade_stock(world, h, "pot") + in_batches(world, h, "fire_pots", "pot")
				var firings := ceili(maxi(int(targets["pot"]) - fired, 0) / 2.0)
				var spare_fuel := maxi(int(plan["fuel"]["have"]) - own_use(plan, "firewood"), 0)
				out["firewood"] = firings - spare_fuel
		"carter":
			out["straw"] = CarterTrade.MULE_STRAW_KEPT - h.stores.count("straw", key)
		"hunter":
			# Bark for the hides it has to tan (GDD §30, D35), while tanning pays.
			if targets.has("leather"):
				out["bark"] = trade_stock(world, h, "hide") * BARK_PER_HIDE_G - trade_stock(world, h, "bark")
		"shop":
			# Leather for the shoes (a hide's leather makes two pairs) and packs (two) it's short of.
			var shoes := maxi(int(targets.get("shoes", 0)) - trade_stock(world, h, "shoes"), 0)
			var packs := maxi(int(targets.get("pack", 0)) - trade_stock(world, h, "pack"), 0)
			out["leather"] = ceili(shoes / 2.0) + packs * 2 - trade_stock(world, h, "leather")
			# Flax fibre for the bolts of linen its tunics (one a bolt), hoods (two) and strips (20)
			# are short of, less the fibre, yarn and linen it has (D38).
			var bolts := 0
			for item_id: String in PER_BOLT:
				var short := maxi(int(targets.get(item_id, 0)) - trade_stock(world, h, item_id), 0)
				bolts += ceili(float(short) / int(PER_BOLT[item_id]))
			out["flax_fibre"] = bolts * FIBRE_PER_BOLT_G - trade_stock(world, h, "flax_fibre") \
				- trade_stock(world, h, "linen_yarn") - trade_stock(world, h, "linen") * FIBRE_PER_BOLT_G
		"inn":
			var for_sale_g := INN_MEALS_FOR_SALE * 1000 / int(GRAIN_MEALS_PER_KG) * BUYER_FOOD_DAYS
			var food_g := ceili(float(plan["food"]["need_meals"]) / GRAIN_MEALS_PER_KG) * 1000
			out["grain"] = for_sale_g - maxi(h.stores.count("grain", key) - food_g, 0)  # its own food is bid for apart
	for item_id in out.keys():
		if int(out[item_id]) <= 0:
			out.erase(item_id)
	return out


## What whole lots covering qty would cost beyond the purse (0 if it can pay): coin to borrow.
static func _short(world: WorldState, h: Household, item_id: String, qty: int, bid_mult: float, purse: float,
		reference: float = -1.0) -> float:
	var d := world.content.item(item_id)
	if d.bulk_lot <= 0 or qty <= 0:
		return 0.0
	if reference <= 0.0:
		reference = world.price_of(item_id, h.settlement)
	var cost := ceili(float(qty) / d.bulk_lot) * d.bulk_lot * maxf(reference * bid_mult, world.market.price_floor(item_id))
	return maxf(cost - maxf(purse, 0.0), 0.0)


## Adds a bid for whole lots covering qty, as many as the purse allows. Returns what's left in the purse.
## `reference` replaces the board's reference price when given (venison the carter would bring).
static func _bid(world: WorldState, h: Household, buy: Array, item_id: String, qty: int, bid_mult: float, purse: float,
		reference: float = -1.0) -> float:
	var d := world.content.item(item_id)
	if d.bulk_lot <= 0 or qty <= 0:
		return purse
	if reference <= 0.0:
		reference = world.price_of(item_id, h.settlement)
	var least := world.market.price_floor(item_id)  # nothing sells below it (the assize, D44)
	var price := maxf(reference * bid_mult, least)
	var lots := mini(ceili(float(qty) / d.bulk_lot), floori(purse / (price * d.bulk_lot) + 0.000001))
	if lots <= 0:
		# Not enough for a lot at that price: offer all it has for one, if that's not too low.
		price = minf(price, purse / d.bulk_lot)
		if price < maxf(reference * MIN_BID, least):
			return purse
		lots = 1
	buy.append({"item": item_id, "qty": lots * d.bulk_lot, "bid_mult": bid_mult, "price": price})
	return purse - lots * d.bulk_lot * price


## The asking price for lots of a good on a board: its reference price x 1.05, or x 0.9 for a
## large surplus, +15% if the head is Greedy. Goods that didn't sell yesterday are offered for 10%
## less than was asked then (a quarter less if they spoil). Never below the board's floor, nor the
## seller's cost (`cost`).
static func ask_price(world: WorldState, h: Household, item_id: String, lots: int, settlement: String,
		cost: float) -> float:
	var d := world.content.item(item_id)
	var mult := Market.SURPLUS_ASK_MULT if lots >= Market.LARGE_SURPLUS_LOTS else Market.ASK_MULT
	var price := world.price_of(item_id, settlement) * mult * _head_multiplier(world, h, "ask_price_mult")
	var unsold := world.market.unsold_ask(settlement, h.owner_key(), item_id)
	if unsold > 0.0:
		price = minf(price, unsold * (UNSOLD_PERISHABLE_ASK_MULT if d.spoil_hours > 0.0 else UNSOLD_ASK_MULT))
	price = maxf(price, world.market.price_floor(item_id))
	return maxf(price, cost)


## Adds asks for the whole lots of a surplus, one per place the goods are kept, largest
## first. What the household keeps for its own use stays at home and isn't offered.
static func _ask(world: WorldState, h: Household, sell: Array, item_id: String, surplus: int) -> void:
	var d := world.content.item(item_id)
	if d.bulk_lot <= 0:
		return
	var lots := surplus / d.bulk_lot
	if lots <= 0:
		return
	var price := ask_price(world, h, item_id, lots, h.settlement, cost_floor(world, h, item_id))
	var left := lots * d.bulk_lot
	var keep_home := own_use(h.plan, item_id) if h.plan.has("fuel") else 0
	for place in stock_places(world, h, item_id):
		var there := int(place[1]) - (keep_home if str(place[0]).begins_with("home:") else 0)
		var n := mini(left, there / d.bulk_lot * d.bulk_lot)
		if n <= 0:
			continue
		sell.append({"item": item_id, "qty": n, "price": price, "place": place[0]})
		left -= n
		if left <= 0:
			break


## Where the household keeps a good: [[place ref, quantity]], most first. Its stores,
## its own stations' piles, and the lord's barns.
static func stock_places(world: WorldState, h: Household, item_id: String) -> Array:
	var key := h.owner_key()
	var out := []
	var at_home := h.stores.count(item_id, key)
	if at_home > 0:
		out.append(["home:%d" % h.id, at_home])
	var station_ids := world.stations.keys()
	station_ids.sort()
	for station_id in station_ids:
		var s: Station = world.stations[station_id]
		if (s.household_id != h.id and s.def_id != "barn") \
				or (s.def_id == Woodpiles.STATION and world.settlement_at(s.tile) != h.settlement):
			continue  # what's at its woodpile away is offered on that board (D45); at home, here
		var n := s.pile.count(item_id, key)
		if n > 0:
			out.append(["station:%d" % s.id, n])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] or (a[1] == b[1] and str(a[0]) < str(b[0])))
	return out
