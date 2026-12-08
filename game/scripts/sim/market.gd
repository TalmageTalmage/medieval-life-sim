class_name Market
extends RefCounted
## The bulk boards (GDD §9.2, §11, §34): one in each settlement, at the hamlet's
## market cross and in Hale Market's square.
##
## Households post bids (buy requests) and asks (sell offers) in whole lots. At dawn
## the board clears at one price per good where supply meets demand; an order arriving
## later in the day trades at the standing orders' prices (see match_item). Best prices
## match first and, at equal prices, the earlier order. A seller won't trade with a
## buyer they think -40 or less of, and asks them up to 5% more or less by opinion.
##
## A deal moves ownership at once: the goods, still where the seller keeps them,
## become the buyer's, and the seller's people can no longer use them. Custody moves
## at collection: the buyer's household sends someone who pays the coin at the
## seller's home (or, for the lord's goods, at his officer's) and carries the goods
## away. A deal not paid within DEAL_DAYS days lapses and the goods go back.
##
## Reference prices (per base unit: a gram or a piece, in farthings) move each dawn:
## 70% the old price and 30% a target, which is yesterday's average trade price; else
## the midpoint of the best bid and ask still standing; else, on a one-sided board,
## the best bid if it is above the reference or the best ask if it is below; else the
## price holds. They move at most 25% a day and stay within 0.25x-4x base.
## Orders last until the next dawn, when households post new ones.
##
## The lord's assize (D44): grain never sells below 0.6x base on either board (a stand-in
## for Phase 4's price laws). No ask is posted below an item's floor (price_floor), no deal
## is struck below it, and its reference price stays above it; a bid below it isn't filled.

const ASK_MULT := 1.05
## Asking price when holding a large surplus (4 lots or more).
const SURPLUS_ASK_MULT := 0.9
const LARGE_SURPLUS_LOTS := 4
const KEEP_WEIGHT := 0.7
const MAX_DAILY_MOVE := 0.25
const MIN_MULT := 0.25
const MAX_MULT := 4.0
## Items with a floor above MIN_MULT: item -> x base (the lord's assize, D44).
const ASSIZE := {"grain": 0.6}
const DEAL_DAYS := 4
const HISTORY_DAYS := 8

var db: ContentDB
## settlement -> {"settlement", "station": id, "reference": {item: price per unit}, "orders": [order],
##   "history": [{"day", "reference": {item: price}, "traded": {item: qty}, "value": {item: farthings},
##   "demand": {item: qty bid}}]}. The last history entry is today's, filling up as it goes.
## order: {"id", "side": "bid" | "ask", "owner", "item", "qty", "price", "place" (asks: where the goods are), "day"}
var boards: Dictionary = {}
## deal id -> {"id", "settlement", "day", "item", "qty", "total_f", "seller", "buyer",
##   "place" (where the goods are), "pay_place" (where the coin goes), "paid", "collected"}
var deals: Dictionary = {}
var completed := 0
var lapsed := 0


func _init(content: ContentDB) -> void:
	db = content


func add_board(world: WorldState, settlement: String, station_id: int) -> void:
	var reference := {}
	var item_ids := db.items.keys()
	item_ids.sort()
	for item_id in item_ids:
		var d := db.item(item_id)
		if d.base_value_f > 0.0 and item_id != "coin":
			reference[item_id] = d.base_price_per_unit()
	boards[settlement] = {"settlement": settlement, "station": station_id, "reference": reference, "orders": [],
		"history": [_history_entry(world.clock.day_index(), reference)]}


func has_board(settlement: String) -> bool:
	return boards.has(settlement)


func settlements() -> Array:
	var out := boards.keys()
	out.sort()
	return out


func board_tile(world: WorldState, settlement: String) -> Vector2i:
	if not boards.has(settlement):
		return Vector2i(-1, -1)
	var s: Station = world.stations.get(int(boards[settlement]["station"]))
	return s.tile if s != null else Vector2i(-1, -1)


## The least an item sells for on a board, per base unit: MIN_MULT x base, or the assize's share.
func price_floor(item_id: String) -> float:
	var d := db.item(item_id)
	return d.base_price_per_unit() * float(ASSIZE.get(item_id, MIN_MULT)) if d != null else 0.0


## Today's reference price of one base unit, in farthings (base price if there's no board).
func ref_price(settlement: String, item_id: String) -> float:
	var board: Dictionary = boards.get(settlement, {})
	var ref: Dictionary = board.get("reference", {})
	if ref.has(item_id):
		return float(ref[item_id])
	var d := db.item(item_id)
	return d.base_price_per_unit() if d != null else 0.0


## The reference price as it stood on a past day, as far back as the board remembers.
func reference_on(settlement: String, item_id: String, day: int) -> float:
	var board: Dictionary = boards.get(settlement, {})
	var history: Array = board.get("history", [])
	for i in range(history.size() - 1, -1, -1):
		if int(history[i]["day"]) <= day:
			return float(history[i]["reference"].get(item_id, ref_price(settlement, item_id)))
	if not history.is_empty():
		return float(history[0]["reference"].get(item_id, ref_price(settlement, item_id)))
	return ref_price(settlement, item_id)


## The price a household believes a board has: from the day it last saw it, or -1 if it never has.
func known_price(h: Household, settlement: String, item_id: String) -> float:
	if settlement == h.settlement:
		return ref_price(settlement, item_id)
	var seen: Dictionary = h.known_boards.get(settlement, {})
	if seen.is_empty():
		return -1.0
	return reference_on(settlement, item_id, int(seen["day"]))


## Whether a household believes a board has sellers of an item: true unless someone
## saw none there in the last OFFER_MEMORY_DAYS days.
const OFFER_MEMORY_DAYS := 2


func known_offered(h: Household, settlement: String, item_id: String, today: int) -> bool:
	var seen: Dictionary = h.known_boards.get(settlement, {})
	var offered: Variant = seen.get("offered", null)
	if offered == null or today - int(seen.get("day", 0)) > OFFER_MEMORY_DAYS:
		return true
	return (offered as Dictionary).has(item_id)


## Average quantity bid per day for an item over the last `days` finished days.
func demand_per_day(settlement: String, item_id: String, days: int, up_to_day: int = -1) -> float:
	var board: Dictionary = boards.get(settlement, {})
	var history: Array = board.get("history", [])
	var total := 0.0
	var counted := 0
	for i in range(history.size() - 2, -1, -1):  # the last entry is today, not finished
		var entry: Dictionary = history[i]
		if up_to_day >= 0 and int(entry["day"]) > up_to_day:
			continue
		total += int(entry["demand"].get(item_id, 0))
		counted += 1
		if counted >= days:
			break
	return total / counted if counted > 0 else -1.0


# --- Orders -------------------------------------------------------------------------

## Posts an order and returns its id (0 if it can't be posted). Prices are per base unit.
func post(world: WorldState, settlement: String, side: String, owner: String, item_id: String, qty: int,
		price: float, place: String = "") -> int:
	if not boards.has(settlement) or qty <= 0 or price <= 0.0:
		return 0
	if side == "ask":
		price = maxf(price, price_floor(item_id))
	var board: Dictionary = boards[settlement]
	var order_id := world.ids.next("order")
	(board["orders"] as Array).append({"id": order_id, "side": side, "owner": owner, "item": item_id, "qty": qty,
		"price": price, "place": place, "day": world.clock.day_index()})
	if side == "bid":
		var today: Dictionary = (board["history"] as Array).back()["demand"]
		today[item_id] = int(today.get(item_id, 0)) + qty
	return order_id


## Withdraws an owner's orders on a board (only for one item and side, if given).
func cancel(settlement: String, owner: String, item_id: String = "", side: String = "") -> void:
	if not boards.has(settlement):
		return
	var kept := []
	for order in boards[settlement]["orders"]:
		if order["owner"] == owner and (item_id == "" or order["item"] == item_id) and (side == "" or order["side"] == side):
			continue
		kept.append(order)
	boards[settlement]["orders"] = kept


func orders(settlement: String) -> Array:
	return boards[settlement]["orders"] if boards.has(settlement) else []


## How much an owner still has bid (or asked) for on a board.
func open_qty(settlement: String, owner: String, item_id: String, side: String) -> int:
	var total := 0
	for order in orders(settlement):
		if order["owner"] == owner and order["item"] == item_id and order["side"] == side:
			total += int(order["qty"])
	return total


## What a seller asked yesterday for goods that didn't all sell (0 if they sold, or none were offered).
func unsold_ask(settlement: String, owner: String, item_id: String) -> float:
	var unsold: Dictionary = (boards.get(settlement, {}) as Dictionary).get("unsold", {})
	return float(unsold.get("%s|%s" % [owner, item_id], 0.0))


## Whether anyone's ask for an item went unsold on the board at the last dawn.
func left_unsold(settlement: String, item_id: String) -> bool:
	var unsold: Dictionary = boards.get(settlement, {}).get("unsold", {})
	for k: String in unsold:
		if k.get_slice("|", 1) == item_id:
			return true
	return false


## Items with sell offers on a board right now.
func offered_items(settlement: String) -> Dictionary:
	var out := {}
	for order in orders(settlement):
		if order["side"] == "ask" and int(order["qty"]) > 0:
			out[order["item"]] = true
	return out


# --- Matching -----------------------------------------------------------------------

## Matches every item on a board. Returns the number of deals made.
func match_board(world: WorldState, settlement: String) -> int:
	var item_ids := {}
	for order in orders(settlement):
		item_ids[order["item"]] = true
	var sorted := item_ids.keys()
	sorted.sort()
	var made := 0
	for item_id in sorted:
		made += match_item(world, settlement, item_id)
	return made


## Matches one item on a board, best bid against best ask (earlier orders first at equal
## prices), in whole lots, within the goods at each ask's place and each buyer's free coin.
##
## At dawn (incoming 0) it is a call auction: every deal is struck at one clearing price
## where supply meets demand. With goods left on offer it is the lowest price that clears
## (sellers compete), with buyers left wanting the highest (buyers compete), otherwise
## between. So urgent bids raise prices only when there isn't enough to go round.
## Later in the day an arriving order (incoming = its id) trades only against the standing
## orders, at their prices.
func match_item(world: WorldState, settlement: String, item_id: String, incoming: int = 0) -> int:
	if not boards.has(settlement):
		return 0
	var board: Dictionary = boards[settlement]
	var bids := []
	var asks := []
	for order in board["orders"]:
		if order["item"] == item_id:
			(bids if order["side"] == "bid" else asks).append(order)
	bids.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["price"] > b["price"] or (a["price"] == b["price"] and a["id"] < b["id"]))
	asks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["price"] < b["price"] or (a["price"] == b["price"] and a["id"] < b["id"]))
	var lot := maxi(db.item(item_id).bulk_lot, 1)
	var least := price_floor(item_id)
	# Who trades with whom, and how much.
	var left := {}
	for order in bids + asks:
		left[order["id"]] = int(order["qty"])
	var goods := {}  # "owner|place" -> goods there still unsold
	var funds := {}  # buyer -> free coin not yet spent here (counted at the bid price)
	var pairs := []  # [bid, ask, qty, effective asking price]
	for bid in bids:
		if incoming != 0 and bid["id"] != incoming and not _is_ask(asks, incoming):
			continue
		var buyer := str(bid["owner"])
		if not funds.has(buyer):
			funds[buyer] = float(free_coin(world, buyer))
		for ask in asks:
			if int(left[bid["id"]]) <= 0:
				break
			if incoming != 0 and bid["id"] != incoming and ask["id"] != incoming:
				continue
			if int(left[ask["id"]]) <= 0 or ask["owner"] == buyer:
				continue
			var asking := float(ask["price"])
			var seller_head := head(world, str(ask["owner"]))
			var buyer_head := head(world, buyer)
			if seller_head != null and buyer_head != null:
				if not OpinionSystem.will_trade(world, seller_head, buyer_head):
					continue
				asking *= OpinionSystem.price_factor(world, seller_head, buyer_head)
			asking = maxf(asking, least)  # not even for a friend below the assize
			if float(bid["price"]) < asking:
				continue
			var key := "%s|%s" % [ask["owner"], ask["place"]]
			if not goods.has(key):
				var inv := world.place_inventory(str(ask["place"]))
				goods[key] = inv.count(item_id, str(ask["owner"])) if inv != null else 0
			var qty := mini(mini(int(left[bid["id"]]), int(left[ask["id"]])), int(goods[key])) / lot * lot
			if qty <= 0:
				left[ask["id"]] = 0  # the goods aren't there any more
				continue
			qty = mini(qty, floori(float(funds[buyer]) / (float(bid["price"]) * lot) + 0.000001) * lot)
			if qty <= 0:
				left[bid["id"]] = 0  # can't pay for a lot
				break
			pairs.append([bid, ask, qty, asking])
			left[bid["id"]] = int(left[bid["id"]]) - qty
			left[ask["id"]] = int(left[ask["id"]]) - qty
			goods[key] = int(goods[key]) - qty
			funds[buyer] = float(funds[buyer]) - qty * float(bid["price"])
	# The price.
	var clearing := 0.0
	if incoming == 0 and not pairs.is_empty():
		var marginal_ask := 0.0
		var marginal_bid := INF
		for pair in pairs:
			marginal_ask = maxf(marginal_ask, float(pair[3]))
			marginal_bid = minf(marginal_bid, float(pair[0]["price"]))
		var next_ask := INF
		var next_bid := 0.0
		for ask in asks:
			if int(left[ask["id"]]) > 0:
				next_ask = minf(next_ask, float(ask["price"]))
		for bid in bids:
			if int(left[bid["id"]]) > 0:
				next_bid = maxf(next_bid, float(bid["price"]))
		var lo := maxf(marginal_ask, next_bid)
		var hi := minf(marginal_bid, next_ask)
		if next_ask < INF and next_bid <= 0.0:
			clearing = lo  # goods left over: the sellers' price
		elif next_bid > 0.0 and next_ask == INF:
			clearing = hi  # buyers left over: the buyers' price
		else:
			clearing = (lo + hi) / 2.0
	for pair in pairs:
		var bid: Dictionary = pair[0]
		var ask: Dictionary = pair[1]
		var price: float
		if incoming == 0:
			price = clampf(clearing, float(pair[3]), float(bid["price"]))
		else:
			price = float(pair[3]) if bid["id"] == incoming else float(bid["price"])  # the standing order's price
		_make_deal(world, settlement, item_id, int(pair[2]), price, ask, bid,
			head(world, str(ask["owner"])), head(world, str(bid["owner"])))
	for order in bids + asks:
		order["qty"] = int(left[order["id"]])
	var kept := []
	for order in board["orders"]:
		if int(order["qty"]) > 0:
			kept.append(order)
	board["orders"] = kept
	return pairs.size()


static func _is_ask(asks: Array, order_id: int) -> bool:
	for ask in asks:
		if ask["id"] == order_id:
			return true
	return false


func _make_deal(world: WorldState, settlement: String, item_id: String, qty: int, price: float,
		ask: Dictionary, bid: Dictionary, seller_head: Pawn, buyer_head: Pawn) -> void:
	var seller := str(ask["owner"])
	var buyer := str(bid["owner"])
	var inv := world.place_inventory(str(ask["place"]))
	for s in inv.take(item_id, qty, world.ids, seller):
		s.owner = buyer
		inv.add(s)
	var deal_id := world.ids.next("deal")
	deals[deal_id] = {"id": deal_id, "settlement": settlement, "day": world.clock.day_index(), "item": item_id,
		"qty": qty, "total_f": maxi(roundi(qty * price), 1), "seller": seller, "buyer": buyer,
		"place": ask["place"], "pay_place": pay_place(world, seller, settlement, str(ask["place"])), "paid": false, "collected": 0}
	note_between(world, world.settlement_of_inventory(inv), buyer, item_id, qty)
	var seller_household: Household = world.households.get(Ownership.id_of(seller).to_int()) \
		if Ownership.kind_of(seller) == "household" else null
	if seller_household != null:
		var day := world.clock.day_index()
		seller_household.note_sold(item_id, qty, day, day - HouseholdPlanner.SALES_DAYS)
	var today: Dictionary = (boards[settlement]["history"] as Array).back()
	today["traded"][item_id] = int(today["traded"].get(item_id, 0)) + qty
	today["value"][item_id] = float(today["value"].get(item_id, 0.0)) + qty * price
	if seller_head != null and buyer_head != null:
		OpinionSystem.record_fair_trade(world, seller_head, buyer_head)


## A dev count for the survey (GDD §42's trade check; not part of the state): goods bought by a
## household of one settlement where they lay in the other, on a board or at a counter, in
## world.stats["between"]["from>to"][item] (the carter's grain bought at the hamlet counts as
## the hamlet's sold to the town).
static func note_between(world: WorldState, from_settlement: String, buyer: String, item_id: String, qty: int) -> void:
	if Ownership.kind_of(buyer) != "household" or from_settlement == "":
		return
	var h: Household = world.households.get(Ownership.id_of(buyer).to_int())
	if h == null or h.settlement == from_settlement:
		return
	var between: Dictionary = world.stats.get("between", {})
	var key := "%s>%s" % [from_settlement, h.settlement]
	var items: Dictionary = between.get(key, {})
	items[item_id] = int(items.get(item_id, 0)) + qty
	between[key] = items
	world.stats["between"] = between
	var by_household: Dictionary = world.stats.get("bought_away", {})  # and by household (the burned-barn test)
	var mine: Dictionary = by_household.get(str(h.id), {})
	mine[item_id] = int(mine.get(item_id, 0)) + qty
	by_household[str(h.id)] = mine
	world.stats["bought_away"] = by_household


## Where a seller is paid: their household's home (or, for goods sold on another settlement's
## board, where the goods are: the woodward's woodpile, D45), or for the lord, his officer's home
## in that settlement.
static func pay_place(world: WorldState, owner: String, settlement: String, place: String = "") -> String:
	match Ownership.kind_of(owner):
		"household":
			var h: Household = world.households.get(Ownership.id_of(owner).to_int())
			if h != null and h.settlement != settlement and place != "":
				return place
			return "home:" + Ownership.id_of(owner)
		"faction":
			var ids := world.households.keys()
			ids.sort()
			for household_id in ids:
				var h: Household = world.households[household_id]
				if h.settlement == settlement and (h.role == "reeve" or h.role == "manor"):
					return "home:%d" % h.id
	return ""


## The person who speaks for an owner in trade: a household's first living member, or the lord.
static func head(world: WorldState, owner: String) -> Pawn:
	match Ownership.kind_of(owner):
		"household":
			var h: Household = world.households.get(Ownership.id_of(owner).to_int())
			if h != null:
				for pawn_id in h.member_ids:
					var p: Pawn = world.people[pawn_id]
					if p.alive:
						return p
		"faction":
			var f: Faction = world.factions.get(Ownership.id_of(owner))
			if f != null:
				return world.people.get(f.leader_id)
	return null


# --- Coin ---------------------------------------------------------------------------

## Coin an owner has: a household's in its stores, its people's purses, its cart, and coin
## lent to it and set aside at the lender's (Credit: the loan's bids can be paid at dawn, the
## coin fetched before paying); the lord's wherever his officers keep it.
static func coin_held(world: WorldState, owner: String) -> int:
	match Ownership.kind_of(owner):
		"household":
			var h: Household = world.households.get(Ownership.id_of(owner).to_int())
			if h == null:
				return 0
			var total := h.stores.count("coin", owner)
			for pawn_id in h.member_ids:
				total += (world.people[pawn_id] as Pawn).inventory.count("coin", owner)
			for cart_id in world.carts:
				var cart: Cart = world.carts[cart_id]
				if cart.household_id == h.id:
					total += cart.inventory.count("coin", owner)
			return total + Credit.to_collect_f(world, h)
		"faction":
			var total := 0
			for household_id in world.households:
				total += (world.households[household_id] as Household).stores.count("coin", owner)
			return total
	return 0


## Coin promised in deals not yet paid.
func committed_coin(owner: String) -> int:
	var total := 0
	for deal_id in deals:
		var deal: Dictionary = deals[deal_id]
		if deal["buyer"] == owner and not deal["paid"]:
			total += int(deal["total_f"])
	return total


func free_coin(world: WorldState, owner: String) -> int:
	return coin_held(world, owner) - committed_coin(owner)


# --- Deals ----------------------------------------------------------------------------

## An owner's deals as the buyer, oldest first.
func deals_for(buyer: String) -> Array:
	var out := []
	var ids := deals.keys()
	ids.sort()
	for deal_id in ids:
		if deals[deal_id]["buyer"] == buyer:
			out.append(deals[deal_id])
	return out


## Goods bought but not yet carried home, by item.
func incoming(buyer: String) -> Dictionary:
	var out := {}
	for deal in deals_for(buyer):
		out[deal["item"]] = int(out.get(deal["item"], 0)) + int(deal["qty"]) - int(deal["collected"])
	return out


## The buyer's person pays a deal at the seller's. "" on success, otherwise why not.
func pay(world: WorldState, p: Pawn, deal_id: int) -> String:
	var deal: Dictionary = deals.get(deal_id, {})
	if deal.is_empty():
		return "the deal is off"
	if deal["paid"]:
		return ""
	var place := str(deal["pay_place"])
	if not world.near(p.tile, world.place_tile(place)):
		return "not at " + place
	var buyer := str(deal["buyer"])
	var owed := int(deal["total_f"])
	if p.inventory.count("coin", buyer) < owed:
		return "not enough coin"
	var to := world.place_inventory(place)
	for s in p.inventory.take("coin", owed, world.ids, buyer):
		s.owner = str(deal["seller"])
		to.add(s)
	deal["paid"] = true
	return ""


## The buyer's person carries away as much of a paid deal's goods as they can.
func collect(world: WorldState, p: Pawn, deal_id: int) -> String:
	var deal: Dictionary = deals.get(deal_id, {})
	if deal.is_empty():
		return "the deal is off"
	if not deal["paid"]:
		return "not paid for"
	var place := str(deal["place"])
	if not world.near(p.tile, world.place_tile(place)):
		return "not at " + place
	var inv := world.place_inventory(place)
	var item_id := str(deal["item"])
	var buyer := str(deal["buyer"])
	var there := inv.count(item_id, buyer) if inv != null else 0
	var remaining := mini(int(deal["qty"]) - int(deal["collected"]), there)
	if remaining <= 0:
		_close(deal_id)  # nothing left to collect (it was all taken, or lost)
		return ""
	var unit := db.item(item_id).weight_kg(1)
	var room := p.carry_capacity_kg(db) - p.carried_kg(db)
	var n := mini(remaining, floori(room / unit + 0.000001) if unit > 0.0 else remaining)
	if n <= 0:
		return "too heavy to carry"
	world.move_items(inv, p.inventory, item_id, n, buyer)
	deal["collected"] = int(deal["collected"]) + n
	if int(deal["collected"]) >= int(deal["qty"]) or inv.count(item_id, buyer) == 0:
		_close(deal_id)
	return ""


## Loads a paid deal's goods straight into a cart standing by them (the buyer's person
## by the goods too), as much as the cart has room for. "" or why not.
const CART_REACH_TILES := 3.0


func load_cart(world: WorldState, p: Pawn, deal_id: int, cart: Cart) -> String:
	var deal: Dictionary = deals.get(deal_id, {})
	if deal.is_empty():
		return "the deal is off"
	if not deal["paid"]:
		return "not paid for"
	var place := str(deal["place"])
	var tile := world.place_tile(place)
	if not world.near(p.tile, tile):
		return "not at " + place
	if cart.at == "" or Vector2(cart.tile).distance_to(Vector2(tile)) > CART_REACH_TILES:
		return "the cart isn't here"
	var inv := world.place_inventory(place)
	var item_id := str(deal["item"])
	var buyer := str(deal["buyer"])
	var remaining := mini(int(deal["qty"]) - int(deal["collected"]), inv.count(item_id, buyer) if inv != null else 0)
	if remaining <= 0:
		_close(deal_id)
		return ""
	var unit := db.item(item_id).weight_kg(1)
	var room := Cart.CAPACITY_KG - cart.inventory.weight_kg(db)
	var n := mini(remaining, floori(room / unit + 0.000001) if unit > 0.0 else remaining)
	if n <= 0:
		return "the cart is full"
	world.move_items(inv, cart.inventory, item_id, n, buyer)
	deal["collected"] = int(deal["collected"]) + n
	if int(deal["collected"]) >= int(deal["qty"]) or inv.count(item_id, buyer) == 0:
		_close(deal_id)
	return ""


func _close(deal_id: int) -> void:
	deals.erase(deal_id)
	completed += 1


# --- Dawn ---------------------------------------------------------------------------

## The day's turn of the market, at dawn before households plan: reference prices
## move, yesterday's orders come down, and unpaid deals past DEAL_DAYS lapse.
func dawn(world: WorldState) -> void:
	var day := world.clock.day_index()
	for settlement in settlements():
		var board: Dictionary = boards[settlement]
		var history: Array = board["history"]
		if int(history.back()["day"]) == day:
			continue
		var yesterday: Dictionary = history.back()
		var ref: Dictionary = board["reference"]
		var best_bid := {}
		var best_ask := {}
		for order in board["orders"]:
			var item_id: String = order["item"]
			if order["side"] == "bid":
				best_bid[item_id] = maxf(float(best_bid.get(item_id, 0.0)), float(order["price"]))
			else:
				best_ask[item_id] = minf(float(best_ask.get(item_id, INF)), float(order["price"]))
		var item_ids := ref.keys()
		item_ids.sort()
		for item_id in item_ids:
			var old := float(ref[item_id])
			var target := -1.0
			var traded := int(yesterday["traded"].get(item_id, 0))
			if traded > 0:
				target = float(yesterday["value"][item_id]) / traded
			elif best_bid.has(item_id) and best_ask.has(item_id):
				target = (float(best_bid[item_id]) + float(best_ask[item_id])) / 2.0
			elif best_bid.has(item_id) and float(best_bid[item_id]) > old:
				target = float(best_bid[item_id])
			elif best_ask.has(item_id) and float(best_ask[item_id]) < old:
				target = float(best_ask[item_id])
			if target <= 0.0:
				continue
			var base := db.item(item_id).base_price_per_unit()
			var moved := KEEP_WEIGHT * old + (1.0 - KEEP_WEIGHT) * target
			moved = clampf(moved, old * (1.0 - MAX_DAILY_MOVE), old * (1.0 + MAX_DAILY_MOVE))
			ref[item_id] = clampf(moved, price_floor(item_id), base * MAX_MULT)
		# Sellers left with goods unsold remember what they asked, to ask less next time.
		var unsold := {}
		for order in board["orders"]:
			if order["side"] == "ask" and int(order["qty"]) > 0:
				var k := "%s|%s" % [order["owner"], order["item"]]
				unsold[k] = minf(float(unsold.get(k, INF)), float(order["price"]))
		board["unsold"] = unsold
		board["orders"] = []
		history.append(_history_entry(day, ref))
		while history.size() > HISTORY_DAYS:
			history.pop_front()
	var ids := deals.keys()
	ids.sort()
	for deal_id in ids:
		var deal: Dictionary = deals[deal_id]
		if deal["paid"] or day - int(deal["day"]) < DEAL_DAYS:
			continue
		var inv := world.place_inventory(str(deal["place"]))
		if inv != null:
			for s in inv.take(str(deal["item"]), int(deal["qty"]), world.ids, str(deal["buyer"])):
				s.owner = str(deal["seller"])
				inv.add(s)
		deals.erase(deal_id)
		lapsed += 1


static func _history_entry(day: int, reference: Dictionary) -> Dictionary:
	return {"day": day, "reference": reference.duplicate(), "traded": {}, "value": {}, "demand": {}}


func get_state() -> Dictionary:
	return {"boards": boards, "deals": deals, "completed": completed, "lapsed": lapsed}


func set_state(state: Dictionary) -> void:
	boards = state["boards"]
	deals = state["deals"]
	completed = int(state["completed"])
	lapsed = int(state["lapsed"])
