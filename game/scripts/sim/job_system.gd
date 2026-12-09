class_name JobSystem
extends SimSystem
## Carries out each person's queue of actions, every tick (GDD §6: in Phase 1,
## NPCs and the player alike do work as timed actions with skill rolls).
##
## Actions are plain dictionaries, so they save and hash as data:
##   {"type": "move", "to": Vector2i}
##   {"type": "work", "recipe": id, "station": station id (0 for a site), "site": Vector2i, "count": n,
##    "target": stack id (the tool to repair)}
##   {"type": "take", "place": ref, "item": id, "qty": n, "owner": key (optional: only that owner's)}
##                                                               ref: "home:3", "station:12", "ground:40,118"
##   {"type": "drop", "place": ref, "item": id, "qty": n (0 = all)}
##   {"type": "stash", "place": ref}     drop everything the pawn carries that is theirs, except equipment
##   {"type": "trade", "settlement": id, "buy": [{"item", "qty", "price"}]}   at a board: bid, match at
##        once, and go on to pay for and collect whatever was bought (see Market)
##   {"type": "pay", "deal": id}         pay for a deal at the seller's (see Market.pay)
##   {"type": "collect", "deal": id}     carry away a paid deal's goods (see Market.collect)
##   {"type": "buy", "shop": household id, "item": id, "qty": n, "max": farthings per unit}
##                                       buy at a shop's counter (see Shops.buy); "grain": true pays
##                                       for a tool it can't do without in grain if coin falls short (D51)
##                                       "meal": true, food to eat now, not the plan's shopping (D68)
##   {"type": "meal", "inn": household id}   pay for and eat a meal at the inn (timed like eating)
##   {"type": "give", "place": ref, "item": id, "qty": n, "to": owner key}   hand over the
##        household's goods or coin, which become the new owner's (a fee)
##   {"type": "drop_off", "stack": id, "provider": household id}   leave a tool for repair
##   {"type": "collect_repair", "order": id}   take a repaired tool back
##   {"type": "pay_due", "index": n}     pay a due at the collector's (see Obligations)
##   {"type": "ride", "cart": id, "to": settlement, "driver": bool}   ride a cart (see CartSystem); a
##                                       passenger whose cart doesn't leave gets the fare back (D68)
##   {"type": "drive", "cart": id, "to": tile}   drive a standing cart to a door in its settlement
##   {"type": "load", "cart": id, "deal": id}    load a paid deal into a cart at the door (timed)
##   {"type": "carter_buy", "cart": id}  the carter buys at the board where his cart stands
##   {"type": "stall", "settlement": id, "until": hour}   keep a market stall
##   {"type": "dress"}                   change out of worn-out clothes at home
## A drop may carry "share": true, for grain put in the lord's barn: the lord's share is taken.
##   {"type": "eat", "item": id}
##   {"type": "sleep", "until_rest": 0-100}
##   {"type": "fuel", "station": id, "units": n}
##   {"type": "light_torch"}            light a torch at a lit hearth, oven or forge next to you (1 min)
##   {"type": "douse_torch"}            put out the torch in hand (what's left of it is lost)
##   {"type": "alms", "barn": station id, "qty": g}   at the lord's officer's: the household is given
##        that much of the lord's grain in the barn (see Obligations.give_alms)
##   {"type": "steal", "place": ref, "items": {item: qty}}   take someone else's food there, which
##        becomes the household's (the NPC food theft rule, see Theft); fails "watched" if the thief
##        thinks someone sees them and isn't desperate
##   {"type": "repay", "loan": id, "qty": n}   at the lender's home: hand over up to n of the
##        household's coin carried toward a loan (see Credit.repay)
##   {"type": "wage", "hire": id}       at the employer's home after a hired day: be paid (Labour.pay)
## Any action may carry "for": an employer's owner key and "hire": id (Labour): work done for an
## employer is the employer's, and a barn drop's lord's share is taken from the employer's grain.
##   {"type": "set_alight", "tile": Vector2i}   set a tile next to you alight with the lit torch in hand
##   {"type": "throw_water", "tile": Vector2i}  throw the bucket of water you carry on a burning tile
##        within 2 tiles (see FireSystem.throw_water)
##   {"type": "bucket_line", "head": Vector2i, "every": ticks}   stand in a bucket line with your
##        bucket: it brings water to the head of the line once every "every" ticks (see
##        FireSystem.line_throw); done once nothing within reach of the head burns or the alarm ends
##   {"type": "hunt", "animal": id, "until": tick}   stalk an animal with a bow and shoot it
##        until it's dead (see Hunting); gives up at "until", when the light goes or the arrows run out
##   {"type": "wait", "ticks": n}
## If an action can't be done, the rest of the queue is dropped and pawn.last_failure says why,
## unless the action is marked "optional": true, when it's just skipped.
## A take or a drop may name one "stack" by id; a drop may name the "owner" whose goods to put down.
##
## Work is done standing at the station (or within one tile of it) or on the site.
## Inputs come from what the worker carries, the station's pile, and their
## household's stores when working at home. Station outputs go on the station's
## pile; site outputs (logs, firewood, sheaves) into the worker's arms, or onto
## the ground if they can't carry them. A tool loses 1 durability per use.

const WALK_TILES_PER_SECOND := 3.0  # GDD §41
## What the woodward's log drag takes in one load (D72 a): a felled tree's three logs and its bark,
## with the axe. A take marked "drag" may load the one taking it up to this.
const DRAG_KG := 130.0
const DIAGONAL := 1.41421356
const EAT_TICKS := 250  # 15 in-game minutes
const FUEL_TICKS := 33  # 2 in-game minutes
## How long someone waits for a station another person is using (about 36 in-game minutes),
## looking again every 10 ticks.
const MAX_QUEUE_TICKS := 600
const QUEUE_CHECK_TICKS := 10
## How often a sleeper checks whether it's time to get up.
const SLEEP_CHECK_TICKS := 50
const REPAIR_MAX_LOSS := 0.2
## Loading a cart standing at the door: 100 ticks (6 in-game minutes) per 100 kg.
const LOAD_TICKS_PER_KG := 1.0
const REPAIR_RESTORES := 0.5
const LIGHT_TORCH_TICKS := 17  # about an in-game minute
const SET_ALIGHT_TICKS := 1  # 3 seconds (GDD §36)
const THROW_TICKS := 2  # a bucket thrown, about 7 seconds

enum { CONTINUE, DONE, FAILED }


func get_id() -> StringName:
	return &"jobs"


func run(world: WorldState, tick: int) -> void:
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		# Someone in the middle of a timed action is skipped until it can end.
		if tick < p.busy_until or not p.alive or p.actions.is_empty():
			continue
		var a: Dictionary = p.actions[0]
		var result := _step(world, p, a, tick)
		if result == DONE:
			p.actions.pop_front()
		elif result == FAILED:
			if a.get("optional", false):
				p.actions.pop_front()  # worth trying, but the rest of the job goes on without it
				p.job_failed = false
			else:
				abort(world, p)


## Drops the rest of a pawn's queue, freeing any station it was using.
static func abort(world: WorldState, p: Pawn) -> void:
	if not p.actions.is_empty():
		var a: Dictionary = p.actions[0]
		var s: Station = world.stations.get(int(a.get("station", 0)))
		if s != null and s.user_id == p.id:
			s.user_id = 0
		if a["type"] == "sleep":
			p.asleep = false
		if (a["type"] == "ride" and a.has("from")) or (a["type"] == "drive" and a.has("started")):
			CartSystem.alight(world, p)
		if a["type"] == "stall":
			Shops.close_stall(world, p)
	p.actions.clear()
	p.busy_until = 0


func _step(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	match str(a["type"]):
		"move":
			return _move(world, p, a)
		"work":
			return _work(world, p, a, tick)
		"take":
			return _take(world, p, a)
		"drop":
			return _drop(world, p, a)
		"stash":
			return _stash(world, p, a)
		"trade":
			return _trade(world, p, a)
		"pay":
			var problem := world.market.pay(world, p, int(a["deal"]))
			return DONE if problem == "" else _fail(p, problem)
		"collect":
			var problem := world.market.collect(world, p, int(a["deal"]))
			return DONE if problem == "" else _fail(p, problem)
		"buy":
			var shop: Household = world.households.get(int(a["shop"]))
			if shop == null:
				return _fail(p, "no such shop")
			var problem := Shops.buy(world, p, shop, str(a["item"]), int(a["qty"]), float(a["max"]), bool(a.get("grain", false)))
			if problem != "":
				return _fail(p, problem)
			var h: Household = world.households.get(p.household_id)
			if h != null and not a.get("meal", false):  # a meal bought to eat isn't the plan's shopping
				for entry in h.plan.get("shopping", []):
					if entry["item"] == a["item"]:
						entry["done"] = true
			return DONE
		"meal":
			return _meal(world, p, a, tick)
		"give":
			return _give(world, p, a)
		"drop_off":
			var provider: Household = world.households.get(int(a["provider"]))
			if provider == null:
				return _fail(p, "no such smith")
			var problem := world.services.drop_off(world, p, int(a["stack"]), provider)
			return DONE if problem == "" else _fail(p, problem)
		"collect_repair":
			var problem := world.services.collect(world, p, int(a["order"]))
			return DONE if problem == "" else _fail(p, problem)
		"pay_due":
			var h: Household = world.households.get(p.household_id)
			if h == null:
				return _fail(p, "has no household")
			var problem := Obligations.pay(world, p, h, int(a["index"]))
			return DONE if problem == "" else _fail(p, problem)
		"ride":
			return _ride(world, p, a, tick)
		"drive":
			return _drive(world, p, a, tick)
		"load":
			# Loading a cart at the door: 6 in-game minutes for every 100 kg (at least 2).
			var cart: Cart = world.carts.get(int(a["cart"]))
			if cart == null:
				return _fail(p, "no such cart")
			if not a.has("end_tick"):
				var deal: Dictionary = world.market.deals.get(int(a["deal"]), {})
				var kg := world.content.item(str(deal.get("item", "grain"))).weight_kg(int(deal.get("qty", 0)) - int(deal.get("collected", 0)))
				_hold(p, a, tick, maxi(roundi(kg * LOAD_TICKS_PER_KG), 33))
				return CONTINUE
			if tick < int(a["end_tick"]):
				return CONTINUE
			var problem := world.market.load_cart(world, p, int(a["deal"]), cart)
			return DONE if problem == "" else _fail(p, problem)
		"carter_buy":
			var cart: Cart = world.carts.get(int(a["cart"]))
			var h: Household = world.households.get(p.household_id)
			if cart == null or h == null or cart.at == "":
				return _fail(p, "the cart isn't at a stop")
			if not world.near(p.tile, world.market.board_tile(world, cart.at)):
				return _fail(p, "not at the board")
			h.known_boards[cart.at] = {"day": world.clock.day_index(), "offered": world.market.offered_items(cart.at)}
			CarterTrade.bring_news(world, h, cart.at)
			var departure := cart.next_departure()
			if not departure.is_empty():
				h.plan["carter_visit"] = "%d:%s" % [world.clock.day_index(), departure[1]]
			var follow := CarterTrade.buy_here(world, p, h, cart)
			for i in follow.size():
				p.actions.insert(1 + i, follow[i])
			return DONE
		"stall":
			return _stall(world, p, a, tick)
		"dress":
			return _dress(world, p, a)
		"eat":
			return _eat(world, p, a, tick)
		"sleep":
			return _sleep(world, p, a, tick)
		"fuel":
			return _fuel(world, p, a, tick)
		"light_torch":
			return _light_torch(world, p, a, tick)
		"douse_torch":
			p.torch_until = 0
			return DONE
		"hunt":
			return _hunt(world, p, a, tick)
		"alms":
			var problem := Obligations.give_alms(world, p, int(a["barn"]), int(a["qty"]))
			return DONE if problem == "" else _fail(p, problem)
		"steal":
			var stolen := Theft.steal(world, p, str(a["place"]), a["items"])
			return DONE if stolen == "" else _fail(p, stolen)
		"repay":
			var repaid := Credit.repay(world, p, int(a["loan"]), int(a["qty"]))
			return DONE if repaid == "" else _fail(p, repaid)
		"wage":
			var paid := Labour.pay(world, p, int(a["hire"]))
			return DONE if paid == "" else _fail(p, paid)
		"throw_water":
			if not a.has("end_tick"):
				_hold(p, a, tick, THROW_TICKS)
				return CONTINUE
			if tick < int(a["end_tick"]):
				return CONTINUE
			var thrown := FireSystem.throw_water(world, p, a["tile"])
			return DONE if thrown == "" else _fail(p, thrown)
		"bucket_line":
			if _tool(p, "bucket") == null:
				return _fail(p, "no bucket")
			if FireSystem.alarm_near(world, p.tile).is_empty():
				return DONE
			if not a.has("end_tick"):
				_hold(p, a, tick, int(a["every"]))
				return CONTINUE
			if tick < int(a["end_tick"]):
				return CONTINUE
			if FireSystem.line_throw(world, p, a["head"]) != "":
				return DONE
			_hold(p, a, tick, int(a["every"]))
			return CONTINUE
		"set_alight":
			if not a.has("end_tick"):
				_hold(p, a, tick, SET_ALIGHT_TICKS)
				return CONTINUE
			if tick < int(a["end_tick"]):
				return CONTINUE
			var problem := FireSystem.set_alight(world, p, a["tile"])
			return DONE if problem == "" else _fail(p, problem)
		"wait":
			if not a.has("end_tick"):
				_hold(p, a, tick, int(a["ticks"]))
				return CONTINUE
			return DONE if tick >= int(a["end_tick"]) else CONTINUE
		"gather":
			return _gather(world, p, a, tick)
		"feast":
			return _feast(world, p, a, tick)
	return _fail(p, "unknown action " + str(a["type"]))


## A bowl at the lord's feast (D64, Feasts.serve), eaten on the spot.
func _feast(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	if not a.has("end_tick"):
		var problem := Feasts.serve(world, p, world.households.get(int(a["manor"])))
		if problem != "":
			return _fail(p, problem)
		_hold(p, a, tick, EAT_TICKS)
		return CONTINUE
	return DONE if tick >= int(a["end_tick"]) else CONTINUE


## An evening together (D64, HouseholdJobs.Evening): held at the gathering place until the
## evening ends ("until"); then this person's opinion of each other one there rises.
func _gather(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	if not a.has("end_tick"):
		_hold(p, a, tick, maxi(int(a["until"]) - tick, 0))
		return CONTINUE
	if tick < int(a["end_tick"]):
		return CONTINUE
	OpinionSystem.evening_together(world, p, int(a["until"]), a["spot"])
	return DONE


## Starts a timed action: it ends `ticks` from now, and the pawn isn't visited before then.
static func _hold(p: Pawn, a: Dictionary, tick: int, ticks: int) -> void:
	a["end_tick"] = tick + ticks
	p.busy_until = tick + ticks


static func _fail(p: Pawn, reason: String) -> int:
	p.last_failure = reason
	p.job_failed = true
	return FAILED


static func near(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


# --- Walking ---------------------------------------------------------------------------

func _move(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var to: Vector2i = a["to"]
	if p.tile == to:
		p.move_progress = 0.0
		return DONE
	if not a.has("path"):
		var path := world.find_path(p.tile, to)
		if path.is_empty():
			return _fail(p, "no way to %s" % to)
		a["path"] = path
		a["i"] = 1
	var path: Array = a["path"]
	var budget := WALK_TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS * p.speed_factor()
	while budget > 0.0 and int(a["i"]) < path.size():
		var next: Vector2i = path[a["i"]]
		var step := DIAGONAL if (next.x != p.tile.x and next.y != p.tile.y) else 1.0
		var cost := step * world.pathfinder().cost_at(next) * _rain_cost(world, next)
		var needed := (1.0 - p.move_progress) * cost
		p.move_next = next
		if budget >= needed:
			budget -= needed
			p.tile = next
			p.move_progress = 0.0
			a["i"] = int(a["i"]) + 1
		else:
			p.move_progress += budget / cost
			budget = 0.0
	if int(a["i"]) >= path.size():
		p.move_progress = 0.0
		return DONE
	return CONTINUE


## Walking on dirt outdoors is slower while it rains (GDD §38).
static func _rain_cost(world: WorldState, tile: Vector2i) -> float:
	if not world.weather.is_raining(world.clock.tick) or world.building_at(tile) != null:
		return 1.0
	return Weather.RAIN_DIRT_COST if Terrain.is_dirt(world.map.get_terrain(tile)) else 1.0


# --- Work --------------------------------------------------------------------------------

func _work(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var r := world.content.recipe(str(a["recipe"]))
	if r == null:
		return _fail(p, "unknown recipe " + str(a["recipe"]))
	var station: Station = world.stations.get(int(a.get("station", 0)))
	if not a.has("end_tick"):
		var problem := check_work(world, p, a, r)
		if problem != "":
			if station != null and station.user_id != 0 and station.user_id != p.id \
					and int(a.get("waited", 0)) < MAX_QUEUE_TICKS:
				a["waited"] = int(a.get("waited", 0)) + QUEUE_CHECK_TICKS
				p.busy_until = tick + QUEUE_CHECK_TICKS
				return CONTINUE  # someone else is using it: wait our turn
			if int(a.get("done_rounds", 0)) > 0:
				return DONE  # did some rounds, then ran out: that's fine
			return _fail(p, problem)
		if station != null:
			station.user_id = p.id
		var ticks := WorkRules.work_ticks(r, _skill_level(p, r), p.speed_factor())
		# In the dark, work is slower and a little worse (GDD §4): a torch or a fire nearby helps.
		if Light.at(world, p.tile, tick) < WorkRules.DARK_BELOW:
			a["dark"] = true
			ticks = roundi(ticks * WorkRules.DARK_WORK_MULT)
			world.stats["dark_work_rounds"] = int(world.stats.get("dark_work_rounds", 0)) + 1
		else:
			a.erase("dark")
		_hold(p, a, tick, ticks)
		return CONTINUE
	if tick < int(a["end_tick"]):
		return CONTINUE
	if station != null and station.user_id == p.id:
		station.user_id = 0
	var problem := _finish_work(world, p, a, r, tick)
	if problem != "":
		return _fail(p, problem)
	a.erase("end_tick")
	a["done_rounds"] = int(a.get("done_rounds", 0)) + 1
	a["count"] = int(a.get("count", 1)) - 1
	return CONTINUE if int(a["count"]) > 0 else DONE


static func _skill_level(p: Pawn, r: RecipeDef) -> int:
	return p.skill_level(r.skill) if r.skill != "" else WorkRules.UNSKILLED_LEVEL


## "" if the pawn can start this work now, otherwise why not.
static func check_work(world: WorldState, p: Pawn, a: Dictionary, r: RecipeDef) -> String:
	var day := world.clock.day_index()
	var station: Station = world.stations.get(int(a.get("station", 0)))
	if station != null:
		var def := world.content.workstation(station.def_id)
		if not r.stations.has(station.def_id):
			return "%s can't be done at a %s" % [r.display_name, def.display_name]
		if not world.near(p.tile, station.tile):
			return "not at the %s" % def.display_name
		if station.user_id != 0 and station.user_id != p.id:
			return "the %s is in use" % def.display_name
		if not station.batch.is_empty() and not _adds_a_load(station, def, a, r):
			return "the %s is still busy" % def.display_name
		if r.needs_lit_station and not station.is_lit(def):
			return "the %s isn't lit" % def.display_name
		if not world.ownership.check_use(world, p, station.subject(), day)["allowed"]:
			return "may not use the %s" % def.display_name
	elif r.site != "":
		var site: Vector2i = a.get("site", p.tile)
		var problem := _check_site(world, p, r, site)
		if problem != "":
			return problem
	elif not r.stations.is_empty():
		return "%s needs a station" % r.display_name
	if r.tool != "" and _work_tool(world, p, r.tool) == null and tool_needed(world, r):
		return "needs a working %s" % world.content.item(r.tool).display_name.to_lower()
	for item_id in r.inputs:
		if available(world, p, a, item_id) < r.inputs[item_id]:
			return "not enough %s" % world.content.item(item_id).display_name.to_lower()
	if r.effect == "repair_tool":
		var target := _repair_target(world, p, a)
		if target == null or target.max_durability <= 0:
			return "nothing to repair"
	return ""


## Whether a round of work adds a load to the batch the same action began at a station that
## takes several (WorkstationDef.batch_loads).
static func _adds_a_load(station: Station, def: WorkstationDef, a: Dictionary, r: RecipeDef) -> bool:
	return a.get("loading", false) and str(station.batch.get("recipe", "")) == r.id \
		and int(station.batch.get("loads", 1)) < def.batch_loads


static func _check_site(world: WorldState, p: Pawn, r: RecipeDef, site: Vector2i) -> String:
	match r.site:
		"tree":
			if not world.trees.has(site) or world.trees[site]["stage"] != "mature":
				return "no mature tree there"
			if not world.near(p.tile, site):
				return "not at the tree"
		"deadwood":
			if int(world.deadwood.get(site, 0)) <= 0:
				return "no deadwood there"
			if not world.near(p.tile, site):
				return "not at the deadwood"
		"field":
			if not world.fields.has(site) or world.crops.has(site):
				return "not an empty field tile"
			if p.tile != site:
				return "not on the field tile"
			var plant := world.content.plant(r.plant)
			if not plant.sow_seasons.has(world.clock.season()):
				return "not the season for sowing"
			if not world.ownership.belongs_to(p, str(world.fields[site])):
				return "not their field"
		"ripe_crop":
			if not world.crops.has(site) or str(world.crops[site]["plant"]) != r.plant or not world.is_ripe(world.crops[site]):
				return "nothing ripe there"
			if p.tile != site:
				return "not on the field tile"
		"stream":
			if p.tile != site or not _beside_water(world, site):
				return "not at the water's edge"
	return ""


static func _beside_water(world: WorldState, tile: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if world.map.get_terrain(tile + Vector2i(dx, dy)) == Terrain.WATER:
				return true
	return false


## Inventories a worker can draw inputs from: what they carry, the station's pile,
## and their household's stores when at home.
static func sources(world: WorldState, p: Pawn, a: Dictionary) -> Array[Inventory]:
	var out: Array[Inventory] = [p.inventory]
	var station: Station = world.stations.get(int(a.get("station", 0)))
	if station != null:
		out.append(station.pile)
	var h: Household = world.households.get(p.household_id)
	if h != null and h.is_at_home(p.tile):
		out.append(h.stores)
	return out


## How much of an item the worker can lawfully use from their sources. Work done for an employer
## ("for", Labour) uses only the employer's goods.
static func available(world: WorldState, p: Pawn, a: Dictionary, item_id: String) -> int:
	var day := world.clock.day_index()
	var only := str(a.get("for", ""))
	var total := 0
	for inv in sources(world, p, a):
		for stack in inv.stacks:
			if stack.item_id == item_id and (only == "" or stack.owner == only) \
					and world.ownership.check_take(world, p, stack, day)["allowed"]:
				total += stack.quantity
	return total


static func _consume(world: WorldState, p: Pawn, a: Dictionary, item_id: String, qty: int, cause: String) -> int:
	var day := world.clock.day_index()
	var only := str(a.get("for", ""))
	var remaining := qty
	for inv in sources(world, p, a):
		for stack in inv.stacks.duplicate():
			if remaining <= 0:
				return 0
			if stack.item_id != item_id or (only != "" and stack.owner != only) \
					or not world.ownership.check_take(world, p, stack, day)["allowed"]:
				continue
			var n := mini(remaining, stack.quantity)
			world.consume_items(inv, stack, n, cause)
			remaining -= n
	return remaining


static func _tool(p: Pawn, tool_id: String) -> ItemStack:
	for stack in p.inventory.stacks:
		if stack.item_id == tool_id and stack.durability > 0:
			return stack
	return null


## Whether a recipe's tool is needed to do it: always, but a pot only while WorldState.pots_needed
## is on (D40); without it, pottage is cooked in the pot if there is one (and wears it), or without.
static func tool_needed(world: WorldState, r: RecipeDef) -> bool:
	return r.tool != "pot" or world.pots_needed


## The tool for a piece of work: one the worker carries, or, at home, one of the household's
## kept there (the pot by the hearth, D39), so nobody carries off the household's only pot.
static func _work_tool(world: WorldState, p: Pawn, tool_id: String) -> ItemStack:
	var carried := _tool(p, tool_id)
	if carried != null:
		return carried
	var h: Household = world.households.get(p.household_id)
	if h == null or not h.is_at_home(p.tile):
		return null
	# The most worn usable one first (a shop's best are kept for sale: the smith cooks in its old pot).
	var best: ItemStack = null
	for stack in h.stores.stacks:
		if stack.item_id == tool_id and stack.durability > 0 and stack.owner == h.owner_key():
			if best == null or stack.durability < best.durability or (stack.durability == best.durability and stack.id < best.id):
				best = stack
	return best


static func _repair_target(world: WorldState, p: Pawn, a: Dictionary) -> ItemStack:
	var target_id := int(a.get("target", 0))
	for inv in sources(world, p, a):
		var s := inv.find(target_id)
		if s != null:
			return s
	return null


## Uses the inputs, makes the outputs and applies the effect. "" on success.
func _finish_work(world: WorldState, p: Pawn, a: Dictionary, r: RecipeDef, tick: int) -> String:
	var problem := check_work(world, p, a, r)  # things may have changed while working
	if problem != "":
		return problem
	var day := world.clock.day_index()
	var station: Station = world.stations.get(int(a.get("station", 0)))
	var site: Vector2i = a.get("site", p.tile)
	var cause := "recipe:" + r.id
	# Rights: work on someone else's land without the right is still done, unlawfully.
	# Work done for an employer (Labour) is the employer's.
	var owner := str(a.get("for", p.owner_key()))
	if a.has("hire"):
		Labour.note_work(world, int(a["hire"]))
	if r.site != "" and r.required_right != "":
		var subject := world.site_subject(r.site, site)
		var verdict := world.ownership.check_recipe(world, p, r, subject, day)
		if not verdict["allowed"]:
			owner = world.ownership.owner_of(subject)  # the goods stay the lord's: stolen
			world.record_crime(p, verdict["crime"], subject)
	elif r.site == "ripe_crop":
		owner = str(world.crops[site]["owner"])
		if not world.ownership.belongs_to(p, owner) and str(a.get("for", "")) != owner:
			world.record_crime(p, "theft", "field", {"victim": owner})
	for item_id in r.inputs:
		_consume(world, p, a, item_id, r.inputs[item_id], cause)
	# A crop hurt by the weather gives its harvest only with a chance equal to its yield.
	var outputs: Dictionary = r.outputs
	if r.site == "ripe_crop" and world.rng.stream("harvest").randf() >= FloraSystem.crop_yield(world.crops[site]):
		outputs = {}
	var quality := ItemStack.NO_QUALITY
	for item_id in outputs:
		if world.content.item(item_id).has_quality:
			var value := WorkRules.quality_value(_skill_level(p, r), WorkRules.roll(world.rng.stream("work")))
			if a.get("dark", false):
				value -= WorkRules.DARK_QUALITY_PENALTY
			quality = WorkRules.quality_tier(value)
			break
	if r.tool != "":
		var used := _work_tool(world, p, r.tool)  # none: a pot not needed (D40), cooked without one
		if used != null:
			used.durability -= 1
			if used.durability <= 0 and world.content.item(used.item_id).breaks:
				# Worn out, a pot breaks (D39): thrown away, wherever it was.
				var inv := p.inventory if p.inventory.find(used.id) != null else (world.households[p.household_id] as Household).stores
				world.destroy_items(inv, used, 1, "broken")
	if r.skill != "":
		p.gain_skill_xp(world.content.skill(r.skill), WorkRules.xp_for(r), r.difficulty, day,
			p.trait_multiplier(world.content, "xp_mult"))
	if r.wait_hours > 0.0 and station != null:
		# Another load into the batch this action began (the smokehouse takes several):
		# the batch finishes wait_hours after the last one, as good as its worst load.
		var loads := 1 if station.batch.is_empty() else int(station.batch.get("loads", 1)) + 1
		if loads > 1 and quality != ItemStack.NO_QUALITY:
			quality = mini(quality, int(station.batch.get("quality", quality)))
		station.batch = {"recipe": r.id, "done_tick": tick + SimClock.hours_to_ticks(r.wait_hours), "owner": owner,
			"quality": quality, "loads": loads}
		a["loading"] = true
	else:
		for item_id in outputs:
			var q := quality if world.content.item(item_id).has_quality else ItemStack.NO_QUALITY
			var qty: int = outputs[item_id]
			# At the lord's mill or oven, the tenant baker keeps his fee in kind.
			var fee := Services.tenant_fee(world, p, station, r.id, qty)
			if not fee.is_empty():
				world.create_items(station.pile, item_id, int(fee[1]), str(fee[0]), cause, q, p, station.tile)
				qty -= int(fee[1])
			_put_output(world, p, station, item_id, qty, owner, cause, q)
	_apply_effect(world, p, a, r, site, day)
	return ""


static func _put_output(world: WorldState, p: Pawn, station: Station, item_id: String, qty: int, owner: String,
		cause: String, quality: int) -> void:
	if station != null:
		# Work at a station in your own home (hearth, table) goes straight into the household's stores.
		var h: Household = world.households.get(p.household_id)
		if h != null and station.household_id == h.id and h.is_at_home(station.tile) and owner == h.owner_key():
			world.create_items(h.stores, item_id, qty, owner, cause, quality, p, station.tile)
		else:
			world.create_items(station.pile, item_id, qty, owner, cause, quality, p, station.tile)
		return
	var d := world.content.item(item_id)
	var unit := d.weight_kg(1)
	var room := p.carry_capacity_kg(world.content) - p.carried_kg(world.content)
	var carry := clampi(floori(room / unit + 0.000001) if unit > 0.0 else qty, 0, qty)
	if carry > 0:
		world.create_items(p.inventory, item_id, carry, owner, cause, quality, p)
	if qty - carry > 0:
		world.create_items(world.ground_at(p.tile, true), item_id, qty - carry, owner, cause, quality, p)


static func _apply_effect(world: WorldState, p: Pawn, a: Dictionary, r: RecipeDef, site: Vector2i, day: int) -> void:
	match r.effect:
		"fell_tree":
			# Coppice (D72 a): the stump sprouts again, a sapling where the tree stood.
			world.trees[site] = {"stage": "sapling", "since": day}
		"remove_deadwood":
			var left := int(world.deadwood.get(site, 0)) - 1
			if left <= 0:
				world.deadwood.erase(site)
			else:
				world.deadwood[site] = left
		"sow":
			world.crops[site] = {"plant": r.plant, "sown_day": day, "owner": str(world.fields[site])}
		"harvest":
			world.crops.erase(site)
		"repair_tool":
			var target := _repair_target(world, p, a)
			target.max_durability = roundi(target.max_durability * (1.0 - REPAIR_MAX_LOSS))
			target.durability = mini(target.durability + roundi(target.max_durability * REPAIR_RESTORES), target.max_durability)
			world.services.repaired(target.id)
			Shops.count_sale(world, "repair", 1)  # a dev count for the survey


# --- Carrying, eating, sleeping, fuelling ---------------------------------------------------

func _take(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var place := str(a["place"])
	var from := world.place_inventory(place)
	if from == null or not world.near(p.tile, world.place_tile(place)):
		return _fail(p, "not at " + place)
	var item_id := str(a["item"])
	var d := world.content.item(item_id)
	var unit := d.weight_kg(1)
	var room := p.carry_capacity_kg(world.content) - p.carried_kg(world.content)
	if a.get("drag", false):  # the woodward's log drag (D72 a): a tree's logs home in one load
		room = maxf(room, DRAG_KG - p.carried_kg(world.content))
	var limit := mini(int(a["qty"]), floori(room / unit + 0.000001) if unit > 0.0 else int(a["qty"]))
	var day := world.clock.day_index()
	var moved := 0
	var only_owner := str(a.get("owner", ""))
	var only_stack := int(a.get("stack", 0))
	for stack in from.stacks.duplicate():
		if moved >= limit:
			break
		if stack.item_id != item_id or (only_owner != "" and stack.owner != only_owner) \
				or (only_stack != 0 and stack.id != only_stack) \
				or not world.ownership.check_take(world, p, stack, day)["allowed"]:
			continue
		if only_stack != 0:
			from.remove_stack(stack)
			p.inventory.add(stack)
			moved += stack.quantity
			continue
		moved += world.move_items(from, p.inventory, item_id, mini(limit - moved, stack.quantity), stack.owner)
	_tidy_ground(world, place)
	if moved == 0:
		return _fail(p, "nothing to take" if limit > 0 else "too heavy to carry")
	if a.has("seed_corn"):  # a starving household's seed corn, fetched to eat (a dev count, not state)
		world.stats["seed_eaten_g"] = int(world.stats.get("seed_eaten_g", 0)) + mini(moved, int(a["seed_corn"]))
	return DONE


func _drop(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var place := str(a["place"])
	if not world.near(p.tile, world.place_tile(place)):
		return _fail(p, "not at " + place)
	var to := world.place_inventory(place, true)
	var item_id := str(a["item"])
	if a.has("stack"):
		var one := p.inventory.find(int(a["stack"]))
		if one == null:
			return _fail(p, "not carrying that " + item_id)
		p.inventory.remove_stack(one)
		to.add(one)
		p.forget_missing_equipment()
		return DONE
	var qty := int(a["qty"])
	if qty <= 0:
		qty = p.inventory.count(item_id, str(a.get("owner", "")))
	var moved := world.move_items(p.inventory, to, item_id, qty, str(a.get("owner", "")))
	p.forget_missing_equipment()
	if moved > 0 and a.has("hire"):  # a carrier's load set down is the day's work (D62)
		Labour.note_work(world, int(a["hire"]))
	if moved > 0 and a.get("share", false):
		Obligations.lords_share(world, p, place, moved, str(a.get("for", "")))
	return DONE if moved > 0 else _fail(p, "carrying no " + item_id)


## Hands over the household's (or the pawn's own) goods at a place to a new owner.
func _give(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var place := str(a["place"])
	if not world.near(p.tile, world.place_tile(place)):
		return _fail(p, "not at " + place)
	var item_id := str(a["item"])
	var qty := int(a["qty"])
	var key := p.owner_key()
	if p.inventory.count(item_id, key) < qty:
		return _fail(p, "hasn't got %d %s" % [qty, item_id])
	Shops._hand_over(world, p.inventory, world.place_inventory(place, true), item_id, qty, key, str(a["to"]))
	return DONE


## Rides a cart: boards it where it stands (as its driver, or paying the fare) and stays
## aboard until it stands at "to" (the driver: the next stop). A passenger whose cart
## still hasn't left an hour after its time gets off again.
const RIDE_CHECK_TICKS := 10
const RIDE_GIVE_UP_HOURS := 1.0


func _ride(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var cart: Cart = world.carts.get(int(a["cart"]))
	if cart == null:
		return _fail(p, "no such cart")
	if not a.has("from"):
		var departure := cart.next_departure()
		if departure.is_empty():
			return _fail(p, "no more carts today")
		if not a.has("to"):
			a["to"] = departure[0]
		if str(departure[0]) != str(a["to"]):
			return _fail(p, "the cart isn't going there")
		var paying := not bool(a.get("driver", false)) and p.household_id != cart.household_id \
			and not cart.riders().has(p.id)
		var problem := CartSystem.board(world, p, cart, bool(a.get("driver", false)))
		if problem != "":
			return _fail(p, problem)
		if paying:
			a["fare"] = Cart.FARE_F
		a["from"] = cart.at
		a["give_up"] = world.clock.day_index() * SimClock.TICKS_PER_DAY \
			+ SimClock.hours_to_ticks(float(departure[1]) + RIDE_GIVE_UP_HOURS)
		p.busy_until = tick + RIDE_CHECK_TICKS
		return CONTINUE
	if cart.at == str(a["to"]):
		CartSystem.alight(world, p)
		return DONE
	if cart.at == str(a["from"]) and not a.get("driver", false) and tick >= int(a["give_up"]):
		CartSystem.alight(world, p)
		CartSystem.refund(world, p, cart, int(a.get("fare", 0)))  # the fare back (D68 a)
		return _fail(p, "the cart didn't leave")
	p.busy_until = tick + RIDE_CHECK_TICKS
	return CONTINUE


## Drives a standing cart (as its driver) to a spot in the settlement it's in, such as a
## seller's door to load it, and gets down when it's there (see CarterTrade).
func _drive(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var cart: Cart = world.carts.get(int(a["cart"]))
	if cart == null:
		return _fail(p, "no such cart")
	var to: Vector2i = a["to"]
	if not a.has("started"):
		if cart.at == "":
			return _fail(p, "the cart is on the road")
		if cart.driver_id != 0 and cart.driver_id != p.id:
			return _fail(p, "someone else is driving")
		if not world.near(p.tile, cart.tile):
			return _fail(p, "not at the cart")
		if cart.tile == to:
			return DONE
		cart.driver_id = p.id
		if not CartSystem.move_to(world, cart, to):
			cart.driver_id = 0
			return _fail(p, "no way there for the cart")
		a["started"] = true
		p.busy_until = tick + RIDE_CHECK_TICKS
		return CONTINUE
	if cart.at != "":
		CartSystem.alight(world, p)
		p.tile = cart.tile
		return DONE
	p.busy_until = tick + RIDE_CHECK_TICKS
	return CONTINUE


## Keeps a market stall (Shops): registers it, then stands at it until the hour given or
## until there's nothing left to sell, checking now and then.
const STALL_CHECK_TICKS := 50


func _stall(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var settlement := str(a["settlement"])
	if not a.has("open"):
		var problem := Shops.open_stall(world, p, settlement)
		if problem != "":
			return _fail(p, problem)
		a["open"] = true
	if world.clock.hour_of_day() >= float(a["until"]) or Shops.stall_stock(world, p) <= 0:
		Shops.close_stall(world, p)
		return DONE
	p.busy_until = tick + STALL_CHECK_TICKS
	return CONTINUE


## At home: changes worn-out clothes for new ones from the stores (the old are thrown away).
func _dress(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var h: Household = world.households.get(p.household_id)
	if h == null or not h.is_at_home(p.tile) and not world.near(p.tile, h.home_tile):
		return _fail(p, "not at home")
	var changed := 0
	for old in p.worn_clothing():
		if old.durability > 0:
			continue
		for stack in h.stores.stacks:
			if stack.item_id == old.item_id and stack.durability > 0 and world.ownership.belongs_to(p, stack.owner):
				h.stores.remove_stack(stack)
				p.inventory.add(stack)
				p.equip(stack, world.content)
				p.unequip(old.id)
				world.destroy_items(p.inventory, old, 1, "worn out")
				changed += 1
				break
	return DONE if changed > 0 else _fail(p, "nothing to change into")


## A meal at the inn: served and paid for at the start, eaten over a quarter hour.
func _meal(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var inn: Household = world.households.get(int(a["inn"]))
	if inn == null:
		return _fail(p, "no such inn")
	if not a.has("end_tick"):
		var problem := Shops.serve_meal(world, p, inn)
		if problem != "":
			return _fail(p, problem)
		var h: Household = world.households.get(p.household_id)
		if h != null and int(h.plan.get("comforts", {}).get("inn_meals", 0)) > 0:
			h.plan["comforts"]["inn_meals"] = int(h.plan["comforts"]["inn_meals"]) - 1
		_hold(p, a, tick, EAT_TICKS)
		return CONTINUE
	return DONE if tick >= int(a["end_tick"]) else CONTINUE


## Puts down everything the pawn carries that belongs to them or their household,
## except things worn or held (tools, clothes, buckets). Done even if there's nothing.
func _stash(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var place := str(a["place"])
	if not world.near(p.tile, world.place_tile(place)):
		return _fail(p, "not at " + place)
	var to := world.place_inventory(place, true)
	var employer := str(a.get("for", ""))  # a hand also puts away what's the employer's
	for stack in p.inventory.stacks.duplicate():
		if world.content.item(stack.item_id).slot != ItemDef.Slot.NONE \
				or not (world.ownership.belongs_to(p, stack.owner) or (employer != "" and stack.owner == employer)):
			continue
		p.inventory.remove_stack(stack)
		to.add(stack)
	p.forget_missing_equipment()
	return DONE


## At a board: posts the household's bids, matches them at once, and puts paying for
## and collecting each deal next in the queue. Bids are kept within the coin carried.
## Seeing the board, the household learns its prices and what is on offer there.
func _trade(world: WorldState, p: Pawn, a: Dictionary) -> int:
	var settlement := str(a["settlement"])
	var market := world.market
	if not market.has_board(settlement) or not world.near(p.tile, market.board_tile(world, settlement)):
		return _fail(p, "not at the board")
	var h: Household = world.households.get(p.household_id)
	if a.has("for") and Ownership.kind_of(str(a["for"])) == "household":  # a hand trading for an employer
		h = world.households.get(Ownership.id_of(str(a["for"])).to_int())
	if h == null:
		return _fail(p, "has no household to trade for")
	var key := h.owner_key()
	h.known_boards[settlement] = {"day": world.clock.day_index(), "offered": market.offered_items(settlement)}
	if h.plan.has("trip"):
		h.plan["trip"]["done"] = true
	if a.has("hire"):  # a hauler's trip is the day's work, paid like any other (Labour.pay)
		Labour.note_work(world, int(a["hire"]))
	var purse := p.inventory.count("coin", key)
	var follow_up := []
	for order in a.get("buy", []):
		var item_id := str(order["item"])
		var lot := maxi(world.content.item(item_id).bulk_lot, 1)
		var price := float(order["price"])
		var lots := mini(int(order["qty"]) / lot, floori(purse / (price * lot) + 0.000001))
		if lots <= 0:
			continue
		if settlement != h.settlement:
			market.cancel(h.settlement, key, item_id, "bid")  # don't buy it twice
		var before := {}
		for deal in market.deals_for(key):
			before[deal["id"]] = true
		var order_id := market.post(world, settlement, "bid", key, item_id, lots * lot, price)
		market.match_item(world, settlement, item_id, order_id)
		var bought := 0
		for deal in market.deals_for(key):
			if before.has(deal["id"]):
				continue
			purse -= int(deal["total_f"])
			bought += int(deal["qty"])
			follow_up.append(JobScripts.go(world.place_tile(str(deal["pay_place"]))))
			follow_up.append({"type": "pay", "deal": deal["id"]})
			follow_up.append(JobScripts.go(world.place_tile(str(deal["place"]))))
			follow_up.append({"type": "collect", "deal": deal["id"]})
		# Not all of it on the board: try a shop here for the rest (not for an employer: what a
		# shop sells is the buyer's own).
		var rest := int(order["qty"]) - bought
		if rest > 0 and not a.has("for"):
			for shop in Shops.sellers(world, settlement, item_id):
				if shop != h and Shops.for_sale(world, shop, item_id, settlement) > 0:
					follow_up.append(JobScripts.go(Shops.counter_tile(world, shop, settlement)))
					follow_up.append({"type": "buy", "shop": shop.id, "item": item_id, "qty": rest,
						"max": price * Shops.RETAIL_MARKUP, "optional": true})
					break
	# Offers: what the household has to sell of each listed good (the carter, after unloading).
	for item_id in a.get("sell", []):
		market.cancel(settlement, key, str(item_id), "ask")
		var asks := []
		HouseholdPlanner._ask(world, h, asks, str(item_id), CarterTrade.for_sale(world, h, str(item_id)))
		for o in asks:
			var ask_id := market.post(world, settlement, "ask", key, str(o["item"]), int(o["qty"]), float(o["price"]), str(o["place"]))
			market.match_item(world, settlement, str(item_id), ask_id)
	for i in follow_up.size():
		if a.has("for"):  # paying for and collecting what was bought for the employer
			follow_up[i]["for"] = a["for"]
			if a.has("hire"):
				follow_up[i]["hire"] = a["hire"]
		p.actions.insert(1 + i, follow_up[i])
	return DONE


func _eat(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var item_id := str(a["item"])
	var d := world.content.item(item_id)
	if d == null or d.meals <= 0.0:
		return _fail(p, "can't eat " + item_id)
	var portion := ceili(d.units_per_display_unit() / d.meals)  # one meal's worth
	if not a.has("end_tick"):
		if available(world, p, a, item_id) < portion:
			return _fail(p, "no %s to eat" % d.display_name.to_lower())
		_hold(p, a, tick, EAT_TICKS)
		return CONTINUE
	if tick < int(a["end_tick"]):
		return CONTINUE
	# If someone else ate the last of it, eat whatever else is there.
	for food_id in [item_id] + AIContext.FOOD_PREFERENCE:
		var food := world.content.item(food_id)
		var food_portion := ceili(food.units_per_display_unit() / food.meals)
		if available(world, p, a, food_id) >= food_portion:
			_consume(world, p, a, food_id, food_portion, "eaten")
			p.eat_meals(food.meals_in(food_portion))
			return DONE
	return _fail(p, "the food was gone")


## Sleeps until rested; with "wake_hour", also until that hour of the morning
## (someone rested at 3 in the night stays in bed until dawn). Checks every 50 ticks.
func _sleep(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	p.asleep = true
	var awake := p.rest >= float(a.get("until_rest", 95.0))
	if awake and a.has("wake_hour"):
		var hour := world.clock.hour_of_day()
		awake = hour >= float(a["wake_hour"]) and hour < 20.0
	if not awake:
		p.busy_until = tick + SLEEP_CHECK_TICKS
		return CONTINUE
	p.asleep = false
	return DONE


func _fuel(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var station: Station = world.stations.get(int(a["station"]))
	if station == null or not world.near(p.tile, station.tile):
		return _fail(p, "not at the hearth")
	var def := world.content.workstation(station.def_id)
	var units := int(a.get("units", 1))
	if def.fuel_item == "":
		return _fail(p, "%s takes no fuel" % def.display_name)
	if not a.has("end_tick"):
		if available(world, p, a, def.fuel_item) < units:
			return _fail(p, "no %s for the %s" % [def.fuel_item, def.display_name.to_lower()])
		_hold(p, a, tick, FUEL_TICKS)
		return CONTINUE
	if tick < int(a["end_tick"]):
		return CONTINUE
	if _consume(world, p, a, def.fuel_item, units, "burned:" + def.id) > 0:
		return _fail(p, "the fuel was gone")
	station.fuel_hours += units * def.fuel_hours_per_unit
	return DONE


static func _tidy_ground(world: WorldState, place: String) -> void:
	if place.begins_with("ground:"):
		var tile := world.place_tile(place)
		var g := world.ground_at(tile)
		if g != null and g.stacks.is_empty():
			world.ground.erase(tile)


# --- Torches ---------------------------------------------------------------------------

## Lights a torch at a lit fire next to the pawn: one they carry, or one lying in the fire's
## pile or, at home, in the household's stores. The torch is used up as it's lit and burns in
## the hand for its burn hours (GDD §28: 2 h), lighting the tiles around (Light) and making
## its carrier seen from twice as far (Sight).
func _light_torch(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	if p.has_lit_torch(tick):
		return _fail(p, "already carrying a lit torch")
	var fire := lit_fire_near(world, p.tile)
	if fire == null:
		return _fail(p, "no fire here to light a torch at")
	var at_fire := {"station": fire.id}
	if not a.has("end_tick"):
		if available(world, p, at_fire, "torch") < 1:
			return _fail(p, "no torch to light")
		_hold(p, a, tick, LIGHT_TORCH_TICKS)
		return CONTINUE
	if tick < int(a["end_tick"]):
		return CONTINUE
	if _consume(world, p, at_fire, "torch", 1, "burned:torch") > 0:
		return _fail(p, "the torch was gone")
	p.torch_until = tick + SimClock.hours_to_ticks(world.content.item("torch").burn_hours)
	world.stats["torches_lit"] = int(world.stats.get("torches_lit", 0)) + 1
	return DONE


## A lit station that gives light (a hearth, an oven, a forge) beside a tile, or null.
static func lit_fire_near(world: WorldState, tile: Vector2i) -> Station:
	for dy: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			var s := world.station_at(tile + Vector2i(dx, dy))
			if s == null or not world.near(tile, s.tile):
				continue
			var def := world.content.workstation(s.def_id)
			if def.light_radius > 0.0 and s.is_lit(def):
				return s
	return null


# --- Hunting -----------------------------------------------------------------------------

## The hunter closes in on the animal while it isn't running, to within Hunting.SHOT_RANGE
## with a clear line, draws, and shoots (Hunting.shoot); a shot animal runs, and he follows
## to where it stops. Done when it's dead (the carcass lies where it fell). Gives up at the
## action's "until" tick, when the sky grows too dark to shoot, or with no arrows left.
const HUNT_REPATH_TILES := 4.0


func _hunt(world: WorldState, p: Pawn, a: Dictionary, tick: int) -> int:
	var deer: Animal = world.animals.get(int(a["animal"]))
	if deer == null:
		return _fail(p, "the deer is gone")
	var bow := _tool(p, "hunting_bow")
	if bow == null:
		return _fail(p, "needs a working hunting bow")
	if not a.has("started"):
		a["started"] = tick
	if a.has("draw_end"):
		if tick < int(a["draw_end"]):
			return CONTINUE
		a.erase("draw_end")
		var shot := Hunting.shoot(world, p, deer, tick)
		if shot.is_empty():
			return _fail(p, "no arrows left")
		bow.durability -= 1
		a["shots"] = int(a.get("shots", 0)) + 1
		if shot["killed"]:
			var hours := float(tick - int(a["started"])) / SimClock.TICKS_PER_HOUR
			p.gain_skill_xp(world.content.skill("hunting"), Hunting.HUNTING_XP_PER_HOUR * hours, 1.0,
				world.clock.day_index(), p.trait_multiplier(world.content, "xp_mult"))
			return DONE
		return CONTINUE
	if Hunting.arrow(world, p) == null:
		return _fail(p, "no arrows left")
	if tick >= int(a["until"]):
		return _fail(p, "the deer got away")
	if world.weather.sky_light(tick) < Hunting.DARK_BELOW:
		return _fail(p, "too dark to hunt")
	var d := Vector2(p.tile).distance_to(Vector2(deer.tile))
	if deer.state != "flee" and d <= Hunting.SHOT_RANGE and Sight.clear_line(world, p.tile, deer.tile):
		a.erase("walk")
		p.move_progress = 0.0
		var ticks := Hunting.draw_ticks(p.skill_level("archery"))
		a["draw_end"] = tick + ticks
		p.busy_until = tick + ticks
		return CONTINUE
	# Close in: on the deer, or on where it's running to.
	var target := deer.tile
	if deer.state == "flee" and not deer.path.is_empty():
		target = deer.path[deer.path.size() - 1]
	var walk: Dictionary = a.get("walk", {})
	if walk.is_empty() or Vector2(walk["to"] as Vector2i).distance_to(Vector2(target)) > HUNT_REPATH_TILES:
		walk = JobScripts.go(target)
		a["walk"] = walk
		p.move_progress = 0.0
	var moved := _move(world, p, walk)
	if moved == FAILED:
		return FAILED
	if moved == DONE:
		a.erase("walk")
	return CONTINUE
