extends TestCase
## Credit between neighbours (GDD §C3, D29; step 10a): who borrows, who lends, the coin set
## aside and fetched, repaying, the limit, and overdue debts.

const KG := 1000
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")

var w: WorldState
var h: Dictionary
var people: Dictionary


func _village() -> void:
	Credit.min_opinion = Credit.MIN_OPINION
	w = WorldState.new(1)
	h = StartingVillage.build(w)
	people = StartingPeople.populate(w, h)
	w.clock.tick = 10 * SimClock.TICKS_PER_HOUR  # 10:00 on day 1
	for pawn_id in w.people_ids():
		var p: Pawn = w.people[pawn_id]
		p.ai_enabled = false
		JobSystem.abort(w, p)


## Empties a household of food and coin, at home and on its people.
func _strip(household: Household) -> void:
	var inventories: Array[Inventory] = [household.stores]
	for pawn_id in household.member_ids:
		inventories.append((w.people[pawn_id] as Pawn).inventory)
	for inv in inventories:
		for stack: ItemStack in inv.stacks.duplicate():
			if stack.owner == household.owner_key() and (stack.item_id in ["coin", "grain", "flour", "dough"]
					or HouseholdPlanner.READY_FOOD.has(stack.item_id)):
				w.destroy_items(inv, stack, stack.quantity, "test")


func _head(key: String) -> Pawn:
	return Market.head(w, h[key].owner_key())


## Nobody in town thinks well enough of the smith's head to lend.
func _distrusted() -> void:
	var smith_head := _head("smith")
	for household_id in w.households:
		var other: Household = w.households[household_id]
		var head := Market.head(w, other.owner_key())
		if other != h["smith"] and head != null and other.settlement == "hale_market":
			OpinionSystem.change(w, head, smith_head, Credit.MIN_OPINION - 1 - OpinionSystem.opinion(w, head, smith_head))


## The smith's loans.
func _loans_of(household: Household) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for loan_id in w.loans:
		if int(w.loans[loan_id]["borrower"]) == household.id:
			out.append(w.loans[loan_id])
	return out


## The shop's head thinks well enough of the smith's head to lend.
func _trusted() -> void:
	var shop_head := _head("shop")
	OpinionSystem.change(w, shop_head, _head("smith"), Credit.MIN_OPINION - OpinionSystem.opinion(w, shop_head, _head("smith")))


func _run(p: Pawn, actions: Array, limit: int = 3000) -> String:
	p.last_failure = ""
	p.actions = actions
	for i in limit:
		w.step()
		if p.actions.is_empty():
			break
	return p.last_failure


func test_short_of_coin_for_food_it_borrows_from_a_neighbour_who_trusts_it() -> void:
	_village()
	var smith: Household = h["smith"]
	var shop: Household = h["shop"]
	_strip(smith)
	_distrusted()
	HouseholdPlanner.plan_all(w)
	assert_true(float(smith.plan["orders"]["short_f"]) > 0.0, "no food and no coin: short")
	assert_eq(_loans_of(smith).size(), 0, "nobody thinks +10 of the smith")
	_trusted()
	var shop_coin := Market.coin_held(w, shop.owner_key())
	HouseholdPlanner.plan_all(w)
	assert_eq(_loans_of(smith).size(), 1)
	var loan: Dictionary = _loans_of(smith)[0]
	assert_eq(int(loan["lender"]), shop.id)
	assert_eq(int(loan["borrower"]), smith.id)
	var amount := int(loan["amount_f"])
	check(amount > 0 and amount <= Credit.LIMIT_F, "up to 8d: %df" % amount)
	assert_eq(int(loan["due_day"]), w.clock.day_index() + Credit.DUE_DAYS)
	assert_eq(shop.stores.count("coin", smith.owner_key()), amount, "set aside at the shop, the smith's now")
	assert_eq(Market.coin_held(w, shop.owner_key()), shop_coin - amount)
	assert_eq(Credit.to_collect_f(w, smith), amount)
	assert_eq(int(smith.plan["credit"]["borrowed_f"]), amount)
	var bid_total := 0.0
	for o: Dictionary in smith.plan["orders"]["buy"]:
		bid_total += int(o["qty"]) * float(o["price"])
	check(bid_total > 0.0, "it bids with the coin lent")
	assert_eq(w.ledger_problems.size(), 0)


## The coin lent pays for the bids it was borrowed for at the same dawn (the review of #8: the
## match counted only the coin at home, dropped the bids, and the loan bought nothing that day).
func test_the_coin_lent_pays_for_its_bids_at_dawn() -> void:
	_village()
	var smith: Household = h["smith"]
	var farm: Household = h["t_farm_a"]
	_strip(smith)
	_trusted()
	HouseholdPlanner.plan_all(w)
	var amount := int(_loans_of(smith)[0]["amount_f"])
	assert_eq(Market.coin_held(w, smith.owner_key()), amount, "the coin lent is the smith's, waiting at the shop")
	var barn := HouseholdPlanner.settlement_barn(w, "hale_market")
	w.market.cancel("hale_market", farm.owner_key())
	w.market.post(w, "hale_market", "ask", farm.owner_key(), "grain", 30 * KG, w.market.price_floor("grain"), "station:%d" % barn.id)
	HouseholdPlanner.post_orders(w, smith)
	check(w.market.open_qty("hale_market", smith.owner_key(), "grain", "bid") > 0, "a bid for grain")
	w.market.match_item(w, "hale_market", "grain")
	var bought := 0
	for deal: Dictionary in w.market.deals_for(smith.owner_key()):
		if deal["item"] == "grain":
			bought += int(deal["qty"])
	check(bought > 0, "grain bought with the coin lent: %d g" % bought)
	assert_eq(w.ledger_problems.size(), 0)


func test_credit_comes_before_alms() -> void:
	_village()
	var smith: Household = h["smith"]
	_strip(smith)
	var barn := HouseholdPlanner.settlement_barn(w, smith.settlement)
	w.create_items(barn.pile, "grain", 20 * KG, Ownership.faction(StartingVillage.BARONY), "test")
	_distrusted()
	HouseholdPlanner.plan_all(w)
	check(int(smith.plan["alms"]) > 0, "nobody lends: alms")
	_trusted()
	HouseholdPlanner.plan_all(w)
	assert_eq(_loans_of(smith).size(), 1)
	assert_eq(int(smith.plan["alms"]), 0, "coin lent counts: no alms")
	assert_eq(HouseholdPlanner.alms_due(w, smith), 0)


func test_the_coin_is_fetched_from_the_lender() -> void:
	_village()
	var smith: Household = h["smith"]
	var shop: Household = h["shop"]
	_strip(smith)
	_distrusted()
	_trusted()
	HouseholdPlanner.plan_all(w)
	var amount := Credit.to_collect_f(w, smith)
	assert_true(amount > 0)
	var edmund: Pawn = people["smith"][0]
	var offer := MarketJobs.Borrow.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	check(float(offer["score"]) > 68.0, "before alms (68)")
	assert_eq(_run(edmund, offer["actions"]), "")
	assert_eq(smith.stores.count("coin", smith.owner_key()), amount, "carried home")
	assert_eq(shop.stores.count("coin", smith.owner_key()), 0)
	assert_eq(Credit.to_collect_f(w, smith), 0)
	assert_true(MarketJobs.Borrow.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {})).is_empty())


func test_repaid_from_spare_coin_and_never_the_same_day() -> void:
	_village()
	var smith: Household = h["smith"]
	var shop: Household = h["shop"]
	var loan := Credit.lend(w, shop, smith, 20)
	w.create_items(smith.stores, "coin", 200, smith.owner_key(), "test")
	HouseholdPlanner.plan_all(w)
	assert_eq((smith.plan["credit"]["repay"] as Array).size(), 0, "not on the day it was lent")
	w.clock.tick += SimClock.TICKS_PER_DAY
	HouseholdPlanner.plan_all(w)
	var repay: Array = smith.plan["credit"]["repay"]
	assert_eq(repay.size(), 1)
	assert_eq(int(repay[0]["amount_f"]), 20, "the whole loan, from coin to spare")
	var shop_coin := Market.coin_held(w, shop.owner_key())
	var edmund: Pawn = people["smith"][0]
	var offer := MarketJobs.Repay.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {}))
	assert_false(offer.is_empty())
	assert_eq(_run(edmund, offer["actions"]), "")
	assert_eq(int(loan["repaid_f"]), 20)
	assert_eq(Credit.owed_f(w, smith), 0)
	assert_eq(Market.coin_held(w, shop.owner_key()), shop_coin + 20, "back at the shop")
	assert_true(MarketJobs.Repay.new().offer(AIContext.new(w, edmund, w.clock.tick, {}, {})).is_empty(), "once")
	assert_eq(w.ledger_problems.size(), 0)


func test_an_overdue_loan_costs_10_a_day() -> void:
	_village()
	var smith: Household = h["smith"]
	var shop: Household = h["shop"]
	_trusted()
	assert_true(Credit.lenders(w, smith).has(shop), "trusted: the shop would lend")
	Credit.lend(w, shop, smith, 12)
	var before := OpinionSystem.opinion(w, _head("shop"), _head("smith"))
	w.clock.tick += Credit.DUE_DAYS * SimClock.TICKS_PER_DAY
	Credit.dawn(w)
	assert_eq(OpinionSystem.opinion(w, _head("shop"), _head("smith")), before, "due today: not yet")
	w.clock.tick += SimClock.TICKS_PER_DAY
	Credit.dawn(w)
	assert_eq(OpinionSystem.opinion(w, _head("shop"), _head("smith")), before + OpinionSystem.OVERDUE_DEBT_PER_DAY)
	assert_false(Credit.lenders(w, smith).has(shop), "below +10 now: the shop won't lend again")


func test_at_most_8d_owed_and_the_lender_keeps_its_savings() -> void:
	_village()
	var smith: Household = h["smith"]
	var shop: Household = h["shop"]
	_strip(smith)
	_trusted()
	Credit.lend(w, shop, smith, 30)
	HouseholdPlanner.plan_all(w)
	check(int(smith.plan["credit"]["want_f"]) <= 2, "owes 30f: 2f more at most")
	var keep := float(shop.plan["coin"]["savings_target"])
	for o: Dictionary in shop.plan["orders"]["buy"]:
		keep += int(o["qty"]) * float(o["price"])
	check(Credit.lendable_f(w, shop) <= maxi(floori(w.market.free_coin(w, shop.owner_key()) - keep), 0),
		"lends only beyond its savings and bids")


func test_loans_survive_a_save() -> void:
	_village()
	var smith: Household = h["smith"]
	_strip(smith)
	_distrusted()
	_trusted()
	HouseholdPlanner.plan_all(w)
	assert_eq(_loans_of(smith).size(), 1)
	var loaded := SaveManager.from_bytes(SaveManager.to_bytes(w))
	assert_eq(loaded["error"], "")
	var copy: WorldState = loaded["world"]
	assert_eq(copy.compute_hash(), w.compute_hash())
	assert_eq(copy.loans, w.loans)
