class_name AISystem
extends SimSystem
## The utility AI (GDD §9: "members choose moment-to-moment work with utility
## AI"). Every 10 ticks, each idle person asks every job giver for an offer and
## takes the best one. A job that fails isn't offered to that person again for
## an in-game hour. Someone starving or exhausted drops what they're doing when
## there's food or a bed to go to. People are visited in id order and givers
## asked in a fixed order, so the same world always makes the same choices.

const PERIOD_TICKS := 10
const FAIL_COOLDOWN_TICKS := SimClock.TICKS_PER_HOUR
## A fire can't wait an hour: a failed turn in the bucket line (someone took the bucket) is
## tried again after 50 ticks (3 in-game minutes).
const FIGHT_RETRY_TICKS := 50
const FIRE_KINDS := ["escape", "keep_away", "fight"]
## A starving person with no food in reach looks again this often (6 in-game minutes).
const INTERRUPT_RECHECK_TICKS := 100
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")
const FireJobs := preload("res://scripts/ai/job_givers/fire_jobs.gd")

var givers: Array[JobGiver] = [
	FireJobs.Escape.new(), FireJobs.Fight.new(), FireJobs.KeepAway.new(), FireJobs.ReturnBucket.new(),
	NeedsJobs.Sleep.new(), NeedsJobs.Eat.new(), NeedsJobs.Steal.new(),
	HouseholdJobs.Fuel.new(), HouseholdJobs.Cook.new(), HouseholdJobs.BarnGrain.new(), HouseholdJobs.Water.new(),
	HouseholdJobs.ReturnGoods.new(),
	MarketJobs.Trip.new(), MarketJobs.Collect.new(), MarketJobs.Shopping.new(), MarketJobs.Dues.new(),
	MarketJobs.Remit.new(), MarketJobs.Repair.new(), MarketJobs.Carter.new(), MarketJobs.Stall.new(), MarketJobs.Borrow.new(),
	MarketJobs.Alms.new(), MarketJobs.Repay.new(), MarketJobs.Wages.new(), MarketJobs.HiredWork.new(),
	HouseholdJobs.Dress.new(),
	TradeJobs.Farmer.new(), TradeJobs.Woodward.new(), TradeJobs.Baker.new(), TradeJobs.Smith.new(),
	TradeJobs.Innkeeper.new(), TradeJobs.Hunter.new(), TradeJobs.Leatherworker.new(), TradeJobs.Weaver.new(), TradeJobs.Potter.new(),
	HouseholdJobs.Deadwood.new(), HouseholdJobs.Torches.new(), HouseholdJobs.PutAway.new(), HouseholdJobs.Evening.new(),
	HouseholdJobs.Rest.new(),
]

## Someone hired for the day (Labour) doesn't work their own trade until it's over.
const TRADE_KINDS := ["farmer", "woodward", "baker", "smith", "inn", "hunter", "leatherwork", "weaving", "pottery"]

## Dev statistics (not part of the world's state): jobs taken by kind, and
## failures by kind and reason.
var job_counts: Dictionary = {}
var failure_counts: Dictionary = {}


func get_id() -> StringName:
	return &"ai"


func run(world: WorldState, tick: int) -> void:
	var deciding: Array[Pawn] = []
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive and p.ai_enabled and (p.actions.is_empty() or _should_interrupt(world, p)):
			deciding.append(p)
	if deciding.is_empty():
		return
	var taken := claims_and_sites(world)
	var claims: Dictionary = taken[0]
	var sites: Dictionary = taken[1]
	for p in deciding:
		var best := {}
		if not p.actions.is_empty():
			if int(p.ai_cooldowns.get("interrupt", 0)) > tick:
				continue
			best = choose(world, p, tick, claims, sites)
			if best.is_empty() or not (best["kind"] in ["eat", "steal", "sleep", "escape", "keep_away", "fight"] \
					or str(best["tag"]).begins_with("drive:")) or best["kind"] == p.job_kind:
				p.ai_cooldowns["interrupt"] = tick + INTERRUPT_RECHECK_TICKS
				continue  # nothing better to drop everything for (or the same again: carry on)
			JobSystem.abort(world, p)
			p.job_failed = false
		else:
			if p.job_failed:
				p.ai_cooldowns[p.job_kind] = tick + (FIGHT_RETRY_TICKS if p.job_kind == "fight" else FAIL_COOLDOWN_TICKS)
				p.job_failed = false
				var why := "%s: %s" % [p.job_kind, p.last_failure]
				failure_counts[why] = int(failure_counts.get(why, 0)) + 1
			best = choose(world, p, tick, claims, sites)
		p.job = ""
		p.job_kind = ""
		p.job_sites = []
		if best.is_empty():
			continue
		# Getting away from a fire or fighting one doesn't wait for a torch (the fire gives light);
		# a thief keeps to the dark.
		p.actions = best["actions"] if best["kind"] in FIRE_KINDS or best["kind"] == "steal" \
			else with_torch(world, p, best["actions"], tick)
		p.job = best["tag"]
		p.job_kind = best["kind"]
		job_counts[p.job_kind] = int(job_counts.get(p.job_kind, 0)) + 1
		claims[p.job] = p.id
		for a in p.actions:
			if a.has("site"):
				p.job_sites.append(a["site"])
				sites[a["site"]] = true


## The jobs people are doing ([claims, sites]): job tag -> pawn id, and the sites (trees,
## deadwood, field tiles) in their queues -> true.
static func claims_and_sites(world: WorldState) -> Array[Dictionary]:
	var claims := {}
	var sites := {}
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.actions.is_empty():
			continue
		if p.job != "":
			claims[p.job] = p.id
		for site in p.job_sites:
			sites[site] = true
	return [claims, sites]


## Every giver's answer for one person right now, as the AI would see it, best first (for the
## inspector; it changes nothing): {"kind", "score" (-1 if none), "tag", "first" (the first
## action's type), "why" ("" if offered, else why not)}. The first offered entry is what
## choose() would pick.
func offers(world: WorldState, p: Pawn, tick: int) -> Array[Dictionary]:
	var taken := claims_and_sites(world)
	var ctx := AIContext.new(world, p, tick, taken[0], taken[1])
	var out: Array[Dictionary] = []
	var hired := Labour.at_work(world, p)
	for giver in givers:
		var kind := giver.kind()
		var entry := {"kind": kind, "score": -1.0, "tag": "", "first": "", "why": ""}
		var cooldown := int(p.ai_cooldowns.get(kind, 0))
		if hired and TRADE_KINDS.has(kind):
			entry["why"] = "hired out today"
		elif Feasts.rests(world, kind):
			entry["why"] = "a feast day"
		elif cooldown > tick:
			entry["why"] = "cooling down for %d min" % ceili((cooldown - tick) * SimClock.GAME_SECONDS_PER_TICK / 60.0)
		else:
			var offer := giver.offer(ctx)
			if offer.is_empty():
				entry["why"] = "nothing to offer"
			elif keeps_from_cart(ctx, kind, offer):
				entry["why"] = "keeps to the cart"
			else:
				entry["score"] = float(offer["score"])
				entry["tag"] = str(offer["tag"])
				var actions: Array = offer["actions"]
				entry["first"] = str((actions[0] as Dictionary)["type"]) if not actions.is_empty() else ""
		out.append(entry)
	# Best first; ties keep the givers' order, as choose() does (the first giver wins a tie).
	var order := range(out.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var sa := float(out[a]["score"])
		var sb := float(out[b]["score"])
		return sa > sb if sa != sb else a < b)
	var sorted: Array[Dictionary] = []
	for i in order:
		sorted.append(out[i])
	return sorted


## The best offer for one person right now ({} if none).
func choose(world: WorldState, p: Pawn, tick: int, claims: Dictionary, sites: Dictionary) -> Dictionary:
	var ctx := AIContext.new(world, p, tick, claims, sites)
	var best := {}
	var hired := Labour.at_work(world, p)
	for giver in givers:
		var kind := giver.kind()
		if int(p.ai_cooldowns.get(kind, 0)) > tick or (hired and TRADE_KINDS.has(kind)) or Feasts.rests(world, kind):
			continue  # a feast day: no trade work (D64)
		var offer := giver.offer(ctx)
		if offer.is_empty() or keeps_from_cart(ctx, kind, offer):
			continue
		if best.is_empty() or float(offer["score"]) > float(best["score"]):
			best = offer
			best["kind"] = kind
	return best


## Whether an offer would take one of the carter's household out of reach of the cart before its
## run with nobody else of the household by it (D68 a): it isn't taken. The needs, fire and the
## carter's own work aren't held back (eating keeps to the cart on its own).
static func keeps_from_cart(ctx: AIContext, kind: String, offer: Dictionary) -> bool:
	return not MarketJobs.Carter.UNTETHERED.has(kind) and MarketJobs.Carter.keeps_away(ctx, offer["actions"])


## Torches after dark (GDD §4): someone setting out from home when the sky is dark (light
## below 0.3) lights a torch first, at the household's lit hearth, if the household has
## one. It's kept burning for the next trip out (a torch burns 2 hours once lit) and put out
## at home before bed, or once it's light. Not for the evening's walk to the gathering place
## (D65): a short walk within the settlement, and the torches for it burned the winter's fuel.
static func with_torch(world: WorldState, p: Pawn, actions: Array, tick: int) -> Array:
	var h: Household = world.households.get(p.household_id)
	if h == null or h.home_tile.x < 0 or not h.is_at_home(p.tile):
		return actions
	var leaves := false
	for a in actions:
		if a["type"] == "move" and not h.is_at_home(a["to"]):
			leaves = true
			break
	var dark := world.weather.sky_light(tick) < WorkRules.DARK_BELOW
	if p.has_lit_torch(tick):
		var to_bed := false
		for a in actions:
			to_bed = to_bed or a["type"] == "sleep"
		if dark and not to_bed:
			return actions
		return [{"type": "douse_torch"}] + actions
	if not leaves or not dark:
		return actions
	for a in actions:
		if a["type"] == "gather":
			return actions  # the evening's walk to the gathering place goes unlit (D65)
	var key := h.owner_key()
	var carried := p.inventory.count("torch", key) > 0
	if not carried and h.stores.count("torch", key) <= 0:
		return actions
	var hearth: Station = null
	for s in world.stations_of("hearth"):
		if s.household_id == h.id and s.fuel_hours > 0.0:
			hearth = s
			break
	if hearth == null:
		return actions
	# Lit at the hearth, from one carried or from the household's stores (JobSystem._light_torch).
	return [JobScripts.go(hearth.tile), {"type": "light_torch", "optional": true}] + actions


## Starving or collapsing people stop whatever else they're doing; anyone in danger from
## fire drops everything, sleep included.
static func _should_interrupt(world: WorldState, p: Pawn) -> bool:
	# Nobody gets off a cart on the road: a driver leaving it would leave it to go on alone.
	var cart := CartSystem.riding(world, p)
	if cart != null and cart.at == "":
		return false
	if p.job_kind != "escape" and FireSystem.in_danger(world, p):
		return true
	# The fire alarm: adults within earshot drop what they're doing for the bucket line.
	if not world.alarms.is_empty() and p.job_kind != "fight" and p.job_kind != "escape" \
			and FireSystem.fights(world, p) and not FireSystem.alarm_near(world, p.tile).is_empty():
		return true
	if p.job_kind == "eat" or p.job_kind == "steal" or p.job_kind == "sleep" or p.asleep:
		return false
	# The cart's run is due: one who may drive it drops what they're doing (D68 a).
	if MarketJobs.Carter.drive_due(world, p):
		return true
	return p.hunger < 15.0 or p.hunger <= p.theft_threshold or p.rest < 8.0
