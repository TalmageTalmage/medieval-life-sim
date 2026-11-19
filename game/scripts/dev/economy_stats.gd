class_name EconomyStats
extends RefCounted
## The economy dashboard's numbers (PLAN dev tools; step 8d), for each settlement: prices,
## stock, production and consumption, coin and population. Read from the world; nothing here
## changes it.
##   Samples: at each midnight WorldState keeps one (sample()): per settlement, who's alive,
##     what its goods are (everything its households, their people and their stations hold,
##     and what lies on its ground), and each household's coin; and the lord's coin.
##   Flows: the ledger notes where each item was made, used or lost (Ledger.places_today, then
##     each closed day's "places"), by the settlement of the inventory it happened in.
##   Prices: the boards' own history (Market.reference_on).

const STAPLES := ["grain", "bread", "firewood"]
const MEALS_PER_PERSON_DAY := 2.0
const FLOW_DAYS := 7


## One day's sample of every settlement (WorldState calls it at midnight).
static func sample(world: WorldState, day: int) -> Dictionary:
	var settlements := {}
	for settlement in Inspector.settlements(world):
		settlements[settlement] = {"alive": 0, "people": 0, "stock": {}, "coin": {}}
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		var h: Household = world.households.get(p.household_id)
		var entry: Dictionary = settlements.get(h.settlement if h != null else world.settlement_at(p.tile), {})
		if entry.is_empty():
			continue
		entry["people"] = int(entry["people"]) + 1
		if p.alive:
			entry["alive"] = int(entry["alive"]) + 1
	for holder in Inspector.holders(world):
		var inv: Inventory = holder["inventory"]
		var entry: Dictionary = settlements.get(world.settlement_of_inventory(inv), {})
		if entry.is_empty():
			continue
		var stock: Dictionary = entry["stock"]
		for stack in inv.stacks:
			stock[stack.item_id] = int(stock.get(stack.item_id, 0)) + stack.quantity
	var household_ids := world.households.keys()
	household_ids.sort()
	for household_id in household_ids:
		var h: Household = world.households[household_id]
		if settlements.has(h.settlement):
			(settlements[h.settlement]["coin"] as Dictionary)[h.id] = Market.coin_held(world, h.owner_key())
	var lord := 0
	for faction_id in world.factions:
		lord += Market.coin_held(world, Ownership.faction(str(faction_id)))
	return {"day": day, "settlements": settlements, "lord_coin": lord}


## The days sampled, oldest first.
static func days(world: WorldState) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s in world.economy_history:
		out.append(int(s["day"]))
	return out


## One number per sampled day for a settlement: "alive", "coin" (its households' coin),
## "meals" (meals its goods would make, seed corn included), "food_days" (those meals at 2 a
## day for its living), or "stock:<item>" (in kg or pieces).
static func series(world: WorldState, settlement: String, metric: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for s in world.economy_history:
		var entry: Dictionary = (s["settlements"] as Dictionary).get(settlement, {})
		out.append(_value(world, entry, metric))
	return out


## A board's price for an item on each sampled day, per kg or piece.
static func price_series(world: WorldState, settlement: String, item_id: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var unit := world.content.item(item_id).units_per_display_unit()
	for day in days(world):
		out.append(world.market.reference_on(settlement, item_id, day) * unit)
	return out


## What a settlement made, used and lost of each item over its last `n` closed days (0: today
## so far): item -> {"made", "used", "lost"}, in base units.
static func flows(world: WorldState, settlement: String, n: int) -> Dictionary:
	var out := {}
	var tallies: Array[Dictionary] = []
	if n <= 0:
		tallies.append(world.ledger.places_today)
	else:
		var history := world.ledger.history
		for i in range(maxi(history.size() - n, 0), history.size()):
			tallies.append(history[i].get("places", {}))
	var names := {Ledger.CREATED: "made", Ledger.CONSUMED: "used", Ledger.DESTROYED: "lost"}
	for tally in tallies:
		for key in tally:
			var bits := str(key).split("|")
			if bits.size() != 3 or bits[0] != settlement:
				continue
			if not out.has(bits[1]):
				out[bits[1]] = {"made": 0, "used": 0, "lost": 0}
			var row: Dictionary = out[bits[1]]
			row[names[bits[2]]] = int(row[names[bits[2]]]) + int(tally[key])
	return out


## The dashboard's table for a settlement (BBCode): who's alive and fed, its goods with this
## week's flows and prices, and its households' coin with this week's change.
static func report(world: WorldState, settlement: String) -> String:
	var lines := PackedStringArray()
	var now := sample(world, world.clock.day_index())
	var entry: Dictionary = (now["settlements"] as Dictionary).get(settlement, {})
	if entry.is_empty():
		return "No settlement called %s." % settlement
	var alive := int(entry["alive"])
	var stock: Dictionary = entry["stock"]
	var meals := HouseholdPlanner.meals_in_goods(world, stock)
	lines.append("[b]%s[/b]   %d of %d living   %d households   their coin %df   food %.0f meals, %.1f days (seed corn included)" % [
		Inspector.title(world, "settlement:" + settlement), alive, int(entry["people"]),
		(entry["coin"] as Dictionary).size(), _sum(entry["coin"]), meals, meals / maxf(alive * MEALS_PER_PERSON_DAY, 1.0)])

	var week := flows(world, settlement, FLOW_DAYS)
	var shown_days := mini(world.ledger.history.size(), FLOW_DAYS)
	var items := {}
	for item_id in stock:
		items[item_id] = true
	for item_id in week:
		items[item_id] = true
	var ids := PackedStringArray(items.keys())
	ids.sort()
	lines.append("")
	lines.append("[b]Goods[/b] (made, used and lost over the last %d day%s)" % [shown_days, "" if shown_days == 1 else "s"])
	lines.append("[table=6][cell][u]item[/u]   [/cell][cell][u]in stock[/u]   [/cell][cell][u]made[/u]   [/cell][cell][u]used[/u]   [/cell][cell][u]lost[/u]   [/cell][cell][u]price[/u][/cell]")
	for item_id in ids:
		var d := world.content.item(item_id)
		var row: Dictionary = week.get(item_id, {"made": 0, "used": 0, "lost": 0})
		var price := ""
		var unit_price := world.market.ref_price(settlement, item_id) * d.units_per_display_unit()
		if world.market.has_board(settlement) and item_id != "coin" and unit_price > 0.0:
			price = "%.2ff" % unit_price
		lines.append("[cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]%s[/cell]" % [
			d.display_name, _qty(d, int(stock.get(item_id, 0))), _qty(d, int(row["made"])), _qty(d, int(row["used"])),
			_qty(d, int(row["lost"])), price])
	lines.append("[/table]")

	lines.append("")
	# The change is between midnights, the same closed days as the goods' flows (once there are
	# enough: the first day has no sample before it).
	var history := world.economy_history
	var span := mini(history.size() - 1, FLOW_DAYS)
	var before := {}
	var after := {}
	if span > 0:
		before = (history[history.size() - 1 - span]["settlements"] as Dictionary).get(settlement, {}).get("coin", {})
		after = (history[history.size() - 1]["settlements"] as Dictionary).get(settlement, {}).get("coin", {})
	lines.append("[b]Coin[/b] (held now%s)" % (", and the change over the last %d day%s to midnight" % [span, "" if span == 1 else "s"]
		if span > 0 else ""))
	var coin: Dictionary = entry["coin"]
	var order := coin.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return int(coin[a]) > int(coin[b]) or (int(coin[a]) == int(coin[b]) and a < b))
	var parts := PackedStringArray()
	for household_id in order:
		var h: Household = world.households[household_id]
		var change := int(after.get(household_id, 0)) - int(before.get(household_id, after.get(household_id, 0)))
		parts.append("%s %df%s" % [h.name, int(coin[household_id]), " (%+d)" % change if change != 0 else ""])
	lines.append(", ".join(parts))
	for faction_id in world.factions:
		var f: Faction = world.factions[faction_id]
		if f.seat == settlement:
			lines.append("%s (the lord's coffer): %df" % [f.display_name, Market.coin_held(world, f.owner_key())])

	var dead := PackedStringArray()
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		var h: Household = world.households.get(p.household_id)
		if not p.alive and h != null and h.settlement == settlement:
			dead.append("%s (%s)" % [p.full_name(), p.death_cause])
	if not dead.is_empty():
		lines.append("")
		lines.append("[b]Died[/b]   " + ", ".join(dead))
	return "\n".join(lines)


static func _value(world: WorldState, entry: Dictionary, metric: String) -> float:
	if entry.is_empty():
		return 0.0
	match metric:
		"alive":
			return float(entry["alive"])
		"coin":
			return float(_sum(entry["coin"]))
		"meals":
			return HouseholdPlanner.meals_in_goods(world, entry["stock"])
		"food_days":
			return HouseholdPlanner.meals_in_goods(world, entry["stock"]) / maxf(float(entry["alive"]) * MEALS_PER_PERSON_DAY, 1.0)
	if metric.begins_with("stock:"):
		var item_id := metric.substr(6)
		return float((entry["stock"] as Dictionary).get(item_id, 0)) / world.content.item(item_id).units_per_display_unit()
	return 0.0


static func _sum(values: Dictionary) -> int:
	var total := 0
	for k in values:
		total += int(values[k])
	return total


static func _qty(d: ItemDef, qty: int) -> String:
	return "-" if qty == 0 else d.format_quantity(qty)
