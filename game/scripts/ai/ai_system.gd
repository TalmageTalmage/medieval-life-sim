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
## A starving person with no food in reach looks again this often (6 in-game minutes).
const INTERRUPT_RECHECK_TICKS := 100
const NeedsJobs := preload("res://scripts/ai/job_givers/needs_jobs.gd")
const HouseholdJobs := preload("res://scripts/ai/job_givers/household_jobs.gd")
const TradeJobs := preload("res://scripts/ai/job_givers/trade_jobs.gd")
const MarketJobs := preload("res://scripts/ai/job_givers/market_jobs.gd")

var givers: Array[JobGiver] = [
	NeedsJobs.Sleep.new(), NeedsJobs.Eat.new(),
	HouseholdJobs.Fuel.new(), HouseholdJobs.Cook.new(), HouseholdJobs.BarnGrain.new(), HouseholdJobs.Water.new(),
	MarketJobs.Trip.new(), MarketJobs.Collect.new(), MarketJobs.Shopping.new(), MarketJobs.Dues.new(),
	MarketJobs.Remit.new(), MarketJobs.Repair.new(), MarketJobs.Carter.new(), MarketJobs.Stall.new(), MarketJobs.Alms.new(),
	HouseholdJobs.Dress.new(),
	TradeJobs.Farmer.new(), TradeJobs.Woodward.new(), TradeJobs.Baker.new(), TradeJobs.Smith.new(),
	TradeJobs.Innkeeper.new(), TradeJobs.Hunter.new(),
	HouseholdJobs.Deadwood.new(), HouseholdJobs.Rest.new(),
]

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
		if p.alive and p.ai_enabled and (p.actions.is_empty() or _should_interrupt(p)):
			deciding.append(p)
	if deciding.is_empty():
		return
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
	for p in deciding:
		var best := {}
		if not p.actions.is_empty():
			if int(p.ai_cooldowns.get("interrupt", 0)) > tick:
				continue
			best = choose(world, p, tick, claims, sites)
			if best.is_empty() or not (best["kind"] in ["eat", "sleep"]):
				p.ai_cooldowns["interrupt"] = tick + INTERRUPT_RECHECK_TICKS
				continue  # nothing better to drop everything for
			JobSystem.abort(world, p)
			p.job_failed = false
		else:
			if p.job_failed:
				p.ai_cooldowns[p.job_kind] = tick + FAIL_COOLDOWN_TICKS
				p.job_failed = false
				var why := "%s: %s" % [p.job_kind, p.last_failure]
				failure_counts[why] = int(failure_counts.get(why, 0)) + 1
			best = choose(world, p, tick, claims, sites)
		p.job = ""
		p.job_kind = ""
		p.job_sites = []
		if best.is_empty():
			continue
		p.actions = best["actions"]
		p.job = best["tag"]
		p.job_kind = best["kind"]
		job_counts[p.job_kind] = int(job_counts.get(p.job_kind, 0)) + 1
		claims[p.job] = p.id
		for a in p.actions:
			if a.has("site"):
				p.job_sites.append(a["site"])
				sites[a["site"]] = true


## The best offer for one person right now ({} if none).
func choose(world: WorldState, p: Pawn, tick: int, claims: Dictionary, sites: Dictionary) -> Dictionary:
	var ctx := AIContext.new(world, p, tick, claims, sites)
	var best := {}
	for giver in givers:
		var kind := giver.kind()
		if int(p.ai_cooldowns.get(kind, 0)) > tick:
			continue
		var offer := giver.offer(ctx)
		if offer.is_empty():
			continue
		if best.is_empty() or float(offer["score"]) > float(best["score"]):
			best = offer
			best["kind"] = kind
	return best


## Starving or collapsing people stop whatever else they're doing.
static func _should_interrupt(p: Pawn) -> bool:
	if p.job_kind == "eat" or p.job_kind == "sleep" or p.asleep:
		return false
	return p.hunger < 15.0 or p.rest < 8.0
