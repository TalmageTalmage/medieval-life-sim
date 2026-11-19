class_name Law
extends SimSystem
## Crimes, witnesses and reports (GDD §17, §35, §37).
##
## Every crime is kept in WorldState.crimes with who saw it (Sight.witnesses, settled the moment
## it's done), the owner wronged ("victim") and any details (a theft's place and goods).
##
## Theft (food, the lord's deer or timber, someone's harvest): each witness outside the thief's
## household thinks 15 worse of the thief at once, a witness who was robbed 40 worse.
##
## Reporting: a witness outside the criminal's household tells the lord's officers (the reeve, the
## steward or the lord) the next time they meet: both awake, within 4 tiles, with nothing between
## them (Sight.clear_line). An officer who saw it knows at once. Once a crime is reported (once):
##   - the criminal's reputation with the officer's faction changes by the faction's
##     crime_reputation (theft -10, poaching -15, timber theft -10; any other crime -10),
##   - for a theft, those robbed who didn't see it learn who did it: 40 worse.
## Checked every 10 ticks (about 3 tiles of walking).

const PERIOD_TICKS := 10
const MEET_TILES := 4.0
## The crimes that are theft from someone (GDD §37: felling the lord's trees or hunting his deer
## without a licence counts).
const THEFTS := ["theft", "poaching", "timber_theft"]
const OTHER_CRIME_REPUTATION := -10
## Ranks that hear reports.
const OFFICER_RANKS := ["officer", "lord"]


func get_id() -> StringName:
	return &"law"


func run(world: WorldState, _tick: int) -> void:
	if world.unreported.is_empty():
		return
	var officers := officers_of(world)
	for crime_id: int in world.unreported.duplicate():
		var crime: Dictionary = world.crimes[crime_id]
		for witness_id: int in crime["reporters"]:
			var witness: Pawn = world.people.get(witness_id)
			if witness == null or not witness.alive or witness.asleep:
				continue
			var heard_by := _meets(world, witness, officers, int(crime["pawn"]))
			if heard_by != null:
				report(world, crime, witness, heard_by)
				break


## Records a crime with everyone who saw it, applies what the witnesses of a theft think, and
## reports it at once if an officer saw it. details may name the "victim" (the owner wronged;
## otherwise the subject's owner, or the subject itself when it's an owner key). Returns the record.
static func record(world: WorldState, criminal: Pawn, crime: String, subject: String, details: Dictionary = {}) -> Dictionary:
	var victim := str(details.get("victim", ""))
	if victim == "":
		victim = subject if Ownership.kind_of(subject) in ["person", "household", "faction"] \
			else world.ownership.owner_of(subject)
	var witnesses := Sight.witnesses(world, criminal, criminal.tile)
	var reporters: Array[int] = []
	for witness_id in witnesses:
		if not _same_household(criminal, world.people[witness_id]):
			reporters.append(witness_id)
	var rec := {"id": world.ids.next("crime"), "crime": crime, "pawn": criminal.id, "tile": criminal.tile,
		"tick": world.clock.tick, "subject": subject, "victim": victim, "witnesses": witnesses,
		"reporters": reporters, "reported": {}}
	rec.merge(details)
	world.crimes[int(rec["id"])] = rec
	var event := rec.duplicate()
	event["type"] = "crime"
	world.record_event(event)
	if THEFTS.has(crime):
		var robbed := victims(world, victim)
		for witness_id in reporters:
			OpinionSystem.change(world, world.people[witness_id], criminal,
				OpinionSystem.THEFT_VICTIM if robbed.has(witness_id) else OpinionSystem.THEFT_WITNESS)
	if not reporters.is_empty():
		world.unreported.append(int(rec["id"]))
		for witness_id in reporters:
			var w: Pawn = world.people[witness_id]
			if OFFICER_RANKS.has(w.rank):
				report(world, rec, w, w)  # an officer saw it
				break
	return rec


## A witness tells an officer of a crime: the criminal's name with the faction suffers, and
## those robbed learn who did it.
static func report(world: WorldState, crime: Dictionary, witness: Pawn, officer: Pawn) -> void:
	if not (crime["reported"] as Dictionary).is_empty():
		return
	crime["reported"] = {"tick": world.clock.tick, "by": witness.id, "to": officer.id}
	world.unreported.erase(int(crime["id"]))
	var criminal: Pawn = world.people.get(int(crime["pawn"]))
	var faction: Faction = world.factions.get(officer.faction_id)
	if criminal != null and faction != null:
		Reputation.change(criminal, faction.id, reputation_for(faction, str(crime["crime"])))
	if criminal != null and THEFTS.has(crime["crime"]):
		var saw: Array = crime["witnesses"]
		for victim_id in victims(world, str(crime["victim"])):
			var v: Pawn = world.people.get(victim_id)
			if v != null and v.alive and v != criminal and not saw.has(victim_id):
				OpinionSystem.change(world, v, criminal, OpinionSystem.THEFT_VICTIM)
	world.record_event({"type": "report", "crime_id": crime["id"], "by": witness.id, "to": officer.id})
	world.stats["reports"] = int(world.stats.get("reports", 0)) + 1


static func reputation_for(faction: Faction, crime: String) -> int:
	return int(faction.crime_reputation.get(crime, OTHER_CRIME_REPUTATION))


## The living officers (reeves, stewards, lords), by id.
static func officers_of(world: WorldState) -> Array[Pawn]:
	var out: Array[Pawn] = []
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive and OFFICER_RANKS.has(p.rank):
			out.append(p)
	return out


## The first officer (by id) the witness meets now who can hear the report: not the criminal,
## nor of the criminal's household. null if none.
static func _meets(world: WorldState, witness: Pawn, officers: Array[Pawn], criminal_id: int) -> Pawn:
	var criminal: Pawn = world.people.get(criminal_id)
	for officer in officers:
		if officer.asleep or officer.id == criminal_id or (criminal != null and _same_household(criminal, officer)):
			continue
		if officer == witness:
			return officer
		if Vector2(witness.tile).distance_to(Vector2(officer.tile)) <= MEET_TILES \
				and Sight.clear_line(world, witness.tile, officer.tile):
			return officer
	return null


static func _same_household(a: Pawn, b: Pawn) -> bool:
	return a.household_id != 0 and a.household_id == b.household_id


## The people robbed when goods of this owner are taken: the person, the household's members,
## or a faction's leader (the lord, for his grain, deer and trees).
static func victims(world: WorldState, owner: String) -> Array[int]:
	var out: Array[int] = []
	match Ownership.kind_of(owner):
		"person":
			out.append(Ownership.id_of(owner).to_int())
		"household":
			var h: Household = world.households.get(Ownership.id_of(owner).to_int())
			if h != null:
				for member_id in h.member_ids:
					out.append(member_id)
		"faction":
			var f: Faction = world.factions.get(Ownership.id_of(owner))
			if f != null and f.leader_id != 0:
				out.append(f.leader_id)
	return out


## A crime's line for the inspector and the sim: "theft of 2 bread loaf from ..." is built there;
## this is whether and to whom it was reported.
static func report_state(world: WorldState, crime: Dictionary) -> String:
	if (crime["reporters"] as Array).is_empty():
		return "unseen" if (crime["witnesses"] as Array).is_empty() else "seen only by the household"
	var rep: Dictionary = crime["reported"]
	if rep.is_empty():
		return "seen by %d, not reported yet" % (crime["reporters"] as Array).size()
	var officer: Pawn = world.people.get(int(rep["to"]))
	return "seen by %d, reported to %s" % [(crime["reporters"] as Array).size(),
		officer.full_name() if officer != null else "an officer"]
