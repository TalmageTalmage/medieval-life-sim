class_name Shops
extends RefCounted
## Shops (GDD §9.2, §34). Each trade sells its goods over the counter at its home:
## any quantity, paid on the spot, at 1.25x its own board's reference price (+15% if
## the head is Greedy, up to 5% either way by the seller's opinion of the buyer; no
## sale at all at -40 or worse). It sells only what it has beyond its own use.
##
## A shop is open in working hours (06:00-17:00) while an adult of the household is
## awake and there: in the home, or in its yard close by. The inn serves meals at 2f
## each, eaten on the spot, from 06:00 until 21:00.

const RETAIL_MARKUP := 1.25
const OPENS := 6.0
const CLOSES := 17.0
const INN_CLOSES := 21.0
## Someone within this many tiles of the counter is minding the shop (the yard counts).
const STAFF_RANGE := 10
const MEAL_PRICE_F := 2
## What each trade sells at its counter.
const GOODS := {
	"woodward": ["firewood", "plank", "charcoal", "arrow", "quarterstaff", "club", "flail", "bark"],
	"baker": ["bread", "flour"],
	"hunter": ["venison_smoked", "venison_salted", "leather"],
	"smith": ["axe", "sickle", "knife", "pot"],
	"shop": ["salt", "linen_strips", "tunic", "hood", "cloak", "shoes", "pack"],
}
## What a trade keeps for itself beyond its plan's own use (the smith's own knife).
const KEEP := {"smith": {"knife": 1, "pot": 1}}


## Market days (GDD §9.2, §24): in a town whose square has stall spaces, every 2 days.
## Outsiders rent a stall for 1f a day (paid to the lord at the manor) and sell retail
## from what they carry, from 08:00 to 16:00, while they stand at it.
const MARKET_DAY_EVERY := 2
const STALL_OPENS := 8.0
const STALL_CLOSES := 16.0
const STALL_FEE_F := 1
const STALL_SPACES := 4


static func sells(h: Household, item_id: String) -> bool:
	return (GOODS.get(h.role, []) as Array).has(item_id)


static func is_market_day(world: WorldState) -> bool:
	return world.clock.day_index() % MARKET_DAY_EVERY == 0


## Whether a settlement's square has stall spaces (Hale Market).
static func has_stalls(world: WorldState, settlement: String) -> bool:
	if not world.market.has_board(settlement):
		return false
	var s: Station = world.stations.get(int(world.market.boards[settlement]["station"]))
	return s != null and world.content.workstation(s.def_id).has_stalls


## The person keeping a household's stall in a settlement today, or null.
static func stall_keeper(world: WorldState, h: Household, settlement: String) -> Pawn:
	var stall: Dictionary = (world.stalls.get(settlement, {}) as Dictionary).get(h.id, {})
	if stall.is_empty() or int(stall["day"]) != world.clock.day_index():
		return null
	var p: Pawn = world.people.get(int(stall["pawn"]))
	return p if p != null and p.alive else null


## Opens a stall for the pawn's household in the square where they stand. "" or why not.
static func open_stall(world: WorldState, p: Pawn, settlement: String) -> String:
	var h: Household = world.households.get(p.household_id)
	if h == null:
		return "has no household"
	if not is_market_day(world) or not has_stalls(world, settlement):
		return "no market today"
	if not world.near(p.tile, world.market.board_tile(world, settlement)) \
			and Vector2(p.tile).distance_to(Vector2(world.market.board_tile(world, settlement))) > 4.0:
		return "not in the square"
	var today := world.clock.day_index()
	var stalls: Dictionary = world.stalls.get(settlement, {})
	var taken := 0
	for household_id in stalls.keys():
		if int(stalls[household_id]["day"]) != today:
			stalls.erase(household_id)  # yesterday's
		elif int(household_id) != h.id:
			taken += 1
	if taken >= STALL_SPACES:
		return "no stall free"
	stalls[h.id] = {"pawn": p.id, "day": today}
	world.stalls[settlement] = stalls
	return ""


static func close_stall(world: WorldState, p: Pawn) -> void:
	for settlement in world.stalls:
		var stalls: Dictionary = world.stalls[settlement]
		for household_id in stalls.keys():
			if int(stalls[household_id]["pawn"]) == p.id:
				stalls.erase(household_id)


## What the stallholder still has to sell (pieces or grams of their trade's goods).
static func stall_stock(world: WorldState, p: Pawn) -> int:
	var h: Household = world.households.get(p.household_id)
	if h == null:
		return 0
	var total := 0
	for item_id in GOODS.get(h.role, []):
		total += p.inventory.count(item_id, h.owner_key())
	return total


## Households whose shops in a settlement, or stalls there today, sell an item, in id order.
static func sellers(world: WorldState, settlement: String, item_id: String) -> Array[Household]:
	var out: Array[Household] = []
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if not sells(h, item_id):
			continue
		if h.settlement == settlement or stall_keeper(world, h, settlement) != null:
			out.append(h)
	return out


## Where to buy from a household in a settlement: its stall there today, or its home.
static func counter_tile(world: WorldState, h: Household, settlement: String) -> Vector2i:
	var keeper := stall_keeper(world, h, settlement) if settlement != h.settlement else null
	return keeper.tile if keeper != null else h.home_tile


## How much of an item the shops of a settlement have for sale altogether.
static func stock_in(world: WorldState, settlement: String, item_id: String) -> int:
	var total := 0
	for h in sellers(world, settlement, item_id):
		total += for_sale(world, h, item_id, settlement)
	return total


static func is_staffed(world: WorldState, h: Household) -> bool:
	var day := world.clock.day_index()
	for pawn_id in h.member_ids:
		var p: Pawn = world.people[pawn_id]
		if not p.alive or p.asleep or p.age_years(day) < AIContext.ADULT_AGE:
			continue
		if h.is_at_home(p.tile) or maxi(absi(p.tile.x - h.home_tile.x), absi(p.tile.y - h.home_tile.y)) <= STAFF_RANGE:
			return true
	return false


## Open now: its stall in that settlement (if it has one there today and it's away from
## home) during market hours while the keeper is in the square, or else its home shop.
static func is_open(world: WorldState, h: Household, settlement: String = "") -> bool:
	var hour := world.clock.hour_of_day()
	if settlement != "" and settlement != h.settlement:
		var keeper := stall_keeper(world, h, settlement)
		return keeper != null and hour >= STALL_OPENS and hour < STALL_CLOSES \
			and Vector2(keeper.tile).distance_to(Vector2(world.market.board_tile(world, settlement))) <= 4.0
	var closes := INN_CLOSES if h.role == "inn" else CLOSES
	return hour >= OPENS and hour < closes and is_staffed(world, h)


## How much of an item the shop will sell: what it has at home beyond its own use, or at
## its stall in another settlement, what the keeper carries.
static func for_sale(world: WorldState, h: Household, item_id: String, settlement: String = "") -> int:
	if not sells(h, item_id):
		return 0
	if settlement != "" and settlement != h.settlement:
		var keeper := stall_keeper(world, h, settlement)
		return keeper.inventory.count(item_id, h.owner_key()) if keeper != null else 0
	var keep := HouseholdPlanner.own_use(h.plan, item_id) if h.plan.has("fuel") else 0
	keep += int((KEEP.get(h.role, {}) as Dictionary).get(item_id, 0))
	return maxi(h.stores.count(item_id, h.owner_key()) - keep, 0)


## The counter price of one base unit for this buyer, in farthings: 1.25x the reference
## price, or 1.25x its cost plus 10% if that's more (never below cost).
static func unit_price(world: WorldState, h: Household, buyer: Pawn, item_id: String) -> float:
	var price := maxf(world.price_of(item_id, h.settlement), HouseholdPlanner.cost_floor(world, h, item_id)) * RETAIL_MARKUP
	var head := Market.head(world, h.owner_key())
	if head != null:
		price *= head.trait_multiplier(world.content, "ask_price_mult")
		if buyer != null:
			price *= OpinionSystem.price_factor(world, head, buyer)
	return price


static func will_serve(world: WorldState, h: Household, buyer: Pawn) -> bool:
	var head := Market.head(world, h.owner_key())
	return head == null or buyer == null or OpinionSystem.will_trade(world, head, buyer)


## The buyer, at the counter, buys up to qty if each unit costs no more than max_unit.
## Paid from the coin they carry; they take what they can carry. "" or why not.
## `grain_ok`: a tool the buyer's household can't do without (HouseholdPlanner.KIT) may be paid
## in grain when its coin falls short (D51; see _pay_in_grain).
static func buy(world: WorldState, p: Pawn, h: Household, item_id: String, qty: int, max_unit: float,
		grain_ok: bool = false) -> String:
	# At the household's stall, if the buyer stands by its keeper; otherwise at its home.
	var keeper: Pawn = null
	for settlement in world.stalls:
		var k := stall_keeper(world, h, str(settlement))
		if k != null and k != p and Vector2(k.tile).distance_to(Vector2(p.tile)) <= 2.0:
			keeper = k
			if not is_open(world, h, str(settlement)):
				return "the %s stall is shut" % h.name
	if keeper == null:
		if not h.is_at_home(p.tile) and not world.near(p.tile, h.home_tile):
			return "not at the %s shop" % h.name
		if not is_open(world, h):
			return "the %s shop is shut" % h.name
	var stock_inv := keeper.inventory if keeper != null else h.stores
	if not will_serve(world, h, p):
		return "the %ss won't serve them" % h.name
	var unit := unit_price(world, h, p, item_id)
	if unit > max_unit * 1.000001:
		return "too dear"
	var buyer := p.owner_key()
	var d := world.content.item(item_id)
	var room := p.carry_capacity_kg(world.content) - p.carried_kg(world.content)
	var have := stock_inv.count(item_id, h.owner_key()) if keeper != null else for_sale(world, h, item_id)
	var n := mini(qty, have)
	if d.weight_kg(1) > 0.0:
		n = mini(n, floori(room / d.weight_kg(1) + 0.000001))
	var by_coin := mini(n, floori(p.inventory.count("coin", buyer) / unit + 0.000001))
	var grain_g := 0
	var settlement := h.settlement if keeper == null else world.settlement_at(keeper.tile)
	if by_coin <= 0 and n > 0 and grain_ok:
		var short_f := maxi(roundi(unit), 1) - p.inventory.count("coin", buyer)
		grain_g = ceili(short_f / maxf(world.price_of("grain", settlement), 0.0001))
		if grain_g > grain_to_pay(world, p, settlement):
			return "can't pay, in coin or grain"
		by_coin = 1
	n = by_coin
	if n <= 0:
		return "nothing they could buy"
	var total := maxi(roundi(n * unit), 1)
	if grain_g > 0:
		var coin := p.inventory.count("coin", buyer)
		if coin > 0:
			_hand_over(world, p.inventory, stock_inv, "coin", coin, buyer, h.owner_key())
		_pay_in_grain(world, p, h, stock_inv, settlement, grain_g)
	else:
		_hand_over(world, p.inventory, stock_inv, "coin", total, buyer, h.owner_key())
	if d.max_durability > 0 and not d.is_stackable():
		_hand_over_best(stock_inv, p.inventory, item_id, n, h.owner_key(), buyer)
	else:
		_hand_over(world, stock_inv, p.inventory, item_id, n, h.owner_key(), buyer)
	var day := world.clock.day_index()
	h.note_sold(item_id, n, day, day - HouseholdPlanner.SALES_DAYS)
	count_sale(world, item_id, n)
	var buyer_home: Household = world.households.get(p.household_id)
	if buyer_home != null:
		Market.note_between(world, settlement, buyer_home.owner_key(), item_id, n)
	var head := Market.head(world, h.owner_key())
	if head != null:
		OpinionSystem.record_fair_trade(world, head, p)
	return ""


## Grain a buyer can pay with at a counter (D51): what they carry. (Grain in the lord's barn
## won't do: only the farms and his officers may use the barns, so the shop couldn't fetch it.)
static func grain_to_pay(_world: WorldState, p: Pawn, _settlement: String) -> int:
	return p.inventory.count("grain", p.owner_key())


## Pays a shop in grain (D51): what the buyer carries goes into the shop's stock. Not a ledger
## event: only the owner changes.
static func _pay_in_grain(world: WorldState, p: Pawn, h: Household, to: Inventory, _settlement: String, grams: int) -> void:
	_hand_over(world, p.inventory, to, "grain", mini(grams, p.inventory.count("grain", p.owner_key())), p.owner_key(), h.owner_key())


# --- The inn ----------------------------------------------------------------------------

## Meals the inn can sell: its ready food less a meal for each of its own people (D36: the
## family's next meal is never sold; they eat from the same pot, and the innkeeper cooks
## again when they need more).
static func meals_for_sale(world: WorldState, inn: Household) -> float:
	var meals := 0.0
	for item_id in AIContext.FOOD_PREFERENCE:
		meals += world.content.item(item_id).meals_in(inn.stores.count(item_id, inn.owner_key()))
	return maxf(meals - inn_family(world, inn), 0.0)


## The inn's own people (alive), whose next meal it keeps back.
static func inn_family(world: WorldState, inn: Household) -> int:
	var n := 0
	for pawn_id in inn.member_ids:
		if (world.people[pawn_id] as Pawn).alive:
			n += 1
	return n


## The nearest open inn with a meal to sell within max_tiles, or null.
static func open_inn_near(world: WorldState, from: Vector2i, max_tiles: int) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if h.role != "inn" or maxi(absi(from.x - h.home_tile.x), absi(from.y - h.home_tile.y)) > max_tiles:
			continue
		if is_open(world, h) and meals_for_sale(world, h) >= 1.0 + _diners_on_the_way(world, h):
			return h
	return null


## An open inn with a meal to spare in a settlement other than this one (D60's wants trip), or null.
static func open_inn_elsewhere(world: WorldState, settlement: String) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if h.role == "inn" and h.settlement != settlement and is_open(world, h) \
				and meals_for_sale(world, h) >= 1.0 + _diners_on_the_way(world, h):
			return h
	return null


## People already heading to the inn for a meal (so no more set off than it can feed).
static func _diners_on_the_way(world: WorldState, inn: Household) -> int:
	var n := 0
	for pawn_id in world.people_ids():
		for a in (world.people[pawn_id] as Pawn).actions:
			if a["type"] == "meal" and int(a["inn"]) == inn.id:
				n += 1
	return n


## Whether the pawn can be served a meal at the inn now (at the counter, open, a meal, the coin).
static func can_serve_meal(world: WorldState, p: Pawn, inn: Household) -> String:
	if not inn.is_at_home(p.tile) and not world.near(p.tile, inn.home_tile):
		return "not at the inn"
	if not is_open(world, inn):
		return "the inn is shut"
	if meals_for_sale(world, inn) < 1.0:
		return "the inn has no meals"
	if not will_serve(world, inn, p):
		return "the inn won't serve them"
	if p.inventory.count("coin", p.owner_key()) < MEAL_PRICE_F:
		return "can't pay for a meal"
	return ""


## Pays for and eats one of the inn's meals. "" or why not.
static func serve_meal(world: WorldState, p: Pawn, inn: Household) -> String:
	var problem := can_serve_meal(world, p, inn)
	if problem != "":
		return problem
	for item_id in AIContext.FOOD_PREFERENCE:
		var d := world.content.item(item_id)
		var portion := ceili(d.units_per_display_unit() / d.meals)
		for stack in inn.stores.stacks.duplicate():
			if stack.item_id != item_id or stack.owner != inn.owner_key() or stack.quantity < portion:
				continue
			_hand_over(world, p.inventory, inn.stores, "coin", MEAL_PRICE_F, p.owner_key(), inn.owner_key())
			world.consume_items(inn.stores, stack, portion, "eaten")
			p.eat_meals(d.meals_in(portion))
			count_sale(world, "inn_meal", 1)
			return ""
	return "the inn has no meals"


## A dev count of what's sold at counters and served at the inn (world.stats["counter_sales"]:
## item id or "inn_meal" -> how many), for the survey.
static func count_sale(world: WorldState, item_id: String, n: int) -> void:
	var sales: Dictionary = world.stats.get("counter_sales", {})
	sales[item_id] = int(sales.get(item_id, 0)) + n
	world.stats["counter_sales"] = sales


## Moves qty of an owner's item from one inventory to another, giving it to a new owner.
## A shop sells its best tools: the n with the most life left (the smith's own worn pot, the one it
## cooks with, isn't the one sold).
static func _hand_over_best(from: Inventory, to: Inventory, item_id: String, n: int, owner: String, new_owner: String) -> void:
	var stacks: Array[ItemStack] = []
	for s in from.stacks:
		if s.item_id == item_id and s.owner == owner:
			stacks.append(s)
	stacks.sort_custom(func(a: ItemStack, b: ItemStack) -> bool:
		return a.durability > b.durability or (a.durability == b.durability and a.id < b.id))
	for i in mini(n, stacks.size()):
		from.remove_stack(stacks[i])
		stacks[i].owner = new_owner
		to.add(stacks[i])


static func _hand_over(world: WorldState, from: Inventory, to: Inventory, item_id: String, qty: int,
		owner: String, new_owner: String) -> void:
	for s in from.take(item_id, qty, world.ids, owner):
		s.owner = new_owner
		to.add(s)
