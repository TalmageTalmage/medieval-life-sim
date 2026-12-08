class_name Feasts
extends RefCounted
## Feast days (D64, step 13b; GDD §33): twice a year, at Midsummer (the 3rd day of summer) and
## Harvest home (the 3rd day of autumn, when the harvest is in), nobody works at their trade
## (chores, meals, the boards, shopping and the cart go on; the labour board doesn't open and no
## stall is kept) but the woodward (D66: fuel is a need, like the cart; both feasts fall while the
## winter's firewood is laid in), and the lord feeds the village at the manor:
##   - on the eve, the steward bids on Hale Market's board for grain for a meal for everyone in
##     the barony (as pottage, 2 meals a kilo), with the lord's coin beyond his coffer target
##     (before that day's comforts take any of it), as much as that buys;
##   - on the day, the manor's people cook it as pottage at both its hearths until SERVE_FROM;
##   - from SERVE_FROM to SERVE_UNTIL anyone hungry enough for a meal comes to the manor and is
##     given a bowl, while there's pottage. The hamlet's people set out by LAST_FAR_START.

const DAYS := {6: "Midsummer", 10: "Harvest home"}  # day of the year (0-15)
const SERVE_FROM := 11.0
const SERVE_UNTIL := 15.0
const LAST_FAR_START := 13.0
const MEALS_PER_KG := 2.0  # a kilo of grain and a bucket of water make 2 pottage
const BID_MULT := 1.2
## Trade work that waits on a feast day (besides AISystem.TRADE_KINDS), and the trade that doesn't (D66).
const NO_WORK_KINDS := ["hired", "stall"]
const STILL_WORKS := ["woodward"]


## The feast on a day (its name), or "".
static func feast_on(day: int) -> String:
	return str(DAYS.get(day % SimClock.DAYS_PER_YEAR, ""))


static func is_feast_day(world: WorldState) -> bool:
	return feast_on(world.clock.day_index()) != ""


static func is_eve(world: WorldState) -> bool:
	return feast_on(world.clock.day_index() + 1) != ""


## Whether a kind of job waits today (a feast day: no trade work).
static func rests(world: WorldState, kind: String) -> bool:
	return is_feast_day(world) and not STILL_WORKS.has(kind) and (AISystem.TRADE_KINDS.has(kind) or NO_WORK_KINDS.has(kind))


## The lord's household, which keeps the feast (null if none).
static func manor(world: WorldState) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if h.role == "manor":
			return h
	return null


## A meal for everyone living in the barony.
static func meals_wanted(world: WorldState) -> int:
	var n := 0
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).alive:
			n += 1
	return n


## Whether the manor's people cook for the feast now (a feast day, before the serving).
static func cooking(world: WorldState, h: Household, hour: float) -> bool:
	return h != null and h.role == "manor" and is_feast_day(world) and hour < SERVE_FROM


## Whether the feast is being served now.
static func serving(world: WorldState, hour: float) -> bool:
	return is_feast_day(world) and hour >= SERVE_FROM and hour < SERVE_UNTIL


## Feast pottage at the manor (meals).
static func pottage_left(world: WorldState, h: Household) -> int:
	return h.stores.count("pottage", h.owner_key()) if h != null else 0


## The eve (HouseholdPlanner.plan_all, after the plans and before the orders are posted): the
## steward's bid for the feast's grain on its own board, paid with the lord's coin beyond his
## coffer target (handed to the household), as much of it as that buys.
static func plan_eve(world: WorldState, h: Household) -> void:
	if h.role != "manor" or not is_eve(world) or not h.plan.has("orders"):
		return
	var key := h.owner_key()
	var lot := maxi(world.content.item("grain").bulk_lot, 1)
	var lots := ceili(meals_wanted(world) / MEALS_PER_KG * 1000.0 / lot)
	if lots <= 0:
		return
	var price := maxf(world.price_of("grain", h.settlement) * BID_MULT, world.market.price_floor("grain"))
	var lord := Ownership.faction(h.faction_id)
	var excess := Market.coin_held(world, lord) - HouseholdPlanner.LORD_COFFER_TARGET_F
	lots = mini(lots, floori(maxf(excess, 0.0) / (price * lot)))
	var cost := ceili(lots * lot * price)
	var handed := mini(cost, h.stores.count("coin", lord))
	if lots <= 0 or handed < cost:
		return
	Shops._hand_over(world, h.stores, h.stores, "coin", handed, lord, key)
	(h.plan["orders"]["buy"] as Array).append({"item": "grain", "qty": lots * lot, "price": price, "feast": true})
	world.stats["feast_grain_g"] = int(world.stats.get("feast_grain_g", 0)) + lots * lot  # a dev count for the survey


## A bowl of the feast at the manor ("feast" action, JobSystem): a portion of its pottage, eaten
## on the spot. "" or why not.
static func serve(world: WorldState, p: Pawn, h: Household) -> String:
	if h == null:
		return "no feast"
	if not h.is_at_home(p.tile) and not world.near(p.tile, h.home_tile):
		return "not at the manor"
	var d := world.content.item("pottage")
	var portion := ceili(d.units_per_display_unit() / d.meals)
	for stack in h.stores.stacks.duplicate():
		if stack.item_id == "pottage" and stack.owner == h.owner_key() and stack.quantity >= portion:
			world.consume_items(h.stores, stack, portion, "eaten")
			p.eat_meals(d.meals_in(portion))
			world.stats["feast_meals"] = int(world.stats.get("feast_meals", 0)) + 1  # a dev count for the survey
			return ""
	return "the feast is eaten"
