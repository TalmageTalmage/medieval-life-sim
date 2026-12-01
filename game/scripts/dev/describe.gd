class_name Describe
extends RefCounted
## Plain-text descriptions of what's in the world, for the hover readout and the inspector:
## a tile and everything on it, a person, an animal, the cart, a household's plan and shop,
## a board, and a list of item stacks.


## What's on a tile, for the hover readout.
static func tile_text(world: WorldState, tile: Vector2i) -> String:
	var out := PackedStringArray()
	if world.map.tile_in_bounds(tile):
		out.append(Light.describe(world, tile, world.clock.tick))
	var b := world.building_at(tile)
	if b != null:
		var bdef := world.content.building(b.def_id)
		out.append("Inside the %s (%s, %s walls, %s roof)" % [bdef.display_name.to_lower(), world.ownership.owner_of(b.subject()),
			bdef.wall_material, bdef.roof_material])
	var s := world.station_at(tile)
	if s != null:
		var def := world.content.workstation(s.def_id)
		var line := "%s (%s)" % [def.display_name, world.ownership.owner_of(s.subject())]
		if def.fuel_item != "":
			line += "  fuel %.1f h" % s.fuel_hours
		if not s.batch.is_empty():
			line += "  working: %s" % s.batch["recipe"]
		out.append(line)
		if not s.pile.stacks.is_empty():
			out.append("  pile: " + stacks(world, s.pile))
		for settlement in world.market.settlements():
			if int(world.market.boards[settlement]["station"]) == s.id:
				out.append_array(board_lines(world, settlement))
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.home_tile == tile or (b != null and h.home_rect == b.rect):
			if h.home_tile == tile:
				out.append("The %s household's stores (%s)" % [h.name, h.role])
				out.append("  " + stacks(world, h.stores))
			out.append_array(shop_lines(world, h))
			out.append_array(plan_lines(world, h))
	if world.fires.has(tile):
		var f: Dictionary = world.fires[tile]
		out.append("BURNING (%s): intensity %.2f, about %d minutes of fuel left" % [f["kind"], float(f["intensity"]),
			roundi(int(f["fuel"]) * FireSystem.STEP_TICKS * SimClock.GAME_SECONDS_PER_TICK / 60.0)])
	elif world.burnt.has(tile):
		out.append("Burned out on day %d" % (int(world.burnt[tile]) + 1))
	else:
		var fl := FireSystem.flammability(world, tile)
		if fl > 0.0:
			out.append("Would burn: %s, flammability %.1f" % [FireSystem.kind_at(world, tile), fl])
	if world.dropped_torches.has(tile):
		out.append("A lit torch lies here")
	if b != null and b.burned:
		out.append("The building is burned out")
	if world.trees.has(tile):
		out.append("Tree (%s)" % world.trees[tile]["stage"])
	if world.space_at(tile) == 0 and world.map.get_terrain(tile) == Terrain.FOREST:
		out.append("The lord's forest: %d deer" % world.herd("deer").size())
	if world.deadwood.has(tile):
		out.append("Deadwood: %d bundles" % world.deadwood[tile])
	if world.fields.has(tile):
		var crop: Dictionary = world.crops.get(tile, {})
		var plant := str(crop.get("plant", world.field_plants.get(tile, "wheat")))
		var state := "ploughed" if crop.is_empty() else ("ripe %s" if world.is_ripe(crop) else "growing %s") % plant
		if crop.is_empty() and world.field_plants.has(tile):
			state += ", for %s" % plant
		if not crop.is_empty() and FloraSystem.crop_yield(crop) < 1.0:
			state += " (yield %.0f%% after the dry spell)" % (FloraSystem.crop_yield(crop) * 100.0)
		out.append("Field of %s: %s" % [world.fields[tile], state])
	var g := world.ground_at(tile)
	if g != null:
		out.append("On the ground: " + stacks(world, g))
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		if absi(cart.tile.x - tile.x) <= 1 and absi(cart.tile.y - tile.y) <= 1:
			out.append_array(cart_lines(world, cart))
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.tile == tile:
			out.append(pawn_line(world, p))
	for a in world.animal_list():
		if absi(a.tile.x - tile.x) <= 1 and absi(a.tile.y - tile.y) <= 1:
			out.append(animal_line(world, a))
	return "\n".join(out)


## A wild animal: what it's doing, its health, the herd, and how close an average person can come.
static func animal_line(world: WorldState, a: Animal) -> String:
	var def := world.content.animal(a.def_id)
	var doing: String = {"graze": "grazing", "walk": "wandering", "flee": "running"}.get(a.state, a.state)
	if a.state == "graze" and a.alert_until > world.clock.tick:
		doing = "alert"
	var line := "%s (%s's, one of %d): %s, %.0f/%d HP" % [def.display_name, world.ownership.owner_of(Hunting.FOREST),
		world.herd(a.def_id).size(), doing, a.hp, def.hp]
	if not a.inventory.stacks.is_empty():
		line += ", with %s in it" % stacks(world, a.inventory)
	var light := Light.at(world, a.tile, world.clock.tick)
	return line + "; runs from someone %.1f tiles away (Stealth 0), %.1f (Stealth 5)" % [
		maxf(def.flee_distance, 0.0) * light, maxf(def.flee_distance - 5.0, 0.0) * light]


## The cart: where it is or is going, its next departure, who rides it and its load.
static func cart_lines(world: WorldState, cart: Cart) -> PackedStringArray:
	var out := PackedStringArray()
	var where := "standing at %s" % cart.at if cart.at != "" else "on the road to %s" % cart.heading
	var next := cart.next_departure()
	var leaves := ""
	if not next.is_empty():
		leaves = ", leaves for %s at %02d:%02d" % [next[0], int(next[1]), roundi(fmod(float(next[1]), 1.0) * 60.0)]
	out.append("The %s household's mule cart, %s%s%s" % [(world.households[cart.household_id] as Household).name, where, leaves,
		"" if cart.mule_fed else " (the mule has no straw)"])
	var riders := PackedStringArray()
	for pawn_id in cart.riders():
		var p: Pawn = world.people[pawn_id]
		riders.append(p.given_name + (" (driving)" if pawn_id == cart.driver_id else ""))
	out.append("  Aboard: %s   Load %.0f/%.0f kg: %s" % [", ".join(riders) if not riders.is_empty() else "nobody",
		cart.inventory.weight_kg(world.content), Cart.CAPACITY_KG, stacks(world, cart.inventory) if not cart.inventory.stacks.is_empty() else "empty"])
	if not cart.freight_owed.is_empty():  # the woodward's freight tab (D45)
		var tabs := PackedStringArray()
		var keys := cart.freight_owed.keys()
		keys.sort()
		for key: String in keys:
			var h: Household = world.households.get(Ownership.id_of(key).to_int())
			tabs.append("%s %df" % [h.name if h != null else key, int(cart.freight_owed[key])])
		out.append("  Freight owed: %s" % ", ".join(tabs))
	return out


## A household's plan in a few lines (hover over its home).
static func plan_lines(world: WorldState, h: Household) -> PackedStringArray:
	var out := PackedStringArray()
	var plan := h.plan
	if plan.is_empty() or not plan.has("food"):
		return out
	var food: Dictionary = plan["food"]
	var fuel: Dictionary = plan["fuel"]
	var coin: Dictionary = plan["coin"]
	var above := float(coin.get("wants_above", coin["savings_target"]))
	out.append("  Plan (day %d): food %.1f days (%s ration, until day %d)   fuel %.1f days%s   coin %df, saving for %.0ff%s" % [
		int(plan["day"]) + 1, food["days"], food["ration"], int(plan["day"]) + int(food["horizon_days"]) + 1,
		fuel["days"], " (rationing)" if fuel["ration"] else "", coin["have"], coin["savings_target"],
		", wants beyond %.0ff" % above if world.wants else ""])
	var hunt: Dictionary = plan.get("hunt", {})
	if not hunt.is_empty():
		out.append("  Hunting: the lord's herd %d (hunts above %d), venison %.1f of %.1f kg wanted" % [int(hunt["herd"]),
			HouseholdPlanner.HUNT_ABOVE, int(hunt["venison_g"]) / 1000.0, int(hunt["target_g"]) / 1000.0])
	var agenda := PackedStringArray()
	for entry in plan["agenda"]:
		agenda.append("%s %s %.0f%%" % [entry["task"], entry.get("item", ""), float(entry["priority"]) * 100.0])
	if not agenda.is_empty():
		out.append("  Agenda: " + ", ".join(agenda))
	var orders := PackedStringArray()
	for o in plan["orders"]["buy"]:
		orders.append("buy %s %s (bid x%.2f)" % [world.content.item(o["item"]).format_quantity(o["qty"]), o["item"], o["bid_mult"]])
	for o in plan["orders"]["sell"]:
		orders.append("sell %s %s" % [world.content.item(o["item"]).format_quantity(o["qty"]), o["item"]])
	if not orders.is_empty():
		out.append("  Orders for the board: " + ", ".join(orders))
	var trip: Dictionary = plan.get("trip", {})
	if not trip.is_empty():
		var goods := PackedStringArray()
		for b in trip["buy"]:
			goods.append("%s %s" % [world.content.item(b["item"]).format_quantity(b["qty"]), b["item"]])
		out.append("  Trip to %s's board%s: %s" % [trip["to"], " (done)" if trip["done"] else "", ", ".join(goods)])
	var deals := PackedStringArray()
	for deal in world.market.deals_for(h.owner_key()):
		deals.append("%s %s for %df (%s)" % [world.content.item(deal["item"]).format_quantity(int(deal["qty"]) - int(deal["collected"])),
			deal["item"], deal["total_f"], "paid, to collect" if deal["paid"] else "to pay and collect"])
	if not deals.is_empty():
		out.append("  Bought: " + ", ".join(deals))
	var errands := PackedStringArray()
	for entry in plan.get("shopping", []):
		errands.append("%s %s%s" % [world.content.item(entry["item"]).format_quantity(int(entry["qty"])), entry["item"],
			" (done)" if entry.get("done", false) else ""])
	for order in world.services.orders_of(h.owner_key()):
		var state := "ready" if order["done"] else ("waiting" if Services.can_be_done(world, order) else "to take back unmended")
		errands.append("%s at the smith's (%s)" % [order["item"], state])
	for stack_id in plan.get("repairs", []):
		errands.append("take a worn tool to the smith")
	if not errands.is_empty():
		out.append("  Errands: " + ", ".join(errands))
	var owed := PackedStringArray()
	for o in Obligations.owed(world, h):
		owed.append("%s %df%s" % [o["what"], o["amount_f"], " (overdue)" if o["overdue"] else ""])
	if not owed.is_empty():
		out.append("  Owes the lord: " + ", ".join(owed))
	return out


## A household's shop: open or shut, and what it has for sale at what price.
static func shop_lines(world: WorldState, h: Household) -> PackedStringArray:
	var out := PackedStringArray()
	var goods: Array = Shops.GOODS.get(h.role, [])
	if goods.is_empty() and h.role != "inn":
		return out
	var parts := PackedStringArray()
	for item_id in goods:
		var n := Shops.for_sale(world, h, item_id)
		if n > 0:
			var d := world.content.item(item_id)
			parts.append("%s %s at %.2ff" % [d.format_quantity(n), item_id, Shops.unit_price(world, h, null, item_id) * d.units_per_display_unit()])
	if h.role == "inn":
		parts.append("%d meals at %df" % [maxi(floori(Shops.meals_for_sale(world, h)), 0), Shops.MEAL_PRICE_F])
	out.append("  Shop %s: %s" % ["open" if Shops.is_open(world, h) else "shut", ", ".join(parts) if not parts.is_empty() else "nothing for sale"])
	return out


## A board's prices and orders (hover over the market cross or square).
static func board_lines(world: WorldState, settlement: String) -> PackedStringArray:
	var out := PackedStringArray()
	var market := world.market
	var items := {}
	for order in market.orders(settlement):
		items[order["item"]] = true
	for item_id in ["grain", "bread", "firewood", "charcoal", "plank"]:
		items[item_id] = true
	var sorted := items.keys()
	sorted.sort()
	out.append("  Board of %s (prices per kg or piece):" % settlement)
	for item_id in sorted:
		var d := world.content.item(item_id)
		var unit := d.units_per_display_unit()
		var bid_qty := 0
		var ask_qty := 0
		var best_bid := 0.0
		var best_ask := INF
		for order in market.orders(settlement):
			if order["item"] != item_id:
				continue
			if order["side"] == "bid":
				bid_qty += int(order["qty"])
				best_bid = maxf(best_bid, float(order["price"]))
			else:
				ask_qty += int(order["qty"])
				best_ask = minf(best_ask, float(order["price"]))
		var line := "    %s %.2ff (base %.2f)" % [d.display_name, market.ref_price(settlement, item_id) * unit, d.base_value_f]
		if bid_qty > 0:
			line += "   wanted %s up to %.2ff" % [d.format_quantity(bid_qty), best_bid * unit]
		if ask_qty > 0:
			line += "   offered %s from %.2ff" % [d.format_quantity(ask_qty), best_ask * unit]
		out.append(line)
	return out


static func pawn_line(world: WorldState, p: Pawn) -> String:
	var doing := "idle"
	if not p.actions.is_empty():
		var a: Dictionary = p.actions[0]
		doing = "[%s] %s" % [p.job_kind, a["type"]]
		if a.has("recipe"):
			doing += " " + str(a["recipe"])
		if a.has("end_tick"):
			doing += " (%d min left)" % roundi((int(a["end_tick"]) - world.clock.tick) * SimClock.GAME_SECONDS_PER_TICK / 60.0)
		doing += ", %d more queued" % (p.actions.size() - 1)
	var text := "%s: %s   hunger %.0f  rest %.0f   carrying %s" % [p.full_name(), doing, p.hunger, p.rest, stacks(world, p.inventory)]
	if p.has_lit_torch(world.clock.tick):
		text += "   with a lit torch (%d min left)" % roundi((p.torch_until - world.clock.tick) * SimClock.GAME_SECONDS_PER_TICK / 60.0)
	if p.last_failure != "":
		text += "\n  last problem: " + p.last_failure
	return text


static func stacks(world: WorldState, inv: Inventory) -> String:
	if inv.stacks.is_empty():
		return "nothing"
	var parts := PackedStringArray()
	for stack in inv.stacks:
		var d := world.content.item(stack.item_id)
		var text := "%s %s" % [d.format_quantity(stack.quantity), d.display_name.to_lower()]
		if d.spoil_hours > 0.0:
			text += " (%d%% fresh)" % roundi((1.0 - stack.spoilage) * 100.0)
		parts.append(text)
		if parts.size() >= 8:
			parts.append("...")
			break
	return ", ".join(parts)
