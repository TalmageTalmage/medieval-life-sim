class_name Reputation
extends RefCounted
## Faction reputation (GDD §7): an attribute every person has for every faction,
## -100 to +100. It changes only through witnessed deeds or gossip (and, from
## Phase 5, passes along alliances).

const MIN := -100
const MAX := 100
## Upper bound of each tier, lowest first.
const TIERS := [[-75, "Hated"], [-40, "Hostile"], [-10, "Distrusted"], [9, "Neutral"], [39, "Respected"], [74, "Honored"], [100, "Sworn"]]


static func value(pawn: Pawn, faction_id: String) -> int:
	return int(pawn.faction_rep.get(faction_id, 0))


## Changes a reputation and returns the new value (clamped to -100..100).
static func change(pawn: Pawn, faction_id: String, delta: int) -> int:
	var v := clampi(value(pawn, faction_id) + delta, MIN, MAX)
	if v == 0:
		pawn.faction_rep.erase(faction_id)
	else:
		pawn.faction_rep[faction_id] = v
	return v


static func tier(rep: int) -> String:
	for entry in TIERS:
		if rep <= int(entry[0]):
			return entry[1]
	return "Sworn"
