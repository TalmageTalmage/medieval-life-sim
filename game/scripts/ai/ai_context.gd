class_name AIContext
extends RefCounted
## What one person knows when choosing their next job: the time, their
## household and its stores, and which jobs others have already taken.

## The daily rhythm (Phase 1 defaults; the planner and light refine it later).
const WORK_START := 6.0
const WORK_HOURS := 11.0  # x the work_day_mult trait (Industrious / Lazy)
const BEDTIME := 21.0
const WAKE_HOUR := 5.0
const MEALTIMES := [[6.5, 9.0], [17.5, 20.0]]
const ADULT_AGE := 14
## Ready-to-eat food, in the order people prefer to eat it (fresh before keeping food).
const FOOD_PREFERENCE := ["pottage", "venison_roast", "bread", "venison_smoked", "venison_salted"]
## When people eat (GDD §33): below a hunger set by the household's ration (about 2
## meals a day normally, 1.5 on a reduced ration, 1 on a minimal one), when starving, or
## at mealtimes for a top-up on a normal ration. Hunger drains 4 an hour; a meal gives 50.
const EAT_BELOW := {"normal": 50.0, "reduced": 38.0, "minimal": 25.0}
const STARVING_BELOW := 20.0
const TOP_UP_BELOW := 75.0

var world: WorldState
var db: ContentDB
var pawn: Pawn
var household: Household
var tick: int
var hour: float
var day: int
## Job tag -> pawn id, for jobs other people are doing.
var claims: Dictionary
## Tiles of sites in other people's queues (trees, deadwood, field tiles).
var claimed_sites: Dictionary


func _init(target: WorldState, who: Pawn, now: int, taken: Dictionary, sites: Dictionary) -> void:
	world = target
	db = target.content
	pawn = who
	household = target.households.get(who.household_id)
	tick = now
	hour = target.clock.hour_of_day()
	day = target.clock.day_index()
	claims = taken
	claimed_sites = sites


func is_adult() -> bool:
	return pawn.age_years(day) >= ADULT_AGE


func is_work_time() -> bool:
	return is_adult() and hour >= WORK_START and hour < work_end()


## The hour this person's work day ends: 2 hours later on the woodward's long days (D47).
func work_end() -> float:
	var longer := HouseholdPlanner.LONG_DAY_HOURS if household != null and bool(household.plan.get("long_days", false)) else 0.0
	return WORK_START + WORK_HOURS * pawn.trait_multiplier(db, "work_day_mult") + longer


func is_night() -> bool:
	return hour >= BEDTIME or hour < WAKE_HOUR


func is_mealtime() -> bool:
	for span in MEALTIMES:
		if hour >= span[0] and hour < span[1]:
			return true
	return false


func is_daytime() -> bool:
	return hour >= WAKE_HOUR + 0.5 and hour < BEDTIME - 0.5


## Free for this pawn: nobody else has the job.
func is_free(tag: String) -> bool:
	return not claims.has(tag) or claims[tag] == pawn.id


func has_home() -> bool:
	return household != null and household.home_tile.x >= 0


func members() -> int:
	return household.member_ids.size() if household != null else 1


## How much of an item the household holds at home (its own stacks only).
func home_count(item_id: String) -> int:
	return household.stores.count(item_id, household.owner_key()) if household != null else 0


## Whether someone with this hunger eats now, on the household's ration.
func would_eat(hunger: float) -> bool:
	var ration := ration()
	return hunger < STARVING_BELOW or hunger < float(EAT_BELOW.get(ration, 50.0)) \
		or (ration == "normal" and is_mealtime() and hunger < TOP_UP_BELOW)


## Members awake who would eat now: who a cook cooks for. Households cook for the meal at
## hand rather than keeping a pot ready; a batch's second portion keeps a day (GDD §28).
func eaters_now() -> int:
	if household == null:
		return 1 if would_eat(pawn.hunger) else 0
	var n := 0
	for member_id in household.member_ids:
		var m: Pawn = world.people.get(member_id)
		if m != null and m.alive and not m.asleep and would_eat(m.hunger):
			n += 1
	return n


## Whether the household has a cooking pot at home or in this person's hands (D39).
func has_pot() -> bool:
	if household == null:
		return false
	return home_count("pot") > 0 or pawn.inventory.count("pot", household.owner_key()) > 0


## Whether pottage can be cooked: with a pot, or without one while pots aren't needed (D40).
func can_cook_pottage() -> bool:
	return not world.pots_needed or has_pot()


## How the household cooks its grain: as pottage in a pot, or as gruel without one, at half the
## meals a kilo (D51). Returns the recipe.
func grain_recipe() -> RecipeDef:
	return db.recipe("cook_pottage" if can_cook_pottage() else "cook_gruel")


func ready_meals() -> float:
	var total := 0.0
	for item_id in FOOD_PREFERENCE:
		total += db.item(item_id).meals_in(home_count(item_id))
	return total


## The food a person would eat now from the household's stores, or "".
func ready_food_at_home() -> String:
	for item_id in FOOD_PREFERENCE:
		var d := db.item(item_id)
		if home_count(item_id) >= ceili(d.units_per_display_unit() / d.meals):
			return item_id
	return ""


## Food the pawn is carrying, or "".
func ready_food_carried() -> String:
	for item_id in FOOD_PREFERENCE:
		var d := db.item(item_id)
		if pawn.inventory.count(item_id) >= ceili(d.units_per_display_unit() / d.meals):
			return item_id
	return ""


func home_station(def_id: String) -> Station:
	return JobScripts.household_station(world, household.id, def_id) if household != null else null


func home_stations(def_id: String) -> Array[Station]:
	var out: Array[Station] = []
	if household == null:
		return out
	for s in world.stations_of(def_id):
		if s.household_id == household.id:
			out.append(s)
	return out


## The nearest station of a kind this pawn may use, or null.
func nearest_usable(def_id: String) -> Station:
	var best: Station = null
	var best_d := INF
	for s in world.stations_of(def_id):
		if not world.ownership.check_use(world, pawn, s.subject(), day)["allowed"]:
			continue
		var d := Vector2(pawn.tile).distance_squared_to(Vector2(s.tile))
		if d < best_d:
			best_d = d
			best = s
	return best


## Room left to carry, in kg.
func room_kg() -> float:
	return pawn.carry_capacity_kg(db) - pawn.carried_kg(db)


func has_tool(item_id: String) -> bool:
	for stack in pawn.inventory.stacks:
		if stack.item_id == item_id and stack.durability > 0:
			return true
	return false


## Actions to fetch a tool from home first, if the pawn isn't carrying one. Empty
## array if already carried; null if there's none at home either.
func fetch_tool(item_id: String) -> Variant:
	if has_tool(item_id):
		return []
	if household == null or home_count(item_id) <= 0:
		return null
	return [JobScripts.go(household.home_tile), JobScripts.take("home:%d" % household.id, item_id, 1)]


## Field tiles held by the household, column by column.
func own_field_tiles() -> Array[Vector2i]:
	if household == null:
		var none: Array[Vector2i] = []
		return none
	return household.field_tiles


## The lord's barn in the household's settlement (where its grain may be kept).
func barn() -> Station:
	return nearest_usable("barn")


## Grain the household must keep as seed (from its plan).
func seed_reserve() -> int:
	if household == null:
		return 0
	return int(plan().get("seed", {}).get("reserve_g", HouseholdPlanner.seed_reserve(world, household)))


# --- The household's plan (HouseholdPlanner) -------------------------------------------

func plan() -> Dictionary:
	return household.plan if household != null else {}


## "normal", "reduced" (1.5 meals a day) or "minimal" (1 meal a day).
func ration() -> String:
	return str(plan().get("food", {}).get("ration", "normal"))


func fuel_urgency() -> float:
	return float(plan().get("fuel", {}).get("urgency", 0.0))


## Let the hearth go out between meals: the household is nearly out of fuel.
func fuel_rationing() -> bool:
	return bool(plan().get("fuel", {}).get("ration", false))


## Highest priority (0-1) of the agenda's tasks of this kind (and item, if given).
func priority(task: String, item_id: String = "") -> float:
	var best := 0.0
	for entry in plan().get("agenda", []):
		if entry["task"] == task and (item_id == "" or entry.get("item", "") == item_id):
			best = maxf(best, float(entry["priority"]))
	return best


## A job score raised by the agenda: up to +50% (GDD §33), but never above the
## work ceiling, so pressing work still gives way to meals, chores and fetching fuel.
func boosted(score: float, task: String, item_id: String = "") -> float:
	var raised := score * (1.0 + HouseholdPlanner.AGENDA_BOOST * priority(task, item_id))
	return minf(raised, maxf(score, HouseholdPlanner.WORK_CEILING))


## The stock the trade keeps of a good (0 if making it doesn't pay, or it's not their trade).
func target(item_id: String, fallback: int = 0) -> int:
	var targets: Dictionary = plan().get("targets", {})
	if plan().is_empty():
		return fallback
	return int(targets.get(item_id, 0))
