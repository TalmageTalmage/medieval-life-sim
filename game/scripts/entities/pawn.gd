class_name Pawn
extends RefCounted
## A person (GDD §7). The player and every NPC share this model; the player is
## a pawn with a human controller attached (Phase 1b). Pure data plus small
## helpers: systems (needs, skills, opinions...) change it over time.

enum Status { FREE, SERF, NOBLE }
enum Sex { FEMALE, MALE }
const STATUS_NAMES := ["free", "serf", "noble"]

const SLOT_MAIN_HAND := "main_hand"
const SLOT_OFF_HAND := "off_hand"
const SLOT_BACK := "back"
const SLOT_CLOTHING := "clothing"
## Carry weight: 25 kg + 3 kg per point of Strength (GDD §8, §41).
const BASE_CARRY_KG := 25.0
const CARRY_KG_PER_STRENGTH := 3.0

var id: int = 0
var given_name: String = ""
var family_name: String = ""
var sex: Sex = Sex.FEMALE
## Day index of birth (negative = before the world began).
var birth_day: int = 0
var household_id: int = 0
var faction_id: String = ""
## Rank in the faction: "lord", "officer", "subject"...
var rank: String = "subject"
var status: Status = Status.FREE

## 1-10 each, indexed by Attributes.Id.
var attributes := PackedInt32Array([5, 5, 5, 5, 5, 5])
## skill id -> {"xp": float, "peak": int (highest level reached), "last_used": int (day)}
var skills: Dictionary = {}
var traits := PackedStringArray()

## Needs, 0-100 (GDD §32). Health is a single pool in Phase 1; body regions come in Phase 2.
var hunger: float = 100.0
var rest: float = 100.0
var health: float = 100.0
var asleep: bool = false
var alive: bool = true
var death_cause: String = ""
## The NPC food theft rule (GDD §17): at or below this Hunger a person with no food and no way
## to buy any steals it (Theft). 15 for everyone in Phase 1; a per-person value comes later.
var theft_threshold: float = Theft.THRESHOLD

var tile := Vector2i.ZERO
## Other pawn id -> "spouse", "parent", "child", "sibling".
var family: Dictionary = {}
## Other pawn id -> how far this pawn's opinion of them is from its starting value.
var opinion_deltas: Dictionary = {}
## Other pawn id -> opinion gained from fair trades (capped, GDD §7).
var trade_gains: Dictionary = {}
## Faction id -> reputation, -100 to +100.
var faction_rep: Dictionary = {}

var inventory := Inventory.new()
## A lit torch in hand burns out at this tick (0 = none). Lighting one uses the torch up;
## until then it lights the tiles around and makes its carrier seen from twice as far.
var torch_until: int = 0
## Slot -> stack id; SLOT_CLOTHING -> Array of stack ids. A two-handed item fills both hands.
var equipment: Dictionary = {}

## What the pawn is doing: a queue of action dictionaries run by JobSystem.
var actions: Array = []
## Walking: the next tile on the path, and how far toward it (0-1). For drawing.
var move_next := Vector2i.ZERO
var move_progress: float = 0.0
## Why the last action failed, if it did (for the inspector and the AI).
var last_failure: String = ""

## The AI (step 4b). Off for the player (Phase 1b).
var ai_enabled: bool = true
## The job the queue belongs to: its kind ("eat", "woodward"...) and its claim tag.
var job_kind: String = ""
var job: String = ""
## Set when the job's queue was dropped because an action failed.
var job_failed: bool = false
## Map sites the job will work at (trees, deadwood, field tiles), so others leave them be.
var job_sites: Array = []
## In the middle of a timed action that can't end before this tick (JobSystem skips the pawn till then).
var busy_until: int = 0
## Job kind -> tick before which the AI won't offer it again (after a failure).
var ai_cooldowns: Dictionary = {}


## Who owns what this pawn makes: their household, or themselves if they have none.
func owner_key() -> String:
	return Ownership.household(household_id) if household_id != 0 else Ownership.person(id)


func is_idle() -> bool:
	return actions.is_empty()


func full_name() -> String:
	return ("%s %s" % [given_name, family_name]).strip_edges()


func age_years(day: int) -> int:
	return floori(float(day - birth_day) / SimClock.DAYS_PER_YEAR)


func attribute(which: int) -> int:
	return attributes[which]


# --- Skills ----------------------------------------------------------------------

func skill_xp(skill_id: String) -> float:
	if not skills.has(skill_id):
		return 0.0
	return float(skills[skill_id]["xp"])


func skill_level(skill_id: String) -> int:
	return SkillSystem.level_for_xp(skill_xp(skill_id))


## Sets a skill to the start of a level (world creation, tests).
func set_skill_level(skill_id: String, level: int, day: int) -> void:
	skills[skill_id] = {"xp": SkillSystem.xp_for_level(level), "peak": level, "last_used": day}


## Adds XP for one use of a skill: base_xp x difficulty x (0.7 + 0.06 x primary attribute),
## times the pawn's learning traits (xp_mult). Returns the new level.
func gain_skill_xp(skill: SkillDef, base_xp: float, difficulty: float, day: int, xp_mult: float = 1.0) -> int:
	var gained := SkillSystem.xp_per_use(base_xp, difficulty, attribute(skill.primary_attribute)) * xp_mult
	var entry: Dictionary = skills.get(skill.id, {"xp": 0.0, "peak": 0, "last_used": day})
	entry["xp"] = float(entry["xp"]) + gained
	entry["last_used"] = day
	var level := SkillSystem.level_for_xp(entry["xp"])
	entry["peak"] = maxi(int(entry["peak"]), level)
	skills[skill.id] = entry
	return level


# --- Traits ----------------------------------------------------------------------

func has_trait(trait_id: String) -> bool:
	return traits.has(trait_id)


## The product of this pawn's traits' modifiers for `key` (1.0 if none apply).
func trait_multiplier(db: ContentDB, key: String) -> float:
	var result := 1.0
	for trait_id in traits:
		var t: TraitDef = db.traits.get(trait_id)
		if t != null:
			result *= t.modifiers.get(key, 1.0)
	return result


# --- Needs -----------------------------------------------------------------------

func is_hungry() -> bool:
	return hunger < NeedsSystem.HUNGRY


func is_starving() -> bool:
	return hunger < NeedsSystem.STARVING


func is_tired() -> bool:
	return rest < NeedsSystem.TIRED


func is_exhausted() -> bool:
	return rest < NeedsSystem.EXHAUSTED


## Tired: -10% speed and slower work; exhausted: -25% (GDD §32).
func speed_factor() -> float:
	if is_exhausted():
		return 0.75
	if is_tired():
		return 0.9
	return 1.0


## Eating restores 50 Hunger per meal.
func eat_meals(meals: float) -> void:
	hunger = minf(hunger + NeedsSystem.MEAL * meals, 100.0)


# --- Carrying and equipment ----------------------------------------------------------

func has_lit_torch(tick: int) -> bool:
	return torch_until > tick


func carry_capacity_kg(db: ContentDB) -> float:
	var capacity := BASE_CARRY_KG + CARRY_KG_PER_STRENGTH * attribute(Attributes.Id.STRENGTH)
	var pack := equipped(SLOT_BACK)
	if pack != null:
		capacity += db.item(pack.item_id).carry_bonus_kg
	return capacity


## Weight carried, not counting clothes being worn.
func carried_kg(db: ContentDB) -> float:
	var total := inventory.weight_kg(db)
	for stack_id in equipment.get(SLOT_CLOTHING, []):
		var s := inventory.find(stack_id)
		if s != null:
			total -= db.item(s.item_id).weight_kg(s.quantity)
	return total


func can_carry(db: ContentDB, item_id: String, qty: int) -> bool:
	return carried_kg(db) + db.item(item_id).weight_kg(qty) <= carry_capacity_kg(db) + 0.000001


func equipped(slot: String) -> ItemStack:
	if not equipment.has(slot) or slot == SLOT_CLOTHING:
		return null
	return inventory.find(int(equipment[slot]))


func worn_clothing() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for stack_id in equipment.get(SLOT_CLOTHING, []):
		var s := inventory.find(stack_id)
		if s != null:
			out.append(s)
	return out


## Equips a stack this pawn carries into the slot its item belongs in.
## Returns false if it can't be equipped.
func equip(stack: ItemStack, db: ContentDB) -> bool:
	if inventory.find(stack.id) == null:
		return false
	var slot := db.item(stack.item_id).slot
	if slot == ItemDef.Slot.MAIN_HAND:
		_free_hand(SLOT_MAIN_HAND)
		equipment[SLOT_MAIN_HAND] = stack.id
	elif slot == ItemDef.Slot.OFF_HAND:
		_free_hand(SLOT_OFF_HAND)
		equipment[SLOT_OFF_HAND] = stack.id
	elif slot == ItemDef.Slot.TWO_HANDED:
		_free_hand(SLOT_MAIN_HAND)
		_free_hand(SLOT_OFF_HAND)
		equipment[SLOT_MAIN_HAND] = stack.id
		equipment[SLOT_OFF_HAND] = stack.id
	elif slot == ItemDef.Slot.BACK:
		equipment[SLOT_BACK] = stack.id
	elif slot == ItemDef.Slot.CLOTHING:
		var worn: Array = equipment.get(SLOT_CLOTHING, [])
		for other in worn_clothing():
			if other.item_id == stack.item_id:
				worn.erase(other.id)
		worn.append(stack.id)
		equipment[SLOT_CLOTHING] = worn
	else:
		return false
	return true


func unequip(stack_id: int) -> void:
	for slot in equipment.keys():
		if slot == SLOT_CLOTHING:
			var worn: Array = equipment[slot]
			worn.erase(stack_id)
		elif int(equipment[slot]) == stack_id:
			equipment.erase(slot)


## Drops equipment references to stacks no longer carried (after giving or dropping things).
func forget_missing_equipment() -> void:
	for slot in equipment.keys():
		if slot == SLOT_CLOTHING:
			var worn: Array = equipment[slot]
			for stack_id in worn.duplicate():
				if inventory.find(stack_id) == null:
					worn.erase(stack_id)
		elif inventory.find(int(equipment[slot])) == null:
			equipment.erase(slot)


## Frees a hand, and the other hand too if it held the same two-handed item.
func _free_hand(slot: String) -> void:
	if not equipment.has(slot):
		return
	var stack_id := int(equipment[slot])
	for hand in [SLOT_MAIN_HAND, SLOT_OFF_HAND]:
		if equipment.has(hand) and int(equipment[hand]) == stack_id:
			equipment.erase(hand)


func get_state() -> Dictionary:
	return {
		"id": id, "given_name": given_name, "family_name": family_name, "sex": sex, "birth_day": birth_day,
		"household": household_id, "faction": faction_id, "rank": rank, "status": status,
		"attributes": attributes, "skills": skills, "traits": traits,
		"hunger": hunger, "theft_threshold": theft_threshold, "rest": rest, "health": health, "asleep": asleep, "alive": alive, "death_cause": death_cause,
		"tile": tile, "family": family, "opinion_deltas": opinion_deltas, "trade_gains": trade_gains,
		"faction_rep": faction_rep, "inventory": inventory.get_state(), "equipment": equipment, "torch_until": torch_until,
		"actions": actions, "move_next": move_next, "move_progress": move_progress, "last_failure": last_failure,
		"ai_enabled": ai_enabled, "job_kind": job_kind, "job": job, "job_failed": job_failed, "ai_cooldowns": ai_cooldowns,
		"job_sites": job_sites, "busy_until": busy_until,
	}


## A pawn rebuilt from get_state() (loading a save).
static func from_state(s: Dictionary) -> Pawn:
	var p := Pawn.new()
	p.id = int(s["id"])
	p.given_name = str(s["given_name"])
	p.family_name = str(s["family_name"])
	p.sex = int(s["sex"]) as Sex
	p.birth_day = int(s["birth_day"])
	p.household_id = int(s["household"])
	p.faction_id = str(s["faction"])
	p.rank = str(s["rank"])
	p.status = int(s["status"]) as Status
	p.attributes = PackedInt32Array(s["attributes"])
	p.skills = s["skills"]
	p.traits = PackedStringArray(s["traits"])
	p.hunger = float(s["hunger"])
	p.theft_threshold = float(s.get("theft_threshold", Theft.THRESHOLD))  # not in saves before 9a
	p.rest = float(s["rest"])
	p.health = float(s["health"])
	p.asleep = bool(s["asleep"])
	p.alive = bool(s["alive"])
	p.death_cause = str(s["death_cause"])
	p.tile = s["tile"]
	p.family = s["family"]
	p.opinion_deltas = s["opinion_deltas"]
	p.trade_gains = s["trade_gains"]
	p.faction_rep = s["faction_rep"]
	p.inventory = Inventory.from_state(s["inventory"])
	p.equipment = s["equipment"]
	p.torch_until = int(s["torch_until"])
	p.actions = s["actions"]
	p.move_next = s["move_next"]
	p.move_progress = float(s["move_progress"])
	p.last_failure = str(s["last_failure"])
	p.ai_enabled = bool(s["ai_enabled"])
	p.job_kind = str(s["job_kind"])
	p.job = str(s["job"])
	p.job_failed = bool(s["job_failed"])
	p.ai_cooldowns = s["ai_cooldowns"]
	p.job_sites = s["job_sites"]
	p.busy_until = int(s["busy_until"])
	return p
