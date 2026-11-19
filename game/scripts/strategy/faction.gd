class_name Faction
extends RefCounted
## A faction (GDD §16). Phase 1 has one, the Barony of Hale. Territory,
## treasury, diplomacy and war arrive in Phases 4-5.

var id: String = ""
var display_name: String = ""
## The ruling pawn (the lord).
var leader_id: int = 0
## Settlement id of its seat.
var seat: String = ""
## Reputation change for each crime once it is reported (GDD §37). Each faction can differ.
var crime_reputation: Dictionary = {"theft": -10, "poaching": -15, "timber_theft": -10}


func owner_key() -> String:
	return Ownership.faction(id)


func get_state() -> Dictionary:
	return {"id": id, "name": display_name, "leader": leader_id, "seat": seat, "crime_reputation": crime_reputation}


static func from_state(s: Dictionary) -> Faction:
	var f := Faction.new()
	f.id = str(s["id"])
	f.display_name = str(s["name"])
	f.leader_id = int(s["leader"])
	f.seat = str(s["seat"])
	f.crime_reputation = s["crime_reputation"]
	return f
