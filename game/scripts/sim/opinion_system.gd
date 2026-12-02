class_name OpinionSystem
extends SimSystem
## What each person thinks of each other person (GDD §7, §35), -100 to +100.
## An opinion is its starting value (from the relationship) plus a stored
## change. Every day each change drifts 1 point back toward zero.
##
## Starting values: family +40, same household +30, same settlement +10, others 0.
## Changes: fair trade +1 (at most +20 from trading), help +5, theft from them -40,
## witnessing a theft from someone else -15, an overdue debt -10 a day.
## Effects: no trading at -40 or lower; asking prices shift up to 5% either way.

const MIN := -100
const MAX := 100
const FAMILY := 40
const HOUSEHOLD := 30
const NEIGHBOR := 10
const STRANGER := 0
const FAIR_TRADE := 1
const TRADE_CAP := 20
const HELP := 5
const THEFT_VICTIM := -40
const THEFT_WITNESS := -15
const OVERDUE_DEBT_PER_DAY := -10
const REFUSE_TRADE_AT := -40
const PRICE_SHIFT := 0.05
const DRIFT_PER_DAY := 1
## An evening together (D64, step 13a): each one's opinion of each other one there rises by
## EVENING (+1 a day net of the drift), while it's less than EVENING_CAP above where it started.
const EVENING := 2
const EVENING_CAP := 15
const EVENING_RADIUS := 4.0


func get_id() -> StringName:
	return &"opinions"


## Daily drift back toward the starting value.
func run(world: WorldState, _tick: int) -> void:
	for pawn_id in world.people_ids():
		var pawn: Pawn = world.people[pawn_id]
		for other_id in pawn.opinion_deltas.keys():
			var delta: int = pawn.opinion_deltas[other_id]
			var drifted := delta - signi(delta) * mini(DRIFT_PER_DAY, absi(delta))
			if delta > 0 and pawn.trade_gains.has(other_id):
				var gains: int = pawn.trade_gains[other_id] - (delta - drifted)
				if gains <= 0:
					pawn.trade_gains.erase(other_id)
				else:
					pawn.trade_gains[other_id] = gains
			if drifted == 0:
				pawn.opinion_deltas.erase(other_id)
			else:
				pawn.opinion_deltas[other_id] = drifted


## The starting opinion `a` has of `b`, from their relationship.
static func base_opinion(world: WorldState, a: Pawn, b: Pawn) -> int:
	if a.family.has(b.id):
		return FAMILY
	if a.household_id != 0 and a.household_id == b.household_id:
		return HOUSEHOLD
	var ha: Household = world.households.get(a.household_id)
	var hb: Household = world.households.get(b.household_id)
	if ha != null and hb != null and ha.settlement == hb.settlement:
		return NEIGHBOR
	return STRANGER


static func opinion(world: WorldState, a: Pawn, b: Pawn) -> int:
	return clampi(base_opinion(world, a, b) + int(a.opinion_deltas.get(b.id, 0)), MIN, MAX)


## Changes what `a` thinks of `b`, keeping it within -100..100. Returns the new opinion.
static func change(world: WorldState, a: Pawn, b: Pawn, amount: int) -> int:
	var base := base_opinion(world, a, b)
	var new_value := clampi(opinion(world, a, b) + amount, MIN, MAX)
	var delta := new_value - base
	if delta == 0:
		a.opinion_deltas.erase(b.id)
	else:
		a.opinion_deltas[b.id] = delta
	return new_value


## A fair trade: each side's opinion of the other +1, until trading has given +20.
static func record_fair_trade(world: WorldState, a: Pawn, b: Pawn) -> void:
	for pair in [[a, b], [b, a]]:
		var holder: Pawn = pair[0]
		var other: Pawn = pair[1]
		var gained: int = holder.trade_gains.get(other.id, 0)
		if gained >= TRADE_CAP:
			continue
		change(world, holder, other, FAIR_TRADE)
		holder.trade_gains[other.id] = gained + FAIR_TRADE


## The end of an evening at the gathering place by `spot` (JobSystem._gather): `p`'s opinion of
## each other person there (still gathering, or just setting off home from the same evening)
## rises by EVENING, up to EVENING_CAP above where it started. Returns how many were there.
static func evening_together(world: WorldState, p: Pawn, until: int, spot: Vector2i) -> int:
	var n := 0
	for other_id in world.people_ids():
		var o: Pawn = world.people[other_id]
		if o == p or not o.alive or o.actions.is_empty():
			continue
		var oa: Dictionary = o.actions[0]
		var there := (str(oa["type"]) == "gather" and int(oa["until"]) == until) or int(oa.get("after_gather", -1)) == until
		if not there or Vector2(o.tile).distance_to(Vector2(spot)) > EVENING_RADIUS:
			continue
		n += 1
		var room := EVENING_CAP - (opinion(world, p, o) - base_opinion(world, p, o))
		if room > 0:
			change(world, p, o, mini(EVENING, room))
	world.stats["evenings"] = int(world.stats.get("evenings", 0)) + 1  # a dev count for the survey
	return n


static func will_trade(world: WorldState, a: Pawn, b: Pawn) -> bool:
	return opinion(world, a, b) > REFUSE_TRADE_AT


## Multiplier on what `seller` asks of `buyer`: 0.95 at +100, 1.05 at -100.
static func price_factor(world: WorldState, seller: Pawn, buyer: Pawn) -> float:
	return 1.0 - PRICE_SHIFT * opinion(world, seller, buyer) / float(MAX)
