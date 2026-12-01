class_name WorldState
extends RefCounted
## The whole simulated world. It holds no nodes, so it runs the same headless,
## in tests, or behind the game's renderer. It only ever advances through step().
##
## Each step runs the systems due on that tick, in registration order, then
## advances the clock. At midnight it checks the ledger and records the day's
## state hash: two worlds from the same seed must produce identical hashes.

signal day_ended(day: int, hash_hex: String)

## Phase 1 map: 18 x 6 chunks = 576 x 192 tiles (GDD §21).
const MAP_WIDTH_CHUNKS := 18
const MAP_HEIGHT_CHUNKS := 6

var world_seed: int
## Items, recipes, workstations, plants, animals and skills (read-only, shared).
var content: ContentDB
var clock: SimClock
var rng: RngStreams
var ledger: Ledger
var plan: WorldPlan
var map: WorldMap
var daily_hashes := PackedStringArray()
## Every ledger mismatch found so far, prefixed with its day.
var ledger_problems := PackedStringArray()

var ids := IdAllocator.new()
var people: Dictionary = {}  # pawn id -> Pawn
var households: Dictionary = {}  # household id -> Household
var factions: Dictionary = {}  # faction id -> Faction
var ownership := Ownership.new()
## The bulk boards and the deals struck on them.
var market: Market
## Paid services under way (repairs).
var services := Services.new()
## Carts on the cart route: cart id -> Cart.
var carts: Dictionary = {}
## Stalls on market day: settlement -> {household id: {"pawn": id, "day": day}} (see Shops).
var stalls: Dictionary = {}
## Today's weather and the sky (drawn by WeatherSystem).
var weather := Weather.new()

## Things on the map.
var buildings: Dictionary = {}  # building id -> Building
var stations: Dictionary = {}  # station id -> Station
var ground: Dictionary = {}  # tile -> Inventory (items lying on the ground)
var trees: Dictionary = {}  # tile -> {"stage": "mature" | "sapling", "since": day}
var deadwood: Dictionary = {}  # tile -> bundles lying there
var crops: Dictionary = {}  # tile -> {"plant": id, "sown_day": int, "owner": String, "yield": 0-1 (if hurt)}
var fields: Dictionary = {}  # tile -> owner key of the field strip
var field_plants: Dictionary = {}  # field tile -> the crop it's for, where not wheat (the farms' flax plots, D38)
## Wild animals on the map (the lord's deer): animal id -> Animal (see FaunaSystem).
var animals: Dictionary = {}
## Fire (see FireSystem): burning tiles -> {"kind", "intensity", "fuel", "full"}; tiles burned
## out -> the day they did; lit torches lying on the ground -> the tick they burn out.
var fires: Dictionary = {}
var burnt: Dictionary = {}
var dropped_torches: Dictionary = {}
## Fire alarms raised (FireSystem): {"tile", "tick", "by", "helped": {pawn id: true}}.
var alarms: Array[Dictionary] = []
## Tiles put out with water (FireSystem): tile -> the tick they're dry again.
var soaked: Dictionary = {}
## Loans between households (Credit): loan id -> {"id", "lender", "borrower" (household ids),
## "amount_f", "day", "due_day", "repaid_f"}. Kept once repaid: an unpaid one is the lender's claim.
var loans: Dictionary = {}
## Today's hires (Labour): hire id -> {"id", "day", "settlement", "employer" (household id),
## "worker" (pawn id), "task", "wage_f", "worked", "paid", "grants" (the day's rights)}.
var hires: Dictionary = {}
## Whether NPCs steal food by the rule of GDD §17 (Theft). On since the balance pass's 14e3 (D50;
## it was off from D28, so the economy was built and balanced without it first), with the same
## rule for everyone (D54). The console's `theft off` turns it off.
var npc_theft := true
## Whether pottage needs a pot (D39). On since the balance pass's 14e (D50; it was off from D40):
## with it off, pots are still made, sold and worn, but a household without one still cooks.
## The console's `pots off` turns it off.
var pots_needed := true
## Whether households keep §C3's wants (D30; on since the balance pass's 14e2, D50): a savings
## target of 4 days of food, tools mended or replaced at 40% once it's met, and spending above
## twice it. Off, they keep Phase 1's comforts (a half year's coin costs saved first). The
## console's `wants off` turns it off.
var wants := true
## Every crime (Law.record): crime id -> {"id", "crime", "pawn", "tile", "tick", "subject", "victim",
## "witnesses", "reporters" (the witnesses who'd tell), "reported": {} or {"tick", "by", "to"},
## and any details}. Kept for good: reports, and later the chronicle, need them.
var crimes: Dictionary = {}
## Ids of the crimes someone could still report, oldest first (worked out again on loading).
var unreported: Array[int] = []
## Recent happenings other systems react to (crimes, with their witnesses, now; fires and deaths
## later). Newest last.
var events: Array[Dictionary] = []
const MAX_EVENTS := 500
## Dev counters (work done in the dark, torches lit...), not part of the world's state.
var stats: Dictionary = {}
## What didn't fit when this world was loaded from a save (from_save_state); empty otherwise.
var load_warnings := PackedStringArray()
## One sample of each settlement per closed day, oldest first, for the economy dashboard
## (EconomyStats.sample; not part of the state, but saved).
var economy_history: Array[Dictionary] = []
const ECONOMY_DAYS := 120

var _systems: Array[Dictionary] = []  # {"system": SimSystem, "period": int, "offset": int}
var _people_ids_cache: Array[int] = []
var _people_ids_dirty := true
var _animal_ids_cache: Array[int] = []
var _animal_list_cache: Array[Animal] = []
var _animal_ids_dirty := true
## The utility AI, kept for its dev statistics.
var ai: AISystem
var _station_at: Dictionary = {}  # tile -> station id
var _stations_by_def: Dictionary = {}  # def id -> Array[Station] in id order
var _building_at: Dictionary = {}  # floor tile -> building id
var _inventory_places: Dictionary = {}  # inventory instance id -> settlement (a cache)
var _pathfinder: Pathfinder = null


func _init(seed_value: int) -> void:
	world_seed = seed_value
	content = ContentDB.shared()
	clock = SimClock.new()
	rng = RngStreams.new(world_seed)
	ledger = Ledger.new()
	plan = WorldPlan.new(world_seed, MAP_WIDTH_CHUNKS * WorldMap.CHUNK_SIZE, MAP_HEIGHT_CHUNKS * WorldMap.CHUNK_SIZE)
	map = WorldMap.new(plan, MAP_WIDTH_CHUNKS, MAP_HEIGHT_CHUNKS)
	ledger.add_counter(_count_items)
	market = Market.new(content)
	# Core systems, always in this order. The weather comes first, so every other system
	# sees the day's weather. At dawn the market turns over, then households plan and
	# post their orders, before the AI acts on the plans.
	add_system(WeatherSystem.new(), SimClock.TICKS_PER_HOUR)
	add_system(MarketSystem.new(), SimClock.TICKS_PER_DAY, MarketSystem.RUN_HOUR * SimClock.TICKS_PER_HOUR)
	add_system(Obligations.new(), SimClock.TICKS_PER_DAY, Obligations.RUN_HOUR * SimClock.TICKS_PER_HOUR)
	add_system(WearSystem.new(), SimClock.TICKS_PER_DAY, WearSystem.RUN_HOUR * SimClock.TICKS_PER_HOUR)
	add_system(HouseholdPlanner.new(), SimClock.TICKS_PER_DAY, HouseholdPlanner.RUN_HOUR * SimClock.TICKS_PER_HOUR)
	ai = AISystem.new()
	add_system(ai, AISystem.PERIOD_TICKS)
	add_system(JobSystem.new(), 1)
	add_system(CartSystem.new(), 1)
	add_system(FaunaSystem.new(), 1)
	add_system(NeedsSystem.new(), NeedsSystem.PERIOD_TICKS)
	add_system(StationSystem.new(), StationSystem.PERIOD_TICKS)
	add_system(FloraSystem.new(), SimClock.TICKS_PER_HOUR)
	add_system(SpoilageSystem.new(), SimClock.TICKS_PER_HOUR)
	add_system(FireSystem.new(), FireSystem.STEP_TICKS)
	add_system(Law.new(), Law.PERIOD_TICKS)
	add_system(SkillSystem.new(), SimClock.TICKS_PER_DAY)
	add_system(OpinionSystem.new(), SimClock.TICKS_PER_DAY)
	WeatherSystem.update(self)


# --- Things on the map --------------------------------------------------------------

## The outdoor pathfinder, built the first time anyone needs a path.
func pathfinder() -> Pathfinder:
	if _pathfinder == null:
		_pathfinder = Pathfinder.new(map)
		for tile in _building_at:
			_pathfinder.set_blocked(tile, true)
	return _pathfinder


## Puts up a building with its top-left corner at `position`. rotated swaps the
## footprint's sides; door_side is "north", "south", "east" or "west".
func add_building(def_id: String, position: Vector2i, rotated: bool, door_side: String, owner_key: String,
		household_id: int = 0) -> Building:
	var def := content.building(def_id)
	var b := Building.new()
	b.id = ids.next("building")
	b.def_id = def_id
	b.rect = Rect2i(position, Vector2i(def.size.y, def.size.x) if rotated else def.size)
	b.place_door(door_side)
	b.household_id = household_id
	_place_building(b)
	ownership.set_owner(b.subject(), owner_key)
	return b


## Puts a building on its tiles (blocking them for the pathfinder).
func _place_building(b: Building) -> void:
	buildings[b.id] = b
	for y in range(b.rect.position.y, b.rect.end.y):
		for x in range(b.rect.position.x, b.rect.end.x):
			var tile := Vector2i(x, y)
			if _building_at.has(tile):
				push_error("add_building: %s overlaps another building at %s" % [b.def_id, tile])
			_building_at[tile] = b.id
			if _pathfinder != null:
				_pathfinder.set_blocked(tile, true)


func building_at(tile: Vector2i) -> Building:
	return buildings.get(_building_at.get(tile, 0))


## Which space a tile is in, for light and sight: the building's id, or 0 outdoors.
func space_at(tile: Vector2i) -> int:
	return _building_at.get(tile, 0)


## A walk from one tile to another, indoors or out: inside a building straight
## to its door, outdoors by the pathfinder, and in through the other door.
## Both ends included; empty if there is no way.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var bf := building_at(from)
	var bt := building_at(to)
	if bf != null and bf == bt:
		return bf.path_inside(from, to)
	var out: Array[Vector2i] = []
	var start := from
	if bf != null:
		out = bf.path_inside(from, bf.door_inside)
		out.append(bf.door_outside)
		start = bf.door_outside
	var end := bt.door_outside if bt != null else to
	var outdoor := pathfinder().find_path(start, end)
	if outdoor.is_empty():
		return []
	if out.is_empty():
		out = outdoor
	else:
		out.append_array(outdoor.slice(1))
	if bt != null:
		out.append_array(bt.path_inside(bt.door_inside, to))
	return out


## Two tiles side by side (diagonals too) with no wall between them: both outdoors,
## both in the same building, or either side of a doorway.
func near(a: Vector2i, b: Vector2i) -> bool:
	if absi(a.x - b.x) > 1 or absi(a.y - b.y) > 1:
		return false
	var ba: int = _building_at.get(a, 0)
	var bb: int = _building_at.get(b, 0)
	if ba == bb:
		return true
	for building_id in [ba, bb]:
		if building_id != 0:
			var bl: Building = buildings[building_id]
			if (a == bl.door_inside and b == bl.door_outside) or (b == bl.door_inside and a == bl.door_outside):
				return true
	return false


func add_station(def_id: String, tile: Vector2i, owner_key: String, household_id: int = 0) -> Station:
	if content.workstation(def_id) == null:
		push_error("add_station: unknown workstation '%s'" % def_id)
	var s := Station.new()
	s.id = ids.next("station")
	s.def_id = def_id
	s.tile = tile
	s.household_id = household_id
	_place_station(s)
	ownership.set_owner(s.subject(), owner_key)
	return s


func _place_station(s: Station) -> void:
	stations[s.id] = s
	_station_at[s.tile] = s.id
	if not _stations_by_def.has(s.def_id):
		var list: Array[Station] = []
		_stations_by_def[s.def_id] = list
	(_stations_by_def[s.def_id] as Array[Station]).append(s)


func station_at(tile: Vector2i) -> Station:
	return stations.get(_station_at.get(tile, 0))


## Stations of one kind, in id order (don't modify the returned array).
func stations_of(def_id: String) -> Array[Station]:
	if _stations_by_def.has(def_id):
		return _stations_by_def[def_id]
	var none: Array[Station] = []
	return none


func ground_at(tile: Vector2i, create: bool = false) -> Inventory:
	if not ground.has(tile):
		if not create:
			return null
		ground[tile] = Inventory.new()
	return ground[tile]


## Places that hold goods, by reference: "home:3" (a household's stores), "station:12"
## (a station's pile), "ground:40,118" (items on the ground), "cart:1" (a cart's load).
func place_tile(ref: String) -> Vector2i:
	var kind := ref.get_slice(":", 0)
	var rest := ref.substr(ref.find(":") + 1)
	match kind:
		"cart":
			var c: Cart = carts.get(rest.to_int())
			return c.tile if c != null else Vector2i(-1, -1)
		"home":
			var h: Household = households.get(rest.to_int())
			return h.home_tile if h != null else Vector2i(-1, -1)
		"station":
			var s: Station = stations.get(rest.to_int())
			return s.tile if s != null else Vector2i(-1, -1)
		"ground":
			return Vector2i(rest.get_slice(",", 0).to_int(), rest.get_slice(",", 1).to_int())
	return Vector2i(-1, -1)


func place_inventory(ref: String, create: bool = false) -> Inventory:
	var kind := ref.get_slice(":", 0)
	var rest := ref.substr(ref.find(":") + 1)
	match kind:
		"cart":
			var c: Cart = carts.get(rest.to_int())
			return c.inventory if c != null else null
		"home":
			var h: Household = households.get(rest.to_int())
			return h.stores if h != null else null
		"station":
			var s: Station = stations.get(rest.to_int())
			return s.pile if s != null else null
		"ground":
			return ground_at(place_tile(ref), create)
	return null


static func ground_ref(tile: Vector2i) -> String:
	return "ground:%d,%d" % [tile.x, tile.y]


func is_ripe(crop: Dictionary) -> bool:
	var plant := content.plant(str(crop["plant"]))
	return clock.day_index() - int(crop["sown_day"]) >= plant.grow_days


## The ownership subject for a map site, used for rights checks: trees and deadwood are
## in the lord's forest; field tiles belong to their strip's holder.
func site_subject(site: String, tile: Vector2i) -> String:
	match site:
		"tree", "deadwood":
			return "lords_forest"
		"field", "ripe_crop":
			return "field:" + str(fields.get(tile, Ownership.NOBODY))
	return ""


## The price people expect for one base unit of an item (a gram or a piece), in
## farthings: the reference price on a settlement's board, or the base value.
func price_of(item_id: String, settlement: String = "") -> float:
	if settlement != "" and market.has_board(settlement):
		return market.ref_price(settlement, item_id)
	return content.item(item_id).base_price_per_unit()


## A crime, recorded with everyone who saw it happen (GDD §37: crimes are known only if
## witnessed), and any details (a theft's "place" and "goods", the "victim"). Witnesses report
## it to the lord's officers (Law). Returns the record.
func record_crime(pawn: Pawn, crime: String, subject: String, details: Dictionary = {}) -> Dictionary:
	return Law.record(self, pawn, crime, subject, details)


func record_event(event: Dictionary) -> void:
	event["tick"] = clock.tick
	events.append(event)
	while events.size() > MAX_EVENTS:
		events.pop_front()


# --- People, households, factions -----------------------------------------------

func add_faction(faction_id: String, display_name: String, seat: String) -> Faction:
	var f := Faction.new()
	f.id = faction_id
	f.display_name = display_name
	f.seat = seat
	factions[faction_id] = f
	return f


func add_household(name: String, settlement: String, faction_id: String) -> Household:
	var h := Household.new()
	h.id = ids.next("household")
	h.name = name
	h.settlement = settlement
	h.faction_id = faction_id
	households[h.id] = h
	return h


## Creates a person in a household (0 for none). Attributes default to 5.
func add_pawn(given_name: String, family_name: String, household_id: int, sex: Pawn.Sex, birth_day: int) -> Pawn:
	var p := Pawn.new()
	p.id = ids.next("pawn")
	p.given_name = given_name
	p.family_name = family_name
	p.sex = sex
	p.birth_day = birth_day
	p.household_id = household_id
	var h: Household = households.get(household_id)
	if h != null:
		h.member_ids.append(p.id)
		p.faction_id = h.faction_id
	people[p.id] = p
	_people_ids_dirty = true
	return p


## Pawn ids in ascending order: systems always visit people in this order.
func people_ids() -> Array[int]:
	if _people_ids_dirty:
		_people_ids_cache.clear()
		for pawn_id in people:
			_people_ids_cache.append(pawn_id)
		_people_ids_cache.sort()
		_people_ids_dirty = false
	return _people_ids_cache


## Puts an animal of a kind on a tile, at full health.
func add_animal(def_id: String, tile: Vector2i) -> Animal:
	var a := Animal.new()
	a.id = ids.next("animal")
	a.def_id = def_id
	a.tile = tile
	a.move_next = tile
	a.hp = float(content.animal(def_id).hp)
	animals[a.id] = a
	_animal_ids_dirty = true
	return a


## Takes an animal off the map (killed). Anything lodged in it must be moved off first.
func remove_animal(a: Animal) -> void:
	animals.erase(a.id)
	_animal_ids_dirty = true


## Animal ids in ascending order (don't modify the returned array).
func animal_ids() -> Array[int]:
	if _animal_ids_dirty:
		_animal_ids_cache = []
		for animal_id in animals:
			_animal_ids_cache.append(animal_id)
		_animal_ids_cache.sort()
		_animal_list_cache = []
		for animal_id in _animal_ids_cache:
			_animal_list_cache.append(animals[animal_id])
		_animal_ids_dirty = false
	return _animal_ids_cache


## The animals in id order (don't modify the returned array).
func animal_list() -> Array[Animal]:
	animal_ids()
	return _animal_list_cache


## The living animals of one kind, in id order.
func herd(def_id: String) -> Array[Animal]:
	var out: Array[Animal] = []
	for a in animal_list():
		if a.def_id == def_id:
			out.append(a)
	return out


func kill(pawn: Pawn, cause: String) -> void:
	FireSystem.drop_torch(self, pawn)
	pawn.alive = false
	pawn.asleep = false
	pawn.death_cause = cause
	pawn.health = 0.0


# --- Items: every creation, consumption and destruction goes through the ledger --------

## Creates items from nothing (worldgen, a recipe's output, a harvest, a dev spawn) into
## an inventory. Items with durability come as separate stacks of one, at full durability.
## Returns the stacks they ended up in.
## Durable items (stacks of one) remember where they came from (D23): the cause, the day,
## who made them (`maker`, if anyone) and where (`at`).
func create_items(inventory: Inventory, item_id: String, qty: int, owner: String, cause: String,
		quality: int = ItemStack.NO_QUALITY, maker: Pawn = null, at: Vector2i = Vector2i(-1, -1)) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var d := content.item(item_id)
	if d == null or qty <= 0:
		push_error("create_items: bad item '%s' or quantity %d" % [item_id, qty])
		return out
	ledger.created(item_id, qty, cause)
	ledger.note_place(settlement_of_inventory(inventory), Ledger.CREATED, item_id, qty)
	if d.is_stackable():
		out.append(inventory.add(ItemStack.new(ids.next("stack"), item_id, qty, owner, quality)))
	else:
		for i in qty:
			var s := ItemStack.new(ids.next("stack"), item_id, 1, owner, quality)
			s.durability = d.max_durability
			s.max_durability = d.max_durability
			s.made = {"cause": cause, "day": clock.day_index(), "by": maker.id if maker != null else 0,
				"at": at if at.x >= 0 or maker == null else maker.tile}
			out.append(inventory.add(s))
	return out


## Uses up part or all of a stack (eaten, burned, a recipe input).
func consume_items(inventory: Inventory, stack: ItemStack, qty: int, cause: String) -> void:
	ledger.note_place(settlement_of_inventory(inventory), Ledger.CONSUMED, stack.item_id, qty)
	_remove_items(inventory, stack, qty)
	ledger.consumed(stack.item_id, qty, cause)


## Destroys part or all of a stack (fire, spoilage, worn out).
func destroy_items(inventory: Inventory, stack: ItemStack, qty: int, cause: String) -> void:
	ledger.note_place(settlement_of_inventory(inventory), Ledger.DESTROYED, stack.item_id, qty)
	_remove_items(inventory, stack, qty)
	ledger.destroyed(stack.item_id, qty, cause)


## The settlement a tile belongs to: the nearer of the hamlet and Hale Market (Phase 1 has two).
func settlement_at(tile: Vector2i) -> String:
	var to_hamlet := Vector2(tile).distance_squared_to(Vector2(plan.hamlet_center))
	var to_town := Vector2(tile).distance_squared_to(Vector2(plan.town_square.get_center()))
	return "hamlet" if to_hamlet <= to_town else "hale_market"


## The settlement whose goods an inventory holds: a person's or household's own, a station's
## household's (or where it stands), the ground's and the cart's and an animal's by where they
## are. For the economy dashboard's flows and stock; cached, and worked out again for an
## inventory it hasn't seen (a new pile on the ground).
func settlement_of_inventory(inventory: Inventory) -> String:
	var key := inventory.get_instance_id()
	if not _inventory_places.has(key):
		_inventory_places.clear()
		for pawn_id in people:
			var p: Pawn = people[pawn_id]
			var h: Household = households.get(p.household_id)
			_inventory_places[p.inventory.get_instance_id()] = h.settlement if h != null else settlement_at(p.tile)
		for household_id in households:
			var h: Household = households[household_id]
			_inventory_places[h.stores.get_instance_id()] = h.settlement
		for station_id in stations:
			var s: Station = stations[station_id]
			var owner: Household = households.get(s.household_id)
			var stores_here := content.workstation(s.def_id).is_storage  # a barn or woodpile: where it stands
			_inventory_places[s.pile.get_instance_id()] = owner.settlement if owner != null and not stores_here \
				else settlement_at(s.tile)
		for tile: Vector2i in ground:
			_inventory_places[(ground[tile] as Inventory).get_instance_id()] = settlement_at(tile)
		# The cart and animals move: they're looked up where they are each time.
		for cart_id in carts:
			_inventory_places[(carts[cart_id] as Cart).inventory.get_instance_id()] = "cart:%d" % cart_id
		for animal_id in animals:
			_inventory_places[(animals[animal_id] as Animal).inventory.get_instance_id()] = "animal:%d" % animal_id
	var place := str(_inventory_places.get(key, ""))
	if place.begins_with("cart:"):
		return settlement_at((carts[place.get_slice(":", 1).to_int()] as Cart).tile)
	if place.begins_with("animal:"):
		var a: Animal = animals.get(place.get_slice(":", 1).to_int())
		return settlement_at(a.tile) if a != null else ""
	return place


## Moves up to qty of an item from one inventory to another, keeping its owner.
## Not a ledger event. Returns how much moved.
func move_items(from: Inventory, to: Inventory, item_id: String, qty: int, owner: String = "") -> int:
	var moved := 0
	for s in from.take(item_id, qty, ids, owner):
		moved += s.quantity
		to.add(s)
	return moved


func _remove_items(inventory: Inventory, stack: ItemStack, qty: int) -> void:
	if qty <= 0 or qty > stack.quantity:
		push_error("remove %d of a stack of %d %s" % [qty, stack.quantity, stack.item_id])
		return
	stack.quantity -= qty
	if stack.quantity == 0:
		inventory.remove_stack(stack)


## Everything people carry and households store, for the ledger.
func _count_items() -> Dictionary:
	var totals := {}
	for pawn_id in people_ids():
		var p: Pawn = people[pawn_id]
		p.inventory.totals(totals)
	var household_ids := households.keys()
	household_ids.sort()
	for household_id in household_ids:
		var h: Household = households[household_id]
		h.stores.totals(totals)
	for station_id in stations:
		var s: Station = stations[station_id]
		s.pile.totals(totals)
	for tile in ground:
		var g: Inventory = ground[tile]
		g.totals(totals)
	for cart_id in carts:
		(carts[cart_id] as Cart).inventory.totals(totals)
	for animal_id in animal_ids():
		(animals[animal_id] as Animal).inventory.totals(totals)
	return totals


## Puts a cart at its owner's stop (stops: settlement -> tile).
func add_cart(household_id: int, stops: Dictionary, start: String) -> Cart:
	var c := Cart.new()
	c.id = ids.next("cart")
	c.household_id = household_id
	c.stops = stops
	c.at = start
	c.tile = stops[start]
	c.move_next = c.tile
	carts[c.id] = c
	return c


## Runs `system` on every tick where (tick - offset) is a multiple of period.
## Examples: every tick (1), hourly (SimClock.TICKS_PER_HOUR), daily at 05:00
## (SimClock.TICKS_PER_DAY, 5 * SimClock.TICKS_PER_HOUR).
func add_system(system: SimSystem, period_ticks: int, offset_ticks: int = 0) -> void:
	if period_ticks <= 0:
		push_error("WorldState.add_system: period must be positive")
		return
	_systems.append({"system": system, "period": period_ticks, "offset": posmod(offset_ticks, period_ticks)})


func step() -> void:
	var t := clock.tick
	for entry in _systems:
		if posmod(t - int(entry["offset"]), int(entry["period"])) == 0:
			var system: SimSystem = entry["system"]
			system.run(self, t)
	clock.tick = t + 1
	if clock.tick % SimClock.TICKS_PER_DAY == 0:
		_end_day()


func run_ticks(count: int) -> void:
	for i in count:
		step()


func ticks_until_next_day() -> int:
	return clock.ticks_until_next_day()


func get_hash_state() -> Dictionary:
	var systems := {}
	for entry in _systems:
		var system: SimSystem = entry["system"]
		systems[String(system.get_id())] = system.get_state()
	var people_state := {}
	for pawn_id in people:
		people_state[pawn_id] = (people[pawn_id] as Pawn).get_state()
	var households_state := {}
	for household_id in households:
		households_state[household_id] = (households[household_id] as Household).get_state()
	var factions_state := {}
	for faction_id in factions:
		factions_state[faction_id] = (factions[faction_id] as Faction).get_state()
	var buildings_state := {}
	for building_id in buildings:
		buildings_state[building_id] = (buildings[building_id] as Building).get_state()
	var stations_state := {}
	for station_id in stations:
		stations_state[station_id] = (stations[station_id] as Station).get_state()
	var ground_state := {}
	for tile in ground:
		ground_state[tile] = (ground[tile] as Inventory).get_state()
	var animals_state := {}
	for animal_id in animals:
		animals_state[animal_id] = (animals[animal_id] as Animal).get_state()
	return {
		"seed": world_seed,
		"clock": clock.get_state(),
		"rng": rng.get_state(),
		"weather": weather.get_state(),
		"map": map.get_modified_state(),
		"ledger": ledger.get_state(),
		"systems": systems,
		"ids": ids.get_state(),
		"people": people_state,
		"households": households_state,
		"factions": factions_state,
		"ownership": ownership.get_state(),
		"market": market.get_state(),
		"services": services.get_state(),
		"carts": _carts_state(),
		"stalls": stalls,
		"buildings": buildings_state,
		"stations": stations_state,
		"ground": ground_state,
		"trees": trees,
		"deadwood": deadwood,
		"crops": crops,
		"fields": fields,
		"field_plants": field_plants,
		"animals": animals_state,
		"fires": fires,
		"burnt": burnt,
		"dropped_torches": dropped_torches,
		"alarms": alarms,
		"soaked": soaked,
		"events": events,
		"crimes": crimes,
		"npc_theft": npc_theft,
		"pots_needed": pots_needed,
		"wants": wants,
		"loans": loans,
		"hires": hires,
	}


func _carts_state() -> Dictionary:
	var out := {}
	for cart_id in carts:
		out[cart_id] = (carts[cart_id] as Cart).get_state()
	return out


# --- Saving (see SaveManager) -----------------------------------------------------------

## Everything a save holds: the hashed state, plus the dev records that aren't hashed
## (the ledger's daily flows, the daily hashes, dev counters and AI statistics).
func get_save_state() -> Dictionary:
	var state := get_hash_state()
	state["dev"] = {"ledger_history": ledger.history, "ledger_problems": ledger_problems,
		"daily_hashes": daily_hashes, "stats": stats, "job_counts": ai.job_counts, "failure_counts": ai.failure_counts,
		"ledger_places_today": ledger.places_today, "economy_history": economy_history}
	return state


## A world rebuilt from get_save_state(). The world keeps the state's dictionaries and
## arrays as its own, so pass a fresh copy (as bytes_to_var gives), never a live world's.
## The map is generated again from the seed and only the changed tiles are put back.
## `setup` (optional) is called with the new world before the state goes in: it adds any
## systems the saved world ran beyond the game's own (a test's), in the same order.
## Anything that didn't fit is listed in the world's load_warnings.
static func from_save_state(state: Dictionary, setup: Callable = Callable()) -> WorldState:
	var w := WorldState.new(int(state["seed"]))
	if setup.is_valid():
		setup.call(w)
	w._load_state(state)
	return w


func _load_state(s: Dictionary) -> void:
	clock.set_state(s["clock"])
	rng.set_state(s["rng"])
	weather.set_state(s["weather"])
	map.set_modified_state(s["map"])
	ledger.set_state(s["ledger"])
	var systems: Dictionary = s["systems"]
	var running := {}
	for entry in _systems:
		var system: SimSystem = entry["system"]
		var system_id := String(system.get_id())
		running[system_id] = true
		if systems.has(system_id):
			system.set_state(systems[system_id])
		else:
			load_warnings.append("the save has nothing for the %s system: it starts afresh" % system_id)
	for system_id in systems:
		if not running.has(system_id):
			load_warnings.append("the save's %s system isn't run by this world: its state is dropped" % system_id)
	ids.set_state(s["ids"])
	# Every registry is filled in the saved order, so anything that walks one in insertion
	# order goes on exactly as before the save.
	var saved: Dictionary = s["factions"]
	for faction_id in saved:
		factions[faction_id] = Faction.from_state(saved[faction_id])
	saved = s["households"]
	for household_id in saved:
		households[household_id] = Household.from_state(saved[household_id])
	saved = s["people"]
	for pawn_id in saved:
		people[pawn_id] = Pawn.from_state(saved[pawn_id])
	ownership.set_state(s["ownership"])
	market.set_state(s["market"])
	services.set_state(s["services"])
	saved = s["carts"]
	for cart_id in saved:
		carts[cart_id] = Cart.from_state(saved[cart_id])
	stalls = s["stalls"]
	saved = s["buildings"]
	for building_id in saved:
		_place_building(Building.from_state(saved[building_id]))
	saved = s["stations"]
	for station_id in saved:
		_place_station(Station.from_state(saved[station_id]))
	saved = s["ground"]
	for tile in saved:
		ground[tile] = Inventory.from_state(saved[tile])
	trees = s["trees"]
	deadwood = s["deadwood"]
	crops = s["crops"]
	fields = s["fields"]
	field_plants = s.get("field_plants", {})
	# A household's field tiles (its wheat) and flax tiles are a cache of the field records,
	# in the same order.
	var by_key := {}
	for household_id in households:
		by_key[(households[household_id] as Household).owner_key()] = households[household_id]
	for tile in fields:
		var holder: Household = by_key.get(fields[tile])
		if holder == null:
			continue
		if str(field_plants.get(tile, "wheat")) == "flax":
			holder.flax_tiles.append(tile)
		else:
			holder.field_tiles.append(tile)
	saved = s["animals"]
	for animal_id in saved:
		animals[animal_id] = Animal.from_state(saved[animal_id])
	fires = s["fires"]
	burnt = s["burnt"]
	dropped_torches = s["dropped_torches"]
	alarms.assign(s["alarms"])
	soaked = s["soaked"]
	events.assign(s["events"])
	crimes = s.get("crimes", {})  # not in saves before 9b
	npc_theft = bool(s.get("npc_theft", true))  # saves before 9a: on, as in a new world
	pots_needed = bool(s.get("pots_needed", true))  # saves before 12c: on, as in a new world
	wants = bool(s.get("wants", true))  # saves before 14e2: on, as in a new world
	loans = s.get("loans", {})  # not in saves before 10a
	hires = s.get("hires", {})  # not in saves before 11a
	unreported.clear()
	var crime_ids := crimes.keys()
	crime_ids.sort()
	for crime_id: int in crime_ids:
		var c: Dictionary = crimes[crime_id]
		if (c["reported"] as Dictionary).is_empty() and not (c["reporters"] as Array).is_empty():
			unreported.append(crime_id)
	var dev: Dictionary = s.get("dev", {})
	if not dev.is_empty():
		ledger.set_history(dev["ledger_history"])
		ledger_problems = PackedStringArray(dev["ledger_problems"])
		daily_hashes = PackedStringArray(dev["daily_hashes"])
		stats = dev["stats"]
		ai.job_counts = dev["job_counts"]
		ai.failure_counts = dev["failure_counts"]
		ledger.places_today = dev.get("ledger_places_today", {})
		economy_history.assign(dev.get("economy_history", []))
	_people_ids_dirty = true
	_animal_ids_dirty = true


## What the world holds that the content doesn't define, as "item x", "workstation y",
## "building z", "animal w" or "recipe v", sorted: a save made before something was removed
## or renamed. Such a world can't run (every use of the id fails), so it doesn't load.
func missing_content() -> PackedStringArray:
	var missing := {}
	for item_id in _count_items():
		if content.item(str(item_id)) == null:
			missing["item " + str(item_id)] = true
	for building_id in buildings:
		var b: Building = buildings[building_id]
		if content.building(b.def_id) == null:
			missing["building " + b.def_id] = true
	for station_id in stations:
		var st: Station = stations[station_id]
		if content.workstation(st.def_id) == null:
			missing["workstation " + st.def_id] = true
		if not st.batch.is_empty() and content.recipe(str(st.batch["recipe"])) == null:
			missing["recipe " + str(st.batch["recipe"])] = true
	for animal_id in animals:
		var a: Animal = animals[animal_id]
		if content.animal(a.def_id) == null:
			missing["animal " + a.def_id] = true
	var out := PackedStringArray(missing.keys())
	out.sort()
	return out


func compute_hash() -> String:
	return StateHash.hex(get_hash_state())


func _end_day() -> void:
	var finished_day := clock.day_index() - 1
	for problem in ledger.verify():
		ledger_problems.append("%s: %s" % [SimClock.date_string_for_day(finished_day), problem])
	ledger.close_day(finished_day)
	economy_history.append(EconomyStats.sample(self, finished_day))
	while economy_history.size() > ECONOMY_DAYS:
		economy_history.pop_front()
	var day_hash := compute_hash()
	daily_hashes.append(day_hash)
	day_ended.emit(finished_day, day_hash)
