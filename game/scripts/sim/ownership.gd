class_name Ownership
extends RefCounted
## The ownership core (GDD §12), shared by the AI, law, trade and the UI.
##
## Owners are keys:
##   "person:12"  "household:3"  "faction:barony_of_hale"  "commons:hamlet"  "nobody"  "disputed"
## Item stacks carry their owner themselves. Everything else (plots, buildings,
## workstations, the lord's forest, a herd) has a record here keyed by a subject
## name, with its owner and any claims on it.
##
## Rights are grants that let someone do something with what another owns:
## issued, lent, rented, communal, entrusted or licensed. A grant names the
## right ("cutting_licence", "use", "handle"), the subject, and the grantee:
##   "person:12", "household:3", "residents:hamlet", "members:barony_of_hale", "everyone".
##
## The checks return a verdict: {"allowed": bool, "crime": String, "reason": String}.
## A refused action with a crime ("theft", "poaching", "timber_theft") is
## something a person can still do, unlawfully; one without a crime simply isn't allowed.

enum RightKind { ISSUED, LENT, RENTED, COMMUNAL, ENTRUSTED, LICENSED }
const RIGHT_KIND_NAMES := ["issued", "lent", "rented", "communal", "entrusted", "licensed"]
enum ClaimBasis { DEED, PURCHASE, INHERITANCE, CONQUEST, MADE_IT, FOUND_IT, POSSESSION }

const NOBODY := "nobody"
const DISPUTED := "disputed"
const EVERYONE := "everyone"
## Using a thing (an oven, a bed, a stall).
const RIGHT_USE := "use"
## Moving and taking an owner's goods on their behalf (the reeve with the lord's grain).
## Its subject is goods_of(owner).
const RIGHT_HANDLE := "handle"
## The crime committed by doing something that needs a right you don't hold.
const CRIME_FOR_RIGHT := {"cutting_licence": "timber_theft", "hunting_licence": "poaching", "deadwood_gathering": "theft"}

## subject -> {"owner": String, "claims": Array of {"claimant", "basis", "strength", "day"}}
var records: Dictionary = {}
## grant id -> {"id", "kind", "right", "subject", "grantee", "grantor", "from_day", "until_day"}
var grants: Dictionary = {}
var _next_grant := 1


static func person(pawn_id: int) -> String:
	return "person:%d" % pawn_id


static func household(household_id: int) -> String:
	return "household:%d" % household_id


static func faction(faction_id: String) -> String:
	return "faction:" + faction_id


static func commons(settlement: String) -> String:
	return "commons:" + settlement


static func residents(settlement: String) -> String:
	return "residents:" + settlement


static func members(faction_id: String) -> String:
	return "members:" + faction_id


## The subject for rights over everything an owner owns ("goods:faction:barony_of_hale").
static func goods_of(owner_key: String) -> String:
	return "goods:" + owner_key


static func kind_of(key: String) -> String:
	return key.get_slice(":", 0)


static func id_of(key: String) -> String:
	return key.substr(key.find(":") + 1) if key.contains(":") else ""


# --- Owners and claims ----------------------------------------------------------

func set_owner(subject: String, owner_key: String) -> void:
	if not records.has(subject):
		records[subject] = {"owner": owner_key, "claims": []}
	else:
		records[subject]["owner"] = owner_key


func owner_of(subject: String) -> String:
	return str(records[subject]["owner"]) if records.has(subject) else NOBODY


## Records a claim. Phase 1 keeps claims without resolving them; faction law
## decides between them and unused claims fade from Phase 6.
func add_claim(subject: String, claimant: String, basis: ClaimBasis, strength: float, day: int) -> void:
	if not records.has(subject):
		set_owner(subject, NOBODY)
	var claims: Array = records[subject]["claims"]
	claims.append({"claimant": claimant, "basis": basis, "strength": strength, "day": day})


# --- Rights -------------------------------------------------------------------------

## Grants a right and returns its id. until_day -1 = until revoked.
func grant(kind: RightKind, right: String, subject: String, grantee: String, grantor: String,
		from_day: int, until_day: int = -1) -> int:
	var grant_id := _next_grant
	_next_grant += 1
	grants[grant_id] = {"id": grant_id, "kind": kind, "right": right, "subject": subject, "grantee": grantee,
		"grantor": grantor, "from_day": from_day, "until_day": until_day}
	return grant_id


func revoke(grant_id: int) -> void:
	grants.erase(grant_id)


func holds_right(world: WorldState, pawn: Pawn, right: String, subject: String, day: int) -> bool:
	for grant_id in grants:
		var g: Dictionary = grants[grant_id]
		if g["right"] != right or g["subject"] != subject:
			continue
		if day < int(g["from_day"]) or (int(g["until_day"]) >= 0 and day > int(g["until_day"])):
			continue
		if is_in(world, pawn, str(g["grantee"])):
			return true
	return false


## Whether a pawn is the grantee or belongs to the group it names.
func is_in(world: WorldState, pawn: Pawn, grantee: String) -> bool:
	match kind_of(grantee):
		"everyone":
			return true
		"person":
			return grantee == person(pawn.id)
		"household":
			return grantee == household(pawn.household_id)
		"residents":
			var h: Household = world.households.get(pawn.household_id)
			return h != null and residents(h.settlement) == grantee
		"members":
			return grantee == members(pawn.faction_id)
	return false


## Whether something owned by `owner_key` is the pawn's own: theirs or their household's.
func belongs_to(pawn: Pawn, owner_key: String) -> bool:
	return owner_key == person(pawn.id) or (pawn.household_id != 0 and owner_key == household(pawn.household_id))


# --- Checks ------------------------------------------------------------------------

## May the pawn take this stack (pick it up, eat it, move it)?
func check_take(world: WorldState, pawn: Pawn, stack: ItemStack, day: int) -> Dictionary:
	var owner := stack.owner
	if owner == NOBODY:
		return _yes("unowned")
	if owner == DISPUTED:
		return _yes("disputed: taking it is a claim")
	if belongs_to(pawn, owner):
		return _yes("own")
	if kind_of(owner) == "commons" and _settlement_of(world, pawn) == id_of(owner):
		return _yes("commons")
	if holds_right(world, pawn, RIGHT_HANDLE, goods_of(owner), day):
		return _yes("entrusted")
	return _no("theft", "belongs to " + owner)


## May the pawn use a thing with a record (a workstation, a plot, a bed)?
func check_use(world: WorldState, pawn: Pawn, subject: String, day: int) -> Dictionary:
	var owner := owner_of(subject)
	if owner == NOBODY or belongs_to(pawn, owner):
		return _yes("own" if owner != NOBODY else "unowned")
	if kind_of(owner) == "commons" and _settlement_of(world, pawn) == id_of(owner):
		return _yes("commons")
	if holds_right(world, pawn, RIGHT_USE, subject, day):
		return _yes("granted")
	return _no("", "belongs to " + owner)


## May the pawn do a recipe at a subject (e.g. fell a tree in "lords_forest")?
func check_recipe(world: WorldState, pawn: Pawn, recipe: RecipeDef, subject: String, day: int) -> Dictionary:
	if recipe.required_right == "":
		return _yes("no right needed")
	return check_right(world, pawn, recipe.required_right, subject, day)


## May the pawn do what a right covers at a subject (hunt the lord's deer: "hunting_licence"
## in "lords_forest")? Refused, it is the right's crime (poaching).
func check_right(world: WorldState, pawn: Pawn, right: String, subject: String, day: int) -> Dictionary:
	if belongs_to(pawn, owner_of(subject)):
		return _yes("own")
	if holds_right(world, pawn, right, subject, day):
		return _yes(right)
	return _no(CRIME_FOR_RIGHT.get(right, "theft"), "needs " + right)


func _settlement_of(world: WorldState, pawn: Pawn) -> String:
	var h: Household = world.households.get(pawn.household_id)
	return h.settlement if h != null else ""


static func _yes(reason: String) -> Dictionary:
	return {"allowed": true, "crime": "", "reason": reason}


static func _no(crime: String, reason: String) -> Dictionary:
	return {"allowed": false, "crime": crime, "reason": reason}


func get_state() -> Dictionary:
	return {"records": records, "grants": grants, "next_grant": _next_grant}


func set_state(state: Dictionary) -> void:
	records = state["records"]
	grants = state["grants"]
	_next_grant = int(state["next_grant"])
