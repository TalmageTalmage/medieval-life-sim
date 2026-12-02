class_name Credit
extends RefCounted
## Credit between neighbours (GDD §C3, D29), agreed each dawn as households plan.
##
## Who borrows: a household whose coin falls short of what it needs: food or fuel it bids for
##   urgently (urgency 0.5 or more), a pot or a trade's tool it has none of (D39),
##   or its trade's inputs (the smith's charcoal and planks, the
##   bakers' grain and firewood, the inn's grain, the carter's straw). The planner works out
##   the shortfall (HouseholdPlanner._orders).
## Who lends: the households of its settlement, richest first, whose head thinks +10 or better
##   of the borrower's head (D31: §C3 says +20, but Phase 1's opinions stay near the +10
##   neighbours start at, so +20 comes back with Phase 2). Each lends what it can spare: its coin at home beyond its savings
##   target, its own bids and its dues. A household owes at most 8d in all.
## The coin: set aside at the lender's home at once, the borrower's from then on, and fetched
##   by someone of the borrower's (MarketJobs.Borrow). The borrower plans its bids again with it.
## Repaying: from the borrower's first coin above its day's needs (what's left after its bids
##   and the dues it owes), oldest loan first, never on the day it was lent; carried to the
##   lender's home (MarketJobs.Repay). Due 4 days after it was lent. Each day a loan is
##   overdue, the lender's head thinks 10 worse of the borrower's head. An unpaid loan stays
##   on the books as the lender's claim: enforcing debts is deferred.
## Credit comes before alms: coin lent counts as coin the household has.

const LIMIT_F := 32  # 8d
const DUE_DAYS := 4
const MIN_OPINION := 20  # §C3's, since evenings raise opinions (D64; D31 had +10 until then)
## The opinion a lender needs of the borrower: MIN_OPINION, unless a survey compares another
## (the survey's and the sim's --credit-opinion).
static var min_opinion := MIN_OPINION
const URGENT := 0.5


## Coin of the household's set aside for it in other households' homes, not yet fetched.
static func to_collect_f(world: WorldState, h: Household) -> int:
	var key := h.owner_key()
	var total := 0
	for household_id in world.households:
		var other: Household = world.households[household_id]
		if other != h:
			total += other.stores.count("coin", key)
	return total


## What the household still owes on its loans, in farthings.
static func owed_f(world: WorldState, h: Household) -> int:
	var total := 0
	for loan: Dictionary in open_loans(world, h.id):
		total += int(loan["amount_f"]) - int(loan["repaid_f"])
	return total


## The household's loans not yet repaid, oldest first.
static func open_loans(world: WorldState, borrower_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := world.loans.keys()
	ids.sort()
	for loan_id in ids:
		var loan: Dictionary = world.loans[loan_id]
		if int(loan["borrower"]) == borrower_id and int(loan["repaid_f"]) < int(loan["amount_f"]):
			out.append(loan)
	return out


## The plan's credit (HouseholdPlanner.plan_household, after its orders): what it would borrow
## ("want_f") and what it repays today ("repay": [{"loan", "amount_f"}]).
static func plan(world: WorldState, h: Household, plan: Dictionary) -> Dictionary:
	var day := world.clock.day_index()
	var orders: Dictionary = plan["orders"]
	var owed := owed_f(world, h)
	var short := float(orders.get("short_f", 0.0))
	var want := mini(ceili(short), LIMIT_F - owed) if short > 0.0 else 0
	var spare := float(orders.get("left_f", 0.0))
	for due: Dictionary in plan.get("owed", []):
		spare -= int(due["amount_f"])
	var repay := []
	for loan: Dictionary in open_loans(world, h.id):
		if spare < 1.0:
			break
		if int(loan["day"]) == day:
			continue  # lent for today's needs
		var n := mini(int(loan["amount_f"]) - int(loan["repaid_f"]), floori(spare))
		repay.append({"loan": int(loan["id"]), "amount_f": n})
		spare -= n
	return {"want_f": maxi(want, 0), "owed_f": owed, "repay": repay}


## At dawn, before anyone plans: overdue loans cost the borrower's head the lender's good opinion.
static func dawn(world: WorldState) -> void:
	var day := world.clock.day_index()
	var ids := world.loans.keys()
	ids.sort()
	for loan_id in ids:
		var loan: Dictionary = world.loans[loan_id]
		if int(loan["repaid_f"]) >= int(loan["amount_f"]) or day <= int(loan["due_day"]):
			continue
		var a := Market.head(world, Ownership.household(int(loan["lender"])))
		var b := Market.head(world, Ownership.household(int(loan["borrower"])))
		if a != null and b != null and a != b:
			OpinionSystem.change(world, a, b, OpinionSystem.OVERDUE_DEBT_PER_DAY)


## After every household has planned: lends to those short of coin, sets the coin aside at the
## lenders' and plans each borrower again with it. Households in id order; lenders richest first.
static func arrange(world: WorldState) -> void:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		var want := int((h.plan.get("credit", {}) as Dictionary).get("want_f", 0))
		if want <= 0:
			continue
		var lent := 0
		for lender in lenders(world, h):
			if lent >= want:
				break
			var n := mini(want - lent, lendable_f(world, lender))
			if n <= 0:
				continue
			lend(world, lender, h, n)
			lent += n
		if lent > 0:
			h.plan = HouseholdPlanner.plan_household(world, h)
			h.plan["credit"]["borrowed_f"] = lent


## Who would lend to the household: others of its settlement, still going, whose head thinks
## +20 or better of its head; richest first (coin they could spare), then by id.
static func lenders(world: WorldState, h: Household) -> Array[Household]:
	var head := Market.head(world, h.owner_key())
	var out: Array[Household] = []
	if head == null:
		return out
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var other: Household = world.households[household_id]
		if other == h or other.settlement != h.settlement or other.home_tile.x < 0:
			continue
		var lender_head := Market.head(world, other.owner_key())
		if lender_head == null or OpinionSystem.opinion(world, lender_head, head) < min_opinion:
			continue
		if lendable_f(world, other) > 0:
			out.append(other)
	out.sort_custom(func(a: Household, b: Household) -> bool:
		var la := lendable_f(world, a)
		var lb := lendable_f(world, b)
		return la > lb if la != lb else a.id < b.id)
	return out


## Coin a household can lend now: what it keeps at home, less its savings target, the coin its
## tools take today (wants), its own bids and the dues it owes (all from its plan).
static func lendable_f(world: WorldState, h: Household) -> int:
	if h.plan.is_empty() or not h.plan.has("coin"):
		return 0
	var key := h.owner_key()
	var keep := float(h.plan["coin"]["savings_target"]) + float(h.plan["coin"].get("tools_f", 0.0))
	for o: Dictionary in h.plan["orders"]["buy"]:
		keep += int(o["qty"]) * float(o["price"])
	for due: Dictionary in h.plan.get("owed", []):
		keep += int(due["amount_f"])
	var free := float(world.market.free_coin(world, key)) - keep
	return maxi(mini(h.stores.count("coin", key), floori(free)), 0)


## A loan: the lender's coin is set aside in its home as the borrower's, and the loan recorded.
static func lend(world: WorldState, lender: Household, borrower: Household, amount_f: int) -> Dictionary:
	var day := world.clock.day_index()
	Shops._hand_over(world, lender.stores, lender.stores, "coin", amount_f, lender.owner_key(), borrower.owner_key())
	var loan := {"id": world.ids.next("loan"), "lender": lender.id, "borrower": borrower.id, "amount_f": amount_f,
		"day": day, "due_day": day + DUE_DAYS, "repaid_f": 0}
	world.loans[int(loan["id"])] = loan
	world.record_event({"type": "loan", "loan": loan["id"], "lender": lender.id, "borrower": borrower.id, "amount_f": amount_f})
	world.stats["loans"] = int(world.stats.get("loans", 0)) + 1
	world.stats["lent_f"] = int(world.stats.get("lent_f", 0)) + amount_f
	return loan


## The "repay" action, at the lender's home: hands over up to qty of the household's coin the
## person carries toward the loan. "" or why not.
static func repay(world: WorldState, p: Pawn, loan_id: int, qty: int) -> String:
	var loan: Dictionary = world.loans.get(loan_id, {})
	if loan.is_empty():
		return "no such loan"
	var lender: Household = world.households.get(int(loan["lender"]))
	if lender == null or (not world.near(p.tile, lender.home_tile) and not lender.is_at_home(p.tile)):
		return "not at the lender's"
	var key := Ownership.household(int(loan["borrower"]))
	var n := mini(mini(qty, int(loan["amount_f"]) - int(loan["repaid_f"])), p.inventory.count("coin", key))
	if n <= 0:
		return "no coin to repay with"
	Shops._hand_over(world, p.inventory, lender.stores, "coin", n, key, lender.owner_key())
	loan["repaid_f"] = int(loan["repaid_f"]) + n
	var h: Household = world.households.get(int(loan["borrower"]))
	if h != null and h.plan.has("credit"):
		var done: Dictionary = h.plan["credit"].get("repaid_today", {})
		done[loan_id] = true
		h.plan["credit"]["repaid_today"] = done
	world.record_event({"type": "repaid", "loan": loan_id, "amount_f": n})
	world.stats["repaid_f"] = int(world.stats.get("repaid_f", 0)) + n
	return ""


## A debt with no coin handed over (a wage the employer couldn't pay, Labour): the borrower owes
## the lender, on a loan's terms (repaid from spare coin, due in 4 days, overdue costs opinion).
static func record_debt(world: WorldState, lender_id: int, borrower_id: int, amount_f: int) -> Dictionary:
	var day := world.clock.day_index()
	var loan := {"id": world.ids.next("loan"), "lender": lender_id, "borrower": borrower_id, "amount_f": amount_f,
		"day": day, "due_day": day + DUE_DAYS, "repaid_f": 0}
	world.loans[int(loan["id"])] = loan
	world.record_event({"type": "debt", "loan": loan["id"], "lender": lender_id, "borrower": borrower_id, "amount_f": amount_f})
	return loan
