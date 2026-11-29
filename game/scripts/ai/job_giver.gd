class_name JobGiver
extends RefCounted
## A source of jobs for the utility AI. offer() looks at one person's situation
## and either offers nothing ({}) or a job: a score (higher wins), a tag that
## claims it so nobody else takes the same one, and the queue of actions.
##
## Score guide: 100 urgent needs, 90 night's sleep, 75-80 meals, 64-72 household
## chores (cooking, water, grain, the hearth), 50-60 the trade, 45 deadwood, 1 resting.


func kind() -> String:
	return "job"


func offer(_ctx: AIContext) -> Dictionary:
	return {}


static func job(score: float, tag: String, actions: Array) -> Dictionary:
	return {"score": score, "tag": tag, "actions": actions}


## The place reference for the pawn's household stores.
static func home_ref(ctx: AIContext) -> String:
	return "home:%d" % ctx.household.id


## An action whose failure doesn't end the job (a drop of what may not have come).
static func _optional(a: Dictionary) -> Dictionary:
	a["optional"] = true
	return a


## Carry some of a station's pile home.
static func haul_home(ctx: AIContext, s: Station, item_id: String, qty: int) -> Array:
	return [JobScripts.go(s.tile), JobScripts.take("station:%d" % s.id, item_id, qty),
		JobScripts.go(ctx.household.home_tile), JobScripts.drop(home_ref(ctx), item_id)]
