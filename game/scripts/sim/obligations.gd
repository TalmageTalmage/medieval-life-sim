class_name Obligations
extends SimSystem
## What households owe the lord (GDD §9.5, §25).
##
## Rent, the bakers' lease and the licences fall due each year on their day. Someone
## from the household carries the coin to the collector: the reeve in the hamlet, the
## steward at the manor in town. A due not paid by the end of its day is in arrears: it
## is still owed (the oldest year is paid first) and, while it's overdue, the collector
## thinks 10 worse of the household's head each day (§7). Nothing more is done about it
## until debt enforcement is designed.
##
## The lord's share, a tenth of the grain threshed, becomes his in the barn as the
## farmer puts the grain there. The reeve keeps 10d a year of the rents he collects and
## 5 kg of the hamlet's share as his wage, and carries the lord's coin beyond his
## working fund of 40d to the steward.

const RUN_HOUR := 5
const SHARE := 0.1
const REEVE_WAGE_F := 40
const REEVE_WAGE_GRAIN := 5000
const REEVE_FUND_F := 160


func get_id() -> StringName:
	return &"obligations"


## Daily, at dawn: collectors think less of households in arrears.
func run(world: WorldState, _tick: int) -> void:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		for due in owed(world, h):
			if not due["overdue"]:
				continue
			var collector := collector_of(world, h, str(due["to"]))
			var a := Market.head(world, collector.owner_key()) if collector != null else null
			var b := Market.head(world, h.owner_key())
			if a != null and b != null and a != b:
				OpinionSystem.change(world, a, b, OpinionSystem.OVERDUE_DEBT_PER_DAY)


static func _due_index(year: int, due: Dictionary) -> int:
	return year * SimClock.DAYS_PER_YEAR + int(due["due_day_of_year"]) - 1


## Everything a household owes now, oldest first: [{"index", "year", "what", "amount_f",
## "to", "overdue"}]. A due counts from its day; it's overdue the day after.
static func owed(world: WorldState, h: Household) -> Array:
	var day := world.clock.day_index()
	var year := day / SimClock.DAYS_PER_YEAR
	var out := []
	for i in h.dues.size():
		var due: Dictionary = h.dues[i]
		var last := year if day >= _due_index(year, due) else year - 1
		for y in range(int(due.get("paid_through", -1)) + 1, last + 1):
			out.append({"index": i, "year": y, "what": due["what"], "amount_f": int(due["amount_f"]),
				"to": due["to"], "overdue": day > _due_index(y, due)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["year"] < b["year"] or (a["year"] == b["year"] and a["index"] < b["index"]))
	return out


## The days until the next time each due falls due (for the planner).
static func days_until_due(world: WorldState, due: Dictionary) -> int:
	var day := world.clock.day_index()
	var year := day / SimClock.DAYS_PER_YEAR
	var next := _due_index(year, due)
	if next < day:
		next = _due_index(year + 1, due)
	return next - day


## Who collects a due: the reeve ("reeve") or the manor's steward ("steward") of the household's settlement.
static func collector_of(world: WorldState, h: Household, to: String) -> Household:
	var role := "reeve" if to == "reeve" else "manor"
	var ids := world.households.keys()
	ids.sort()
	var fallback: Household = null
	for household_id in ids:
		var c: Household = world.households[household_id]
		if c.role == role:
			if c.settlement == h.settlement:
				return c
			if fallback == null:
				fallback = c
	return fallback


## The lord's officer in a settlement: the reeve's household, or the manor (the steward), or null.
static func officer_of(world: WorldState, settlement: String) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var c: Household = world.households[household_id]
		if c.settlement == settlement and c.role in ["reeve", "manor"]:
			return c
	return null


## Alms (GDD §33): the pawn, at the lord's officer's, is given up to `qty` of the lord's grain
## in the barn there for its household, as its plan asked or as it now needs (once a day;
## HouseholdPlanner.alms_due). "" or why not.
static func give_alms(world: WorldState, p: Pawn, barn_id: int, qty: int) -> String:
	var h: Household = world.households.get(p.household_id)
	if h == null:
		return "has no household"
	var alms := HouseholdPlanner.alms_due(world, h)
	if alms <= 0:
		return "no alms due"
	var officer := officer_of(world, h.settlement)
	if officer == null or not Services.is_going(world, officer):
		return "nobody to ask"
	if not officer.is_at_home(p.tile) and not world.near(p.tile, officer.home_tile):
		return "not at the %s's" % ("reeve" if officer.role == "reeve" else "manor")
	var barn: Station = world.stations.get(barn_id)
	if barn == null:
		return "no such barn"
	var lord := Ownership.faction(h.faction_id)
	var n := mini(mini(qty, alms), barn.pile.count("grain", lord))
	if n <= 0:
		return "the lord has no grain to give"
	Shops._hand_over(world, barn.pile, barn.pile, "grain", n, lord, h.owner_key())
	h.plan["alms_given"] = true
	world.record_event({"type": "alms", "household": h.id, "grain_g": n})
	world.stats["alms"] = int(world.stats.get("alms", 0)) + 1
	return ""


## The pawn, at the collector's, pays the oldest year still owed of one due. "" or why not.
static func pay(world: WorldState, p: Pawn, h: Household, index: int) -> String:
	if index < 0 or index >= h.dues.size():
		return "no such due"
	var due: Dictionary = h.dues[index]
	var owing := false
	for o in owed(world, h):
		if int(o["index"]) == index:
			owing = true
			break
	if not owing:
		return ""  # already paid
	var collector := collector_of(world, h, str(due["to"]))
	if collector == null:
		return "nobody to pay"
	if not collector.is_at_home(p.tile) and not world.near(p.tile, collector.home_tile):
		return "not at the %s's" % ("reeve" if due["to"] == "reeve" else "manor")
	var amount := int(due["amount_f"])
	if p.inventory.count("coin", h.owner_key()) < amount:
		return "not enough coin"
	var lord := Ownership.faction(h.faction_id)
	Shops._hand_over(world, p.inventory, collector.stores, "coin", amount, h.owner_key(), lord)
	due["paid_through"] = int(due.get("paid_through", -1)) + 1
	if collector.role == "reeve" and due["what"] == "Rent":
		var kept := mini(_wage_left(world, collector, "coin_f", REEVE_WAGE_F), amount)
		if kept > 0:
			Shops._hand_over(world, collector.stores, collector.stores, "coin", kept, lord, collector.owner_key())
			_take_wage(world, collector, "coin_f", kept)
	return ""


## The lord's share of grain just put in a barn: a tenth becomes his (and the reeve
## takes his wage from the hamlet's). Returns the share.
static func lords_share(world: WorldState, p: Pawn, place: String, qty: int, for_owner: String = "") -> int:
	var h: Household = world.households.get(p.household_id)
	if Ownership.kind_of(for_owner) == "household":  # grain threshed by a hired hand is the employer's
		h = world.households.get(Ownership.id_of(for_owner).to_int())
	var inv := world.place_inventory(place)
	if h == null or inv == null:
		return 0
	var share := floori(qty * SHARE)
	if share <= 0:
		return 0
	var lord := Ownership.faction(h.faction_id)
	Shops._hand_over(world, inv, inv, "grain", share, h.owner_key(), lord)
	var reeve := collector_of(world, h, "reeve")
	if reeve != null and reeve.settlement == h.settlement:
		var kept := mini(_wage_left(world, reeve, "grain_g", REEVE_WAGE_GRAIN), share)
		if kept > 0:
			Shops._hand_over(world, inv, inv, "grain", kept, lord, reeve.owner_key())
			_take_wage(world, reeve, "grain_g", kept)
	return share


static func _wage_left(world: WorldState, reeve: Household, kind: String, wage: int) -> int:
	var year := world.clock.day_index() / SimClock.DAYS_PER_YEAR
	if int(reeve.wage_taken.get("year", -1)) != year:
		return wage
	return wage - int(reeve.wage_taken.get(kind, 0))


static func _take_wage(world: WorldState, reeve: Household, kind: String, amount: int) -> void:
	var year := world.clock.day_index() / SimClock.DAYS_PER_YEAR
	if int(reeve.wage_taken.get("year", -1)) != year:
		reeve.wage_taken = {"year": year, "coin_f": 0, "grain_g": 0}
	reeve.wage_taken[kind] = int(reeve.wage_taken.get(kind, 0)) + amount
