class_name Labour
extends RefCounted
## Hired labour (GDD §34, D33): a day's work, posted and taken on the board at dawn like a good,
## cleared at one wage for the day in each settlement.
##
## Employers: a household with pressing work asks for hands and bids up to what a hand's day of
##   it is worth, within the coin it can spare (beyond its savings target, the dues it owes, its
##   own bids and its trip):
##   - a farm whose sowing, reaping and threshing today is more than its adults can do in a work
##     day: up to 2 hands, a day worth the grain it brings in;
##   - the woodward with its firewood below half its target and an axe to spare: one hand, worth
##     the firewood a day of felling and splitting makes;
##   - a household that planned a trip to the other board: one hand makes it, worth what buying
##     there saves on its own bid;
##   - the woodward, with firewood the town pays more than twice the hamlet's price for (D62,
##     Woodpiles.to_carry): one hand carries it to his town woodpile, worth what the town pays more
##     for a day's loads.
## Workers: adults of households short of coin (less than their savings target) or with little
##   work of their own (nothing pressing on their agenda), all but one of the household's
##   adults; not the lord's household, the reeve, the carter or the inn. They ask at least a
##   day's food (two meals at what their household pays for them).
## Clearing: hands are matched highest bid to lowest ask while the bid covers the ask, at one
##   wage: with workers left over, the lowest that clears (they compete); with employers left
##   wanting, the highest; otherwise halfway between.
## The day: the worker gets the employer's rights for the day (to take and handle its goods and
##   use what it may use: WorldState.ownership grants) and does the employer's work as one of
##   its own (TradeJobs for the employer's trade, the work marked "for" the employer, so what's
##   made is the employer's). The worker's own trade waits; meals, sleep and chores don't.
## Pay: after the work day (17:00) the worker brings back the employer's tools and is paid the
##   wage at the employer's home. A worker who never started isn't paid. What the employer can't
##   pay becomes a debt it owes the worker (a Credit loan, due in 4 days).

const MAX_HANDS := 2
const DAY_HOURS := 11.0
const PAY_HOUR := 17.0
## Minutes of a hand's work, walking and carrying included, for a tile or a sheaf.
const SOW_MINUTES := 6.0
const HARVEST_MINUTES := 9.0
const THRESH_MINUTES := 5.0
const HAND_THRESH_TIMES := 4.0
const NOT_WORKERS := ["manor", "reeve", "carter", "inn"]
const LITTLE_WORK_BELOW := 0.3
## The woodward hires when its firewood is this far behind its target (the agenda's priority).
const FIREWOOD_BEHIND := 0.5
## Minutes of a hand's work a bundle of firewood: a log felled (45) and split (20) into 4, walking
## included.
const FIREWOOD_MINUTES := 20.0
## Whether anyone hires at all (the survey's and the sim's --no-labour turn it off to compare).
static var enabled := true


## Today's hire of this person, or {}.
static func hire_of(world: WorldState, p: Pawn) -> Dictionary:
	var day := world.clock.day_index()
	for hire_id in world.hires:
		var hire: Dictionary = world.hires[hire_id]
		if int(hire["worker"]) == p.id and int(hire["day"]) == day:
			return hire
	return {}


## Whether the person is in their hired work day now (hired today, not yet paid, before 17:00).
static func at_work(world: WorldState, p: Pawn) -> bool:
	var hire := hire_of(world, p)
	return not hire.is_empty() and not bool(hire["paid"]) and world.clock.hour_of_day() < PAY_HOUR


## What the household asks for today, one entry a task: [{"task", "hands", "max_wage_f", "value_f"}].
## Tasks: "farm" (sowing, reaping, threshing), "fell" (the woodward's firewood), "haul" (making
## the household's trip to the other board for it). Each bids within the coin the household can
## spare, what the tasks before it bid taken off.
static func requests(world: WorldState, h: Household) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if h.plan.is_empty() or not h.plan.has("coin"):
		return out
	var spare := _spare_f(world, h)
	for wanted: Dictionary in [_farm_request(world, h), _woodward_request(world, h), _carry_request(world, h), _haul_request(world, h)]:
		if wanted.is_empty():
			continue
		var hands := int(wanted["hands"])
		var max_wage := floori(minf(float(wanted["value_f"]), spare / hands))
		if max_wage < 1:
			continue
		wanted["max_wage_f"] = max_wage
		spare -= max_wage * hands
		out.append(wanted)
	return out


## The first of the household's requests ({} if none).
static func request(world: WorldState, h: Household) -> Dictionary:
	var all := requests(world, h)
	return all[0] if not all.is_empty() else {}


## Coin the household can spare for wages: its free coin beyond its savings target, the coin its
## tools take today (wants), the dues it owes, its own bids and the coin its planned trip takes.
static func _spare_f(world: WorldState, h: Household) -> float:
	var spare := float(world.market.free_coin(world, h.owner_key())) - float(h.plan["coin"]["savings_target"]) \
		- float(h.plan["coin"].get("tools_f", 0.0))
	for o: Dictionary in h.plan["orders"]["buy"]:
		spare -= int(o["qty"]) * float(o["price"])
	for due: Dictionary in h.plan.get("owed", []):
		spare -= int(due["amount_f"])
	for b: Dictionary in (h.plan.get("trip", {}) as Dictionary).get("buy", []):
		spare -= int(b["qty"]) * float(b["price"])
	return spare


## A farm's sowing, reaping and threshing today beyond what its adults can do.
static func _farm_request(world: WorldState, h: Household) -> Dictionary:
	if h.role != "farmer":
		return {}
	var key := h.owner_key()
	var minutes := 0.0
	var spring := world.clock.season() == SimClock.Season.SPRING
	for tile in h.field_tiles:
		if not world.crops.has(tile):
			if spring:
				minutes += SOW_MINUTES
		elif world.is_ripe(world.crops[tile]):
			minutes += HARVEST_MINUTES
	# Without a flail its sheaves are beaten out by hand, four times as slow (D52).
	var thresh_minutes := THRESH_MINUTES * (1.0 if HouseholdPlanner._has_item(world, h, "flail") else HAND_THRESH_TIMES)
	for s in world.stations_of("threshing_floor"):
		minutes += s.pile.count("wheat_sheaf", key) * thresh_minutes
	var own := _adults(world, h) * DAY_HOURS * 60.0
	if minutes <= own:
		return {}
	var per_hand := DAY_HOURS * 60.0
	# A hand's day, worth what the grain it brings in fetches: a sheaf's grain a tile reaped or a
	# sheaf threshed (sowing: the harvest the seed will give).
	return {"task": "farm", "hands": mini(ceili((minutes - own) / per_hand), MAX_HANDS),
		"value_f": per_hand / HARVEST_MINUTES * world.price_of("grain", h.settlement) * float(world.content.recipe("thresh").outputs["grain"])}


## The woodward short of firewood (below half its target) with an axe to spare for a hand: one
## hand, worth the firewood a day of felling and splitting makes.
static func _woodward_request(world: WorldState, h: Household) -> Dictionary:
	if h.role != "woodward":
		return {}
	var behind := 0.0
	for entry: Dictionary in h.plan.get("agenda", []):
		if entry["task"] == "make" and entry.get("item", "") == "firewood":
			behind = float(entry["priority"])
	if behind < FIREWOOD_BEHIND:
		return {}
	var axes := 0
	for inv in HouseholdPlanner._household_inventories(world, h):
		for stack in inv.stacks:
			if stack.item_id == "axe" and stack.durability > 0 and stack.owner == h.owner_key():
				axes += 1
	if axes < 2:
		return {}
	return {"task": "fell", "hands": 1, "value_f": DAY_HOURS * 60.0 / FIREWOOD_MINUTES * world.price_of("firewood", h.settlement)}


## The woodward's carrier (D62): firewood to take to his town woodpile, where it fetches more than
## twice the hamlet's price. One hand, worth what the town pays more for a day's loads.
static func _carry_request(world: WorldState, h: Household) -> Dictionary:
	if h.role != "woodward":
		return {}
	var n := mini(Woodpiles.to_carry(world, h, h.plan), Woodpiles.CARRY_DAY_BUNDLES)
	if n <= 0:
		return {}
	var town := Woodpiles.away(world, h)
	var gain := world.market.known_price(h, town, Woodpiles.ITEM) - world.price_of(Woodpiles.ITEM, h.settlement)
	return {"task": "carry", "hands": 1, "value_f": n * gain}


## A trip to the other board planned (HouseholdPlanner.plan_trip): a hand makes it, so none of
## its own loses the day. Worth what buying there saves on its own bid.
static func _haul_request(world: WorldState, h: Household) -> Dictionary:
	var trip: Dictionary = h.plan.get("trip", {})
	if trip.is_empty() or bool(trip.get("done", false)):
		return {}
	var saves := 0.0
	for b: Dictionary in trip["buy"]:
		var there := world.market.known_price(h, str(trip["to"]), str(b["item"]))
		saves += int(b["qty"]) * maxf(float(b["price"]) - there, 0.0)
	if saves <= 0.0:
		return {}
	return {"task": "haul", "hands": 1, "value_f": saves}


## The worker hired today by a household for a task (0 if none).
static func hired_for(world: WorldState, h: Household, task: String) -> int:
	var day := world.clock.day_index()
	for hire_id in world.hires:
		var hire: Dictionary = world.hires[hire_id]
		if int(hire["employer"]) == h.id and int(hire["day"]) == day and str(hire["task"]) == task:
			return int(hire["worker"])
	return 0


## Who of the household would work for others today, and for how little: [{"pawn", "ask_f"}].
static func offers(world: WorldState, h: Household) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if NOT_WORKERS.has(h.role) or h.plan.is_empty() or not h.plan.has("coin"):
		return out
	if not requests(world, h).is_empty():
		return out  # it needs hands itself
	var short := float(world.market.free_coin(world, h.owner_key())) < float(h.plan["coin"]["savings_target"])
	var busiest := 0.0
	for entry: Dictionary in h.plan.get("agenda", []):
		busiest = maxf(busiest, float(entry["priority"]))
	if not short and busiest >= LITTLE_WORK_BELOW:
		return out
	var day := world.clock.day_index()
	var adults: Array[Pawn] = []
	for pawn_id in h.member_ids:
		var p: Pawn = world.people[pawn_id]
		if p.alive and p.age_years(day) >= AIContext.ADULT_AGE:
			adults.append(p)
	var ask := maxi(ceili(day_food_f(world, h)), 1)
	# All but one: someone keeps the household going (a household of one sends its one).
	for i in range(1 if adults.size() > 1 else 0, adults.size()):
		out.append({"pawn": adults[i].id, "ask_f": ask})
	return out


## Two meals at what the household pays for them: grain as pottage, and half bread for those
## that buy their food.
static func day_food_f(world: WorldState, h: Household) -> float:
	var pottage := HouseholdPlanner.pottage_meal_cost(world, h.settlement)
	if h.role == "baker" or not h.field_tiles.is_empty():
		return 2.0 * pottage
	var bread := world.content.item("bread")
	var bread_meal := world.price_of("bread", h.settlement) * bread.units_per_display_unit() / bread.meals
	return 2.0 * (HouseholdPlanner.BREAD_SHARE * bread_meal + (1.0 - HouseholdPlanner.BREAD_SHARE) * pottage)


static func _adults(world: WorldState, h: Household) -> int:
	var day := world.clock.day_index()
	var n := 0
	for pawn_id in h.member_ids:
		var p: Pawn = world.people[pawn_id]
		if p.alive and p.age_years(day) >= AIContext.ADULT_AGE:
			n += 1
	return n


## At dawn, after the households plan (HouseholdPlanner.plan_all): settles yesterday's hires,
## then clears each settlement's labour board and makes today's hires.
static func clear(world: WorldState) -> void:
	_settle_old(world)
	if not enabled or Feasts.is_feast_day(world):
		return  # nobody works for hire on a feast day (D64)
	var day := world.clock.day_index()
	var ids := world.households.keys()
	ids.sort()
	var by_settlement := {}
	for household_id in ids:
		var h: Household = world.households[household_id]
		var board: Dictionary = by_settlement.get(h.settlement, {"bids": [], "asks": []})
		var wanted := requests(world, h)
		if not wanted.is_empty():
			h.plan["labour"] = wanted
		for req: Dictionary in wanted:
			for i in int(req["hands"]):
				(board["bids"] as Array).append({"household": h.id, "price": int(req["max_wage_f"]), "task": req["task"]})
		for offer in offers(world, h):
			(board["asks"] as Array).append({"pawn": int(offer["pawn"]), "household": h.id, "price": int(offer["ask_f"])})
		by_settlement[h.settlement] = board
	var settlements := by_settlement.keys()
	settlements.sort()
	for settlement: String in settlements:
		var board: Dictionary = by_settlement[settlement]
		var bids: Array = board["bids"]
		var asks: Array = board["asks"]
		bids.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["price"]) > int(b["price"]) or (int(a["price"]) == int(b["price"]) and int(a["household"]) < int(b["household"])))
		asks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["price"]) < int(b["price"]) or (int(a["price"]) == int(b["price"]) and int(a["pawn"]) < int(b["pawn"])))
		var k := 0
		while k < bids.size() and k < asks.size() and int(bids[k]["price"]) >= int(asks[k]["price"]):
			k += 1
		var wage := wage_for(bids, asks, k) if k > 0 else 0
		var days: Dictionary = world.stats.get("labour", {})
		days[settlement] = {"day": day, "wage_f": wage, "hands": k, "wanted": bids.size(), "offered": asks.size()}
		world.stats["labour"] = days  # for the inspector and the sim (not part of the state)
		for i in k:
			_hire(world, world.households[int(bids[i]["household"])], world.people[int(asks[i]["pawn"])], str(bids[i]["task"]), wage)


## The one wage for k matched hands (GDD §11's rule for goods).
static func wage_for(bids: Array, asks: Array, k: int) -> int:
	var low := int(asks[k - 1]["price"])
	var high := int(bids[k - 1]["price"])
	if k < bids.size():
		low = maxi(low, int(bids[k]["price"]))
	if k < asks.size():
		high = mini(high, int(asks[k]["price"]))
	if asks.size() > k:
		return low  # workers left over: they compete
	if bids.size() > k:
		return high  # employers left wanting: they compete
	return (low + high) / 2


static func _hire(world: WorldState, employer: Household, worker: Pawn, task: String, wage: int) -> void:
	var day := world.clock.day_index()
	var own := world.ownership
	var grantee := Ownership.person(worker.id)
	var grants: Array[int] = [own.grant(Ownership.RightKind.ENTRUSTED, Ownership.RIGHT_HANDLE,
		Ownership.goods_of(employer.owner_key()), grantee, employer.owner_key(), day, day)]
	# The employer's own stations, and every right it holds (the barn it rents, the woodward's
	# cutting licence), the worker has for it today.
	for s: Station in _stations_of(world, employer):
		grants.append(own.grant(Ownership.RightKind.LENT, Ownership.RIGHT_USE, s.subject(), grantee,
			employer.owner_key(), day, day))
	var grant_ids := own.grants.keys()
	grant_ids.sort()
	for grant_id in grant_ids:
		var g: Dictionary = own.grants[grant_id]
		if str(g["grantee"]) == employer.owner_key():
			grants.append(own.grant(Ownership.RightKind.LENT, str(g["right"]), str(g["subject"]), grantee,
				employer.owner_key(), day, day))
	var hire := {"id": world.ids.next("hire"), "day": day, "settlement": employer.settlement, "employer": employer.id,
		"worker": worker.id, "task": task, "wage_f": wage, "worked": false, "paid": false, "grants": grants}
	world.hires[int(hire["id"])] = hire
	world.record_event({"type": "hire", "hire": hire["id"], "employer": employer.id, "worker": worker.id, "wage_f": wage, "task": task})
	world.stats["hires"] = int(world.stats.get("hires", 0)) + 1
	var by_task: Dictionary = world.stats.get("hires_by_task", {})
	by_task[task] = int(by_task.get(task, 0)) + 1
	world.stats["hires_by_task"] = by_task


static func _stations_of(world: WorldState, h: Household) -> Array[Station]:
	var out: Array[Station] = []
	var ids := world.stations.keys()
	ids.sort()
	for station_id in ids:
		var s: Station = world.stations[station_id]
		if s.household_id == h.id:
			out.append(s)
	return out


## Hires from before today: a worker who worked and wasn't paid is owed the wage (a debt of the
## employer's); the day's rights end; the record goes.
static func _settle_old(world: WorldState) -> void:
	var day := world.clock.day_index()
	var ids := world.hires.keys()
	ids.sort()
	for hire_id in ids:
		var hire: Dictionary = world.hires[hire_id]
		if int(hire["day"]) >= day:
			continue
		if bool(hire["worked"]) and not bool(hire["paid"]):
			_owe(world, hire, int(hire["wage_f"]))
		_end(world, hire)
		world.hires.erase(hire_id)


static func _end(world: WorldState, hire: Dictionary) -> void:
	for grant_id: int in hire["grants"]:
		world.ownership.revoke(grant_id)
	hire["grants"] = []


static func _owe(world: WorldState, hire: Dictionary, amount_f: int) -> void:
	if amount_f <= 0:
		return
	var worker: Pawn = world.people.get(int(hire["worker"]))
	if worker == null or worker.household_id == 0:
		return
	Credit.record_debt(world, worker.household_id, int(hire["employer"]), amount_f)
	world.stats["wages_owed_f"] = int(world.stats.get("wages_owed_f", 0)) + amount_f


## Notes that the worker did some of the day's work (a "work" action marked with the hire).
static func note_work(world: WorldState, hire_id: int) -> void:
	var hire: Dictionary = world.hires.get(hire_id, {})
	if not hire.is_empty():
		hire["worked"] = true


## The "wage" action, at the employer's home: the worker is paid what the employer has of the
## wage, and is owed the rest. "" or why not.
static func pay(world: WorldState, p: Pawn, hire_id: int) -> String:
	var hire: Dictionary = world.hires.get(hire_id, {})
	if hire.is_empty() or int(hire["worker"]) != p.id:
		return "no such hire"
	if bool(hire["paid"]):
		return "already paid"
	var employer: Household = world.households.get(int(hire["employer"]))
	if employer == null or (not employer.is_at_home(p.tile) and not world.near(p.tile, employer.home_tile)):
		return "not at the employer's"
	hire["paid"] = true
	if not bool(hire["worked"]):
		_end(world, hire)
		return ""
	var h: Household = world.households.get(p.household_id)
	var to_key := h.owner_key() if h != null else p.owner_key()
	var wage := int(hire["wage_f"])
	var n := mini(wage, employer.stores.count("coin", employer.owner_key()))
	if n > 0:
		Shops._hand_over(world, employer.stores, p.inventory, "coin", n, employer.owner_key(), to_key)
	_owe(world, hire, wage - n)
	_end(world, hire)
	world.stats["wages_f"] = int(world.stats.get("wages_f", 0)) + n
	world.record_event({"type": "wage", "hire": hire_id, "paid_f": n, "owed_f": wage - n})
	return ""
