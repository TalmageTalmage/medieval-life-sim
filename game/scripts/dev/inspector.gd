class_name Inspector
extends RefCounted
## The dev inspector (PLAN dev tools; step 8a): the full state of anything in the world, as
## text with links for the inspector panel (BBCode; a link's target is another reference).
## References:
##   "pawn:12"  "household:3"  "building:5"  "station:9"  "animal:4"  "cart:1"  "tile:44,118"
##   "settlement:hamlet"  "faction:barony_of_hale"  "item:grain"  "stack:123"
## Inspecting only reads the world: the AI's scores are worked out as the AI would, but
## nothing is taken or changed, so a world being inspected runs on exactly as one that isn't.

const DAYS_OF_FLOWS := 7
const MAX_LIST := 40


## What can be inspected on a tile, the most specific first: the people on it, animals and
## the cart next to it, its station, the household whose home it is, its building, the tile.
static func targets_at(world: WorldState, tile: Vector2i) -> PackedStringArray:
	var out := PackedStringArray()
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).tile == tile:
			out.append("pawn:%d" % pawn_id)
	for a in world.animal_list():
		if absi(a.tile.x - tile.x) <= 1 and absi(a.tile.y - tile.y) <= 1:
			out.append("animal:%d" % a.id)
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		if absi(cart.tile.x - tile.x) <= 1 and absi(cart.tile.y - tile.y) <= 1:
			out.append("cart:%d" % cart_id)
	var s := world.station_at(tile)
	if s != null:
		out.append("station:%d" % s.id)
	for household_id in world.households:
		if (world.households[household_id] as Household).home_tile == tile:
			out.append("household:%d" % household_id)
	var b := world.building_at(tile)
	if b != null:
		out.append("building:%d" % b.id)
	if world.map.tile_in_bounds(tile):
		out.append("tile:%d,%d" % [tile.x, tile.y])
	return out


## The tiles a reference stands on (to mark it on the map), or an empty rect.
static func area_of(world: WorldState, ref: String) -> Rect2i:
	var kind := _kind(ref)
	var key := _key(ref)
	match kind:
		"pawn":
			var p: Pawn = world.people.get(key.to_int())
			return Rect2i(p.tile, Vector2i.ONE) if p != null else Rect2i()
		"animal":
			var a: Animal = world.animals.get(key.to_int())
			return Rect2i(a.tile, Vector2i.ONE) if a != null else Rect2i()
		"cart":
			var c: Cart = world.carts.get(key.to_int())
			return Rect2i(c.tile, Vector2i.ONE) if c != null else Rect2i()
		"station":
			var s: Station = world.stations.get(key.to_int())
			return Rect2i(s.tile, Vector2i.ONE) if s != null else Rect2i()
		"building":
			var b: Building = world.buildings.get(key.to_int())
			return b.rect if b != null else Rect2i()
		"household":
			var h: Household = world.households.get(key.to_int())
			if h == null:
				return Rect2i()
			return h.home_rect if h.home_rect.has_area() else Rect2i(h.home_tile, Vector2i.ONE)
		"tile":
			var t := _tile(key)
			return Rect2i(t, Vector2i.ONE) if world.map.tile_in_bounds(t) else Rect2i()
	return Rect2i()


## A short name for a reference (the panel's title and its way back).
static func title(world: WorldState, ref: String) -> String:
	var kind := _kind(ref)
	var key := _key(ref)
	match kind:
		"pawn":
			var p: Pawn = world.people.get(key.to_int())
			return p.full_name() if p != null else ref
		"household":
			var h: Household = world.households.get(key.to_int())
			return "the %s household" % h.name if h != null else ref
		"building":
			var b: Building = world.buildings.get(key.to_int())
			return world.content.building(b.def_id).display_name if b != null else ref
		"station":
			var s: Station = world.stations.get(key.to_int())
			return world.content.workstation(s.def_id).display_name if s != null else ref
		"animal":
			var a: Animal = world.animals.get(key.to_int())
			return "%s #%d" % [world.content.animal(a.def_id).display_name, a.id] if a != null else ref
		"cart":
			return "the mule cart"
		"tile":
			return "tile (%s)" % key
		"settlement":
			return _settlement_name(key)
		"faction":
			var f: Faction = world.factions.get(key)
			return f.display_name if f != null else ref
		"item":
			var d := world.content.item(key)
			return d.display_name if d != null else ref
		"stack":
			var found := find_stack(world, key.to_int())
			if found.is_empty():
				return ref
			var stack: ItemStack = found["stack"]
			return "a stack of %s" % world.content.item(stack.item_id).display_name.to_lower()
	return ref


## Everything about a reference, as BBCode with links.
static func inspect(world: WorldState, ref: String) -> String:
	var kind := _kind(ref)
	var key := _key(ref)
	var lines := PackedStringArray()
	match kind:
		"pawn":
			var p: Pawn = world.people.get(key.to_int())
			if p != null:
				_pawn(world, p, lines)
		"household":
			var h: Household = world.households.get(key.to_int())
			if h != null:
				_household(world, h, lines)
		"building":
			var b: Building = world.buildings.get(key.to_int())
			if b != null:
				_building(world, b, lines)
		"station":
			var s: Station = world.stations.get(key.to_int())
			if s != null:
				_station(world, s, lines)
		"animal":
			var a: Animal = world.animals.get(key.to_int())
			if a != null:
				_animal(world, a, lines)
		"cart":
			var c: Cart = world.carts.get(key.to_int())
			if c != null:
				_cart(world, c, lines)
		"tile":
			var t := _tile(key)
			if world.map.tile_in_bounds(t):
				_tile_view(world, t, lines)
		"settlement":
			if settlements(world).has(key):
				_settlement(world, key, lines)
		"faction":
			var f: Faction = world.factions.get(key)
			if f != null:
				_faction(world, f, lines)
		"item":
			var d := world.content.item(key)
			if d != null:
				_item(world, d, lines)
		"stack":
			var found := find_stack(world, key.to_int())
			if not found.is_empty():
				_stack(world, found, lines)
	if lines.is_empty():
		return "Nothing is called %s (any more)." % esc(ref)
	return "\n".join(lines)


## The settlements, sorted: those with a board and those households live in.
static func settlements(world: WorldState) -> PackedStringArray:
	var found := {}
	for settlement in world.market.settlements():
		found[settlement] = true
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.settlement != "":
			found[h.settlement] = true
	var out := PackedStringArray(found.keys())
	out.sort()
	return out


## Every inventory in the world with what holds it: [{"ref", "inventory"}], in a fixed order.
static func holders(world: WorldState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pawn_id in world.people_ids():
		out.append({"ref": "pawn:%d" % pawn_id, "inventory": (world.people[pawn_id] as Pawn).inventory})
	var household_ids := world.households.keys()
	household_ids.sort()
	for household_id in household_ids:
		out.append({"ref": "household:%d" % household_id, "inventory": (world.households[household_id] as Household).stores})
	for station_id in world.stations:
		out.append({"ref": "station:%d" % station_id, "inventory": (world.stations[station_id] as Station).pile})
	for tile: Vector2i in world.ground:
		out.append({"ref": "tile:%d,%d" % [tile.x, tile.y], "inventory": world.ground[tile]})
	for cart_id in world.carts:
		out.append({"ref": "cart:%d" % cart_id, "inventory": (world.carts[cart_id] as Cart).inventory})
	for animal_id in world.animal_ids():
		out.append({"ref": "animal:%d" % animal_id, "inventory": (world.animals[animal_id] as Animal).inventory})
	return out


## The stack with this id and what holds it: {"stack", "holder"}, or {} if it's gone.
static func find_stack(world: WorldState, stack_id: int) -> Dictionary:
	for entry in holders(world):
		var inv: Inventory = entry["inventory"]
		for stack in inv.stacks:
			if stack.id == stack_id:
				return {"stack": stack, "holder": entry["ref"]}
	return {}


## An owner key's name in plain words ("the Baxter household", "Barony of Hale", "commons of
## Hamlet"), or the key itself.
static func owner_name(world: WorldState, key: String) -> String:
	var kind := Ownership.kind_of(key)
	if kind == "commons" or kind == "residents":
		return "%s of %s" % [kind, _settlement_name(Ownership.id_of(key))]
	var found := title(world, kind.replace("person", "pawn") + ":" + Ownership.id_of(key))
	return key if found.contains(":") else found


## Text with BBCode's brackets made literal.
static func esc(text: String) -> String:
	return text.replace("[", "[lb]")


## A link to a reference, labelled with its title (or the given label).
static func link(world: WorldState, ref: String, label: String = "") -> String:
	return "[url=%s]%s[/url]" % [ref, esc(label if label != "" else title(world, ref))]


# --- People ---------------------------------------------------------------------------

static func _pawn(world: WorldState, p: Pawn, lines: PackedStringArray) -> void:
	var day := world.clock.day_index()
	var tick := world.clock.tick
	var h: Household = world.households.get(p.household_id)
	lines.append("[b]%s[/b]   %s, %d, %s, %s%s" % [esc(p.full_name()), "man" if p.sex == Pawn.Sex.MALE else "woman",
		p.age_years(day), Pawn.STATUS_NAMES[p.status], esc(p.rank), "" if p.alive else "   [color=#f66]dead (%s)[/color]" % esc(p.death_cause)])
	var where := PackedStringArray()
	if h != null:
		where.append("of %s (%s)" % [link(world, "household:%d" % h.id), esc(h.role)])
		where.append("in %s" % link(world, "settlement:" + h.settlement))
	if world.factions.has(p.faction_id):
		where.append("subject of %s" % link(world, "faction:" + p.faction_id))
	lines.append("  " + ", ".join(where))
	lines.append("  At %s%s%s   [url=follow:%d]follow[/url]" % [_tile_link(p.tile), "" if p.move_progress <= 0.0 else
		", moving to %s (%d%%)" % [_tile_link(p.move_next), roundi(p.move_progress * 100.0)], ", asleep" if p.asleep else "", p.id])
	lines.append("[b]Needs[/b]   hunger %.0f   rest %.0f   health %.0f%s%s" % [p.hunger, p.rest, p.health,
		"   (starving)" if p.is_starving() else ("   (hungry)" if p.is_hungry() else ""),
		"   (exhausted)" if p.is_exhausted() else ("   (tired)" if p.is_tired() else "")])
	var attrs := PackedStringArray()
	for i in Attributes.COUNT:
		attrs.append("%s %d" % [Attributes.SHORT[i], p.attribute(i)])
	lines.append("[b]Attributes[/b]   " + "  ".join(attrs))
	var skill_ids := p.skills.keys()
	skill_ids.sort()
	var skills := PackedStringArray()
	for skill_id in skill_ids:
		var def := world.content.skill(str(skill_id))
		skills.append("%s %d (%.0f xp)" % [def.display_name if def != null else str(skill_id), p.skill_level(str(skill_id)), p.skill_xp(str(skill_id))])
	lines.append("[b]Skills[/b]   " + (", ".join(skills) if not skills.is_empty() else "none"))
	lines.append("[b]Traits[/b]   " + (", ".join(p.traits) if not p.traits.is_empty() else "none"))
	lines.append("[b]Carrying[/b]   %.1f of %.1f kg%s" % [p.carried_kg(world.content), p.carry_capacity_kg(world.content),
		"   a lit torch (%d min left)" % _minutes(p.torch_until - tick) if p.has_lit_torch(tick) else ""])
	_stack_lines(world, p.inventory, lines)
	var worn := PackedStringArray()
	var slots := p.equipment.keys()
	slots.sort()
	for slot in slots:
		var ids: Array = p.equipment[slot] if p.equipment[slot] is Array else [p.equipment[slot]]
		for stack_id in ids:
			var found := find_stack(world, int(stack_id))
			var label := world.content.item((found["stack"] as ItemStack).item_id).display_name if not found.is_empty() else "missing"
			worn.append("%s: %s" % [slot, link(world, "stack:%d" % int(stack_id), label)])
	if not worn.is_empty():
		lines.append("  Equipped: " + ", ".join(worn))

	lines.append("[b]Doing[/b]   %s" % ("nothing" if p.actions.is_empty() else "%s (job %s)" % [esc(p.job_kind), esc(p.job)]))
	var i := 0
	for a: Dictionary in p.actions:
		lines.append("  %d. %s" % [i + 1, _action_text(world, a)])
		i += 1
		if i >= 12:
			lines.append("  ... %d more" % (p.actions.size() - i))
			break
	if p.busy_until > tick:
		lines.append("  Busy for %d min" % _minutes(p.busy_until - tick))
	if p.last_failure != "":
		lines.append("  Last problem: " + esc(p.last_failure))

	if p.alive and p.ai_enabled:
		lines.append("[b]What the AI would choose now[/b] (score, job, first step)")
		var shown := 0
		var idle := PackedStringArray()
		var cooling := PackedStringArray()
		var first := true
		for entry in world.ai.offers(world, p, tick):
			if float(entry["score"]) >= 0.0:
				lines.append("  %s%5.1f  %s  %s  %s" % ["> " if first else "  ", float(entry["score"]), esc(str(entry["kind"])),
					esc(str(entry["tag"])), esc(str(entry["first"]))])
				first = false
				shown += 1
			elif str(entry["why"]).begins_with("cooling"):
				cooling.append("%s (%s)" % [entry["kind"], entry["why"]])
			else:
				idle.append(str(entry["kind"]))
		if shown == 0:
			lines.append("  no job offers anything")
		if not cooling.is_empty():
			lines.append("  After a failure: " + esc(", ".join(cooling)))
		if not idle.is_empty():
			lines.append("  [color=#999]Nothing from: %s[/color]" % esc(", ".join(idle)))
		if not p.actions.is_empty():
			lines.append("  [color=#999](Busy people only drop their job for eating, sleeping or a fire.)[/color]")

	var people := PackedStringArray()
	var others := p.family.keys() + p.opinion_deltas.keys() + p.trade_gains.keys()
	var seen := {}
	for other_id in others:
		var other: Pawn = world.people.get(int(other_id))
		if other == null or seen.has(other.id):
			continue
		seen[other.id] = true
		var relation := str(p.family.get(other.id, ""))
		people.append("%s%s %+d" % [link(world, "pawn:%d" % other.id), " (%s)" % relation if relation != "" else "",
			OpinionSystem.opinion(world, p, other)])
	lines.append("[b]Opinions[/b]   " + (", ".join(people) if not people.is_empty() else "none beyond the starting ones"))
	var reps := PackedStringArray()
	for faction_id in p.faction_rep:
		reps.append("%s %+d" % [link(world, "faction:" + str(faction_id)), int(p.faction_rep[faction_id])])
	if not reps.is_empty():
		lines.append("[b]Reputation[/b]   " + ", ".join(reps))
	_ownership(world, Ownership.person(p.id), lines)
	_rights(world, p, lines)
	var crimes := PackedStringArray()
	var crime_ids := world.crimes.keys()
	crime_ids.sort()
	for crime_id in crime_ids:
		var e: Dictionary = world.crimes[crime_id]
		if int(e["pawn"]) != p.id:
			continue
		var what := esc(str(e["subject"]))
		if e.has("goods"):  # a theft: what was taken, and whose it was
			var goods := PackedStringArray()
			for item_id: String in e["goods"]:
				goods.append("%s %s" % [world.content.item(item_id).format_quantity(int(e["goods"][item_id])), item_id])
			what = "%s from %s" % [", ".join(goods), _owner_link(world, str(e["victim"]))]
		crimes.append("%s of %s at %s (%s)" % [e["crime"], what, _when(int(e["tick"])), esc(Law.report_state(world, e))])
	var hire := Labour.hire_of(world, p)
	if not hire.is_empty():
		lines.append("[b]Hired today[/b]   by %s for %df: %s" % [link(world, "household:%d" % int(hire["employer"])), int(hire["wage_f"]),
			"paid" if bool(hire["paid"]) else ("working" if bool(hire["worked"]) else "not started")])
	if crimes.size() > MAX_LIST:
		crimes = crimes.slice(crimes.size() - MAX_LIST)
		crimes.insert(0, "...")
	if not crimes.is_empty():
		lines.append("[b]Crimes[/b]   " + "; ".join(crimes))


static func _action_text(world: WorldState, a: Dictionary) -> String:
	var parts := PackedStringArray([str(a["type"])])
	for k in a:
		if k == "type":
			continue
		var v: Variant = a[k]
		if v is Vector2i:
			parts.append("%s %s" % [k, _tile_link(v)])
		elif k == "end_tick" or k == "done_tick":
			parts.append("%d min left" % _minutes(int(v) - world.clock.tick))
		elif k == "item" and world.content.item(str(v)) != null:
			parts.append("item %s" % link(world, "item:" + str(v), str(v)))
		elif v is Array:
			parts.append("%s (%d)" % [k, (v as Array).size()])
		else:
			parts.append("%s %s" % [k, esc(str(v))])
	return "  ".join(parts)


## What an owner owns besides goods (plots, buildings, stations, the forest), and its claims.
static func _ownership(world: WorldState, owner_key: String, lines: PackedStringArray) -> void:
	var owned := PackedStringArray()
	var claims := PackedStringArray()
	var subjects := world.ownership.records.keys()
	subjects.sort()
	for subject in subjects:
		var record: Dictionary = world.ownership.records[subject]
		if str(record["owner"]) == owner_key:
			owned.append(_subject_link(world, str(subject)))
		for claim: Dictionary in record.get("claims", []):
			if str(claim["claimant"]) == owner_key:
				claims.append("%s (strength %.1f, day %d)" % [_subject_link(world, str(subject)), float(claim["strength"]), int(claim["day"]) + 1])
	if not owned.is_empty():
		lines.append("[b]Owns[/b]   " + _capped(owned))
	if not claims.is_empty():
		lines.append("[b]Claims[/b]   " + _capped(claims))


## The rights a person holds through grants (to them, their household, their settlement's
## residents, their faction's members or everyone).
static func _rights(world: WorldState, p: Pawn, lines: PackedStringArray) -> void:
	var held := PackedStringArray()
	for grant_id in world.ownership.grants:
		var g: Dictionary = world.ownership.grants[grant_id]
		if world.ownership.is_in(world, p, str(g["grantee"])):
			held.append(_grant_text(world, g))
	if not held.is_empty():
		lines.append("[b]Rights[/b]   " + _capped(held))


static func _grant_text(world: WorldState, g: Dictionary) -> String:
	var until := int(g.get("until_day", -1))
	return "%s on %s (%s by %s to %s%s)" % [g["right"], _subject_link(world, str(g["subject"])), Ownership.RIGHT_KIND_NAMES[int(g["kind"])],
		_owner_link(world, str(g["grantor"])), _owner_link(world, str(g["grantee"])), ", until day %d" % (until + 1) if until >= 0 else ""]


# --- Households, buildings, stations ---------------------------------------------------

static func _household(world: WorldState, h: Household, lines: PackedStringArray) -> void:
	var key := h.owner_key()
	lines.append("[b]The %s household[/b]   %s, in %s, of %s" % [esc(h.name), esc(h.role), link(world, "settlement:" + h.settlement),
		link(world, "faction:" + h.faction_id) if world.factions.has(h.faction_id) else "no faction"])
	var members := PackedStringArray()
	for member_id in h.member_ids:
		var m: Pawn = world.people.get(member_id)
		if m != null:
			members.append(link(world, "pawn:%d" % m.id) + ("" if m.alive else " (dead)"))
	lines.append("  Members: " + (", ".join(members) if not members.is_empty() else "none"))
	lines.append("  Home %s   coin %df   tool fund %.1ff   fields %d tiles" % [_tile_link(h.home_tile),
		Market.coin_held(world, key), h.tool_fund, h.field_tiles.size()])
	var places := PackedStringArray()
	for building_id in world.buildings:
		var b: Building = world.buildings[building_id]
		if b.household_id == h.id:
			places.append(link(world, "building:%d" % b.id))
	for station_id in world.stations:
		var s: Station = world.stations[station_id]
		if s.household_id == h.id:
			places.append(link(world, "station:%d" % s.id))
	for cart_id in world.carts:
		if (world.carts[cart_id] as Cart).household_id == h.id:
			places.append(link(world, "cart:%d" % cart_id))
	if not places.is_empty():
		lines.append("  Places: " + ", ".join(places))
	lines.append("[b]Stores[/b]   %.0f kg" % h.stores.weight_kg(world.content))
	_stack_lines(world, h.stores, lines)
	for line in Describe.shop_lines(world, h):
		lines.append(esc(line.strip_edges()))
	var plan := Describe.plan_lines(world, h)
	if not plan.is_empty():
		lines.append("[b]Plan[/b]")
		for line in plan:
			lines.append(esc(line))
	if not h.dues.is_empty():
		var dues := PackedStringArray()
		for due: Dictionary in h.dues:
			dues.append("%s %df to the %s, due day %d of the year" % [due.get("what", "?"), int(due.get("amount_f", 0)),
				due.get("to", "?"), int(due.get("due_day_of_year", 0)) + 1])
		lines.append("[b]Dues[/b]   " + esc("; ".join(dues)))
	_credit(world, h, lines)
	_hands(world, h, lines)
	if not h.spoiled.is_empty():
		lines.append("  Spoiled lately: " + esc(str(h.spoiled)))
	if not h.sold.is_empty():
		lines.append("  Sold lately: " + esc(str(h.sold)))
	var boards := PackedStringArray()
	for settlement in h.known_boards:
		boards.append(link(world, "settlement:" + str(settlement)))
	if not boards.is_empty():
		lines.append("  Knows the boards of: " + ", ".join(boards))
	_ownership(world, key, lines)
	var rights := PackedStringArray()
	for grant_id in world.ownership.grants:
		var g: Dictionary = world.ownership.grants[grant_id]
		if str(g["grantee"]) == key or str(g["grantor"]) == key:
			rights.append(_grant_text(world, g))
	if not rights.is_empty():
		lines.append("[b]Grants[/b]   " + _capped(rights))


static func _building(world: WorldState, b: Building, lines: PackedStringArray) -> void:
	var def := world.content.building(b.def_id)
	lines.append("[b]%s[/b]   %dx%d, %s walls, %s roof, door on the %s%s" % [esc(def.display_name), b.rect.size.x, b.rect.size.y,
		def.wall_material, def.roof_material, b.door_side, "   [color=#f66]burned out[/color]" if b.burned else ""])
	lines.append("  From %s to %s   owner %s%s" % [_tile_link(b.rect.position), _tile_link(b.rect.end - Vector2i.ONE),
		_owner_link(world, world.ownership.owner_of(b.subject())),
		", the %s household's" % link(world, "household:%d" % b.household_id, (world.households[b.household_id] as Household).name)
		if world.households.has(b.household_id) else ""])
	var inside := PackedStringArray()
	for station_id in world.stations:
		var s: Station = world.stations[station_id]
		if b.rect.has_point(s.tile):
			inside.append(link(world, "station:%d" % s.id))
	if not inside.is_empty():
		lines.append("  Inside: " + ", ".join(inside))
	var people := PackedStringArray()
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive and b.rect.has_point(p.tile):
			people.append(link(world, "pawn:%d" % p.id))
	lines.append("  People in it: " + (", ".join(people) if not people.is_empty() else "nobody"))


static func _station(world: WorldState, s: Station, lines: PackedStringArray) -> void:
	var def := world.content.workstation(s.def_id)
	var tick := world.clock.tick
	lines.append("[b]%s[/b]   at %s   owner %s%s" % [esc(def.display_name), _tile_link(s.tile),
		_owner_link(world, world.ownership.owner_of(s.subject())),
		", the %s household's" % link(world, "household:%d" % s.household_id, (world.households[s.household_id] as Household).name)
		if world.households.has(s.household_id) else ""])
	var b := world.building_at(s.tile)
	if b != null:
		lines.append("  In %s" % link(world, "building:%d" % b.id))
	if def.fuel_item != "":
		lines.append("  Fuel %.1f h (%s)%s" % [s.fuel_hours, link(world, "item:" + def.fuel_item, def.fuel_item),
			", lit" if s.is_lit(def) else ", not lit"])
	if def.light_radius > 0.0:
		lines.append("  Gives light %.0f tiles round while lit" % def.light_radius)
	if not s.batch.is_empty():
		lines.append("  Working: %s, done in %d min, for %s" % [esc(str(s.batch["recipe"])),
			_minutes(int(s.batch.get("done_tick", tick)) - tick), _owner_link(world, str(s.batch.get("owner", "")))])
	if s.user_id != 0:
		lines.append("  In use by " + link(world, "pawn:%d" % s.user_id))
	for settlement in world.market.settlements():
		if int(world.market.boards[settlement]["station"]) == s.id:
			lines.append("  The board of " + link(world, "settlement:" + str(settlement)))
	lines.append("[b]Pile[/b]")
	_stack_lines(world, s.pile, lines)


static func _animal(world: WorldState, a: Animal, lines: PackedStringArray) -> void:
	lines.append("[b]%s[/b]" % title(world, "animal:%d" % a.id))
	lines.append("  " + esc(Describe.animal_line(world, a)))
	lines.append("  At %s, state %s, path step %d of %d%s" % [_tile_link(a.tile), a.state, a.path_index, a.path.size(),
		", alert for %d min" % _minutes(a.alert_until - world.clock.tick) if a.alert_until > world.clock.tick else ""])
	if not a.inventory.stacks.is_empty():
		_stack_lines(world, a.inventory, lines)


static func _cart(world: WorldState, c: Cart, lines: PackedStringArray) -> void:
	lines.append("[b]The mule cart[/b]   of %s" % link(world, "household:%d" % c.household_id))
	for line in Describe.cart_lines(world, c):
		lines.append(esc(line.strip_edges()))
	var stops := PackedStringArray()
	for settlement in c.stops:
		stops.append("%s %s" % [link(world, "settlement:" + str(settlement)), _tile_link(c.stops[settlement])])
	lines.append("  At %s; stops: %s; path step %d of %d" % [_tile_link(c.tile), ", ".join(stops), c.path_index, c.path.size()])
	if c.driver_id != 0:
		lines.append("  Driver " + link(world, "pawn:%d" % c.driver_id))
	_stack_lines(world, c.inventory, lines)


# --- Tiles, settlements, factions -------------------------------------------------------

static func _tile_view(world: WorldState, t: Vector2i, lines: PackedStringArray) -> void:
	var tick := world.clock.tick
	lines.append("[b]Tile (%d, %d)[/b]   %s, chunk (%d, %d)%s" % [t.x, t.y, Terrain.name_of(world.map.get_terrain(t)),
		WorldMap.tile_to_chunk(t).x, WorldMap.tile_to_chunk(t).y, "" if world.pathfinder().is_walkable(t) else ", can't be walked"])
	lines.append("  " + esc(Light.describe(world, t, tick)))
	var here := PackedStringArray()
	for ref in targets_at(world, t):
		if not ref.begins_with("tile:"):
			here.append(link(world, ref))
	if not here.is_empty():
		lines.append("  Here: " + ", ".join(here))
	if world.fires.has(t):
		var f: Dictionary = world.fires[t]
		lines.append("  [color=#f84]Burning[/color] (%s): intensity %.2f, fuel %d" % [f["kind"], float(f["intensity"]), int(f["fuel"])])
	elif world.burnt.has(t):
		lines.append("  Burned out on day %d" % (int(world.burnt[t]) + 1))
	var fl := FireSystem.flammability(world, t)
	if fl > 0.0:
		lines.append("  Would burn: %s, flammability %.1f" % [FireSystem.kind_at(world, t), fl])
	if world.soaked.has(t) and int(world.soaked[t]) > tick:
		lines.append("  Soaked for %d min" % _minutes(int(world.soaked[t]) - tick))
	if world.trees.has(t):
		lines.append("  Tree: %s since day %d (%s)" % [world.trees[t]["stage"], int(world.trees[t]["since"]) + 1,
			_owner_link(world, world.ownership.owner_of(world.site_subject("tree", t)))])
	if world.deadwood.has(t):
		lines.append("  Deadwood: %d bundles" % int(world.deadwood[t]))
	if world.fields.has(t):
		var crop: Dictionary = world.crops.get(t, {})
		lines.append("  Field of %s: %s" % [_owner_link(world, str(world.fields[t])),
			"ploughed" if crop.is_empty() else esc(str(crop))])
	if world.dropped_torches.has(t):
		lines.append("  A lit torch lies here")
	var g := world.ground_at(t)
	if g != null:
		lines.append("[b]On the ground[/b]")
		_stack_lines(world, g, lines)


static func _settlement(world: WorldState, settlement: String, lines: PackedStringArray) -> void:
	var alive := 0
	var total := 0
	var households := PackedStringArray()
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.settlement != settlement:
			continue
		var living := 0
		for member_id in h.member_ids:
			var m: Pawn = world.people.get(member_id)
			if m != null:
				total += 1
				if m.alive:
					living += 1
		alive += living
		households.append("%s (%s, %d living, %df)" % [link(world, "household:%d" % h.id, h.name), esc(h.role), living,
			Market.coin_held(world, h.owner_key())])
	lines.append("[b]%s[/b]   %d of %d living" % [esc(_settlement_name(settlement)), alive, total])
	lines.append("  Households: " + (", ".join(households) if not households.is_empty() else "none"))
	if world.market.has_board(settlement):
		var board_tile := world.market.board_tile(world, settlement)
		lines.append("  Board at %s" % _tile_link(board_tile))
		for line in Describe.board_lines(world, settlement):
			lines.append(esc(line))
	_ownership(world, Ownership.commons(settlement), lines)


## A household's loans (Credit): what it owes and to whom, what it's owed, and coin lent to it
## still waiting at the lender's.
static func _credit(world: WorldState, h: Household, lines: PackedStringArray) -> void:
	var day := world.clock.day_index()
	var owes := PackedStringArray()
	var owed := PackedStringArray()
	var ids := world.loans.keys()
	ids.sort()
	for loan_id in ids:
		var loan: Dictionary = world.loans[loan_id]
		var left := int(loan["amount_f"]) - int(loan["repaid_f"])
		if left <= 0:
			continue
		var when := "overdue since day %d" % (int(loan["due_day"]) + 2) if day > int(loan["due_day"]) \
			else "due day %d" % (int(loan["due_day"]) + 1)
		if int(loan["borrower"]) == h.id:
			owes.append("%df to %s (%s)" % [left, link(world, "household:%d" % int(loan["lender"])), when])
		elif int(loan["lender"]) == h.id:
			owed.append("%df by %s (%s)" % [left, link(world, "household:%d" % int(loan["borrower"])), when])
	var waiting := Credit.to_collect_f(world, h)
	if owes.is_empty() and owed.is_empty() and waiting == 0:
		return
	var parts := PackedStringArray()
	if not owes.is_empty():
		parts.append("owes " + ", ".join(owes))
	if not owed.is_empty():
		parts.append("is owed " + ", ".join(owed))
	if waiting > 0:
		parts.append("%df lent to it waiting at the lender's" % waiting)
	lines.append("[b]Credit[/b]   " + "; ".join(parts))


## Today's hires (Labour): the hands a household took on, and those of its own working for others.
static func _hands(world: WorldState, h: Household, lines: PackedStringArray) -> void:
	var took := PackedStringArray()
	var gave := PackedStringArray()
	var ids := world.hires.keys()
	ids.sort()
	for hire_id in ids:
		var hire: Dictionary = world.hires[hire_id]
		var worker: Pawn = world.people.get(int(hire["worker"]))
		var text := "%s for %df (%s)" % [link(world, "pawn:%d" % int(hire["worker"])), int(hire["wage_f"]),
			"paid" if bool(hire["paid"]) else ("working" if bool(hire["worked"]) else "not started")]
		if int(hire["employer"]) == h.id:
			took.append(text)
		elif worker != null and worker.household_id == h.id:
			gave.append(text + " at " + link(world, "household:%d" % int(hire["employer"])))
	if not took.is_empty():
		lines.append("[b]Hands today[/b]   " + ", ".join(took))
	if not gave.is_empty():
		lines.append("[b]Working for others today[/b]   " + ", ".join(gave))


static func _faction(world: WorldState, f: Faction, lines: PackedStringArray) -> void:
	lines.append("[b]%s[/b]   seat %s, led by %s" % [esc(f.display_name), link(world, "settlement:" + f.seat),
		link(world, "pawn:%d" % f.leader_id) if world.people.has(f.leader_id) else "nobody"])
	lines.append("  Coin %df   reputation for crimes: %s" % [Market.coin_held(world, f.owner_key()), esc(str(f.crime_reputation))])
	var members := 0
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.alive and p.faction_id == f.id:
			members += 1
	lines.append("  %d living subjects" % members)
	var reported := 0
	var waiting := 0
	for crime_id in world.crimes:
		var c: Dictionary = world.crimes[crime_id]
		if not (c["reported"] as Dictionary).is_empty():
			var officer: Pawn = world.people.get(int(c["reported"]["to"]))
			if officer != null and officer.faction_id == f.id:
				reported += 1
		elif not (c["reporters"] as Array).is_empty():
			waiting += 1
	lines.append("  Crimes reported to its officers: %d; seen but not yet reported: %d" % [reported, waiting])
	_ownership(world, f.owner_key(), lines)
	var issued := PackedStringArray()
	for grant_id in world.ownership.grants:
		var g: Dictionary = world.ownership.grants[grant_id]
		if str(g["grantor"]) == f.owner_key():
			issued.append(_grant_text(world, g))
	if not issued.is_empty():
		lines.append("[b]Grants issued[/b]   " + _capped(issued))


# --- Items -------------------------------------------------------------------------------

static func _item(world: WorldState, d: ItemDef, lines: PackedStringArray) -> void:
	lines.append("[b]%s[/b] (%s)   %s" % [esc(d.display_name), d.id, esc(d.description)])
	var props := PackedStringArray()
	for prop in d.get_property_list():
		if not (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (int(prop["usage"]) & PROPERTY_USAGE_EDITOR):
			continue
		var prop_name := str(prop["name"])
		if prop_name in ["id", "display_name", "description"]:
			continue
		var v: Variant = d.get(prop_name)
		if int(prop["hint"]) == PROPERTY_HINT_ENUM and v is int:
			# Enums by name ("category Food"), from the hint "Food,Material,..." or "Food:0,...".
			var names := str(prop["hint_string"]).split(",")
			v = names[v].get_slice(":", 0) if v >= 0 and v < names.size() else v
		elif v == null or (v is bool and not v) or (v is float and is_zero_approx(v)) or (v is int and v == 0) \
				or ((v is String or v is PackedStringArray or v is Array or v is Dictionary) and v.is_empty()):
			continue
		props.append("%s %s" % [prop_name.replace("_", " "), esc(str(v))])
	lines.append("  " + ", ".join(props))
	var producing := PackedStringArray()
	for r in world.content.recipes_producing(d.id):
		producing.append(r.id)
	var using := PackedStringArray()
	for r in world.content.recipes_using(d.id):
		using.append(r.id)
	lines.append("  Made by: %s   used by: %s" % [", ".join(producing) if not producing.is_empty() else "no recipe",
		", ".join(using) if not using.is_empty() else "no recipe"])
	var prices := PackedStringArray()
	for settlement in world.market.settlements():
		prices.append("%s %.2ff" % [link(world, "settlement:" + str(settlement)), world.market.ref_price(str(settlement), d.id) * d.units_per_display_unit()])
	if not prices.is_empty():
		lines.append("  Board price (per %s): %s" % ["kg" if d.units_per_display_unit() > 1.0 else "piece", ", ".join(prices)])

	var held := PackedStringArray()
	var total := 0
	for entry in holders(world):
		var n := 0
		for stack in (entry["inventory"] as Inventory).stacks:
			if stack.item_id == d.id:
				n += stack.quantity
		if n > 0:
			total += n
			held.append("%s %s" % [link(world, str(entry["ref"])), d.format_quantity(n)])
	lines.append("[b]In the world[/b]   %s" % d.format_quantity(total))
	if not held.is_empty():
		lines.append("  " + _capped(held))

	# Where it came from and went (GDD pillar 1): the ledger's flows, by cause.
	var t: Dictionary = world.ledger.totals.get(d.id, {})
	lines.append("[b]Ledger[/b]   all time: made %s, used %s, lost %s" % [d.format_quantity(int(t.get(Ledger.CREATED, 0))),
		d.format_quantity(int(t.get(Ledger.CONSUMED, 0))), d.format_quantity(int(t.get(Ledger.DESTROYED, 0)))])
	_flow_lines(world, d, "today", world.ledger.today, lines)
	var recent := {}
	var days := 0
	for i in range(world.ledger.history.size() - 1, -1, -1):
		if days >= DAYS_OF_FLOWS:
			break
		days += 1
		var flows: Dictionary = world.ledger.history[i]["flows"]
		for k in flows:
			recent[k] = int(recent.get(k, 0)) + int(flows[k])
	if days > 0:
		_flow_lines(world, d, "the last %d days" % days, recent, lines)


static func _flow_lines(world: WorldState, d: ItemDef, when: String, flows: Dictionary, lines: PackedStringArray) -> void:
	var parts := PackedStringArray()
	var keys := flows.keys()
	keys.sort()
	for k in keys:
		var bits := str(k).split("|")
		if bits.size() == 3 and bits[0] == d.id:
			parts.append("%s %s (%s)" % [bits[1], d.format_quantity(int(flows[k])), esc(bits[2])])
	if not parts.is_empty():
		lines.append("  %s: %s" % [when.capitalize() if when == "today" else "Over " + when, ", ".join(parts)])
	elif world.ledger.history.is_empty() or when == "today":
		lines.append("  %s: nothing made, used or lost" % ("Today" if when == "today" else "Over " + when))


static func _stack(world: WorldState, found: Dictionary, lines: PackedStringArray) -> void:
	var stack: ItemStack = found["stack"]
	var d := world.content.item(stack.item_id)
	lines.append("[b]%s %s[/b]   stack %d, held by %s" % [d.format_quantity(stack.quantity), link(world, "item:" + d.id),
		stack.id, link(world, str(found["holder"]))])
	var parts := PackedStringArray(["owner " + _owner_link(world, stack.owner)])
	if stack.quality != ItemStack.NO_QUALITY:
		parts.append("quality " + ItemStack.QUALITY_NAMES[stack.quality])
	if stack.max_durability > 0:
		parts.append("durability %d of %d" % [stack.durability, stack.max_durability])
	if d.spoil_hours > 0.0:
		parts.append("%d%% fresh" % roundi((1.0 - stack.spoilage) * 100.0))
	parts.append("worth %.1ff" % (world.price_of(d.id) * stack.quantity))
	lines.append("  " + ", ".join(parts))
	lines.append("  " + made_text(world, stack))


## Where a stack came from: a durable item's own record (D23), or for bulk goods a pointer to
## the item's history in the ledger.
static func made_text(world: WorldState, stack: ItemStack) -> String:
	if stack.made.is_empty():
		return "Bulk goods keep no record of their own: see %s for where it's made and used" % link(world, "item:" + stack.item_id,
			world.content.item(stack.item_id).display_name.to_lower())
	var cause := str(stack.made.get("cause", ""))
	if cause == "worldgen":
		return "Made: before the world began (the starting stock)"
	var parts := PackedStringArray(["Made: %s" % esc(cause.trim_prefix("recipe:").replace("_", " "))])
	var maker: Pawn = world.people.get(int(stack.made.get("by", 0)))
	if maker != null:
		parts.append("by " + link(world, "pawn:%d" % maker.id))
	var at: Vector2i = stack.made.get("at", Vector2i(-1, -1))
	if at.x >= 0:
		var s := world.station_at(at)
		parts.append("at " + (link(world, "station:%d" % s.id) if s != null else _tile_link(at)))
	parts.append("on day %d" % (int(stack.made.get("day", 0)) + 1))
	return " ".join(parts)


# --- Helpers ------------------------------------------------------------------------------

## One line per stack of an inventory, each linked to the item and the stack.
static func _stack_lines(world: WorldState, inv: Inventory, lines: PackedStringArray) -> void:
	if inv.stacks.is_empty():
		lines.append("  nothing")
		return
	var n := 0
	for stack in inv.stacks:
		if n >= MAX_LIST:
			lines.append("  ... %d more stacks" % (inv.stacks.size() - n))
			break
		var d := world.content.item(stack.item_id)
		var extra := PackedStringArray()
		if d.spoil_hours > 0.0:
			extra.append("%d%% fresh" % roundi((1.0 - stack.spoilage) * 100.0))
		if stack.max_durability > 0:
			extra.append("%d/%d" % [stack.durability, stack.max_durability])
		lines.append("  %s %s  %s%s" % [link(world, "stack:%d" % stack.id, d.format_quantity(stack.quantity)), link(world, "item:" + d.id),
			_owner_link(world, stack.owner), "  (%s)" % ", ".join(extra) if not extra.is_empty() else ""])
		n += 1


## An owner key as a link where it names something inspectable.
static func _owner_link(world: WorldState, key: String) -> String:
	match Ownership.kind_of(key):
		"person":
			return link(world, "pawn:" + Ownership.id_of(key))
		"household":
			return link(world, "household:" + Ownership.id_of(key))
		"faction":
			return link(world, "faction:" + Ownership.id_of(key))
		"commons", "residents":
			return "%s of %s" % [Ownership.kind_of(key), link(world, "settlement:" + Ownership.id_of(key))]
		"members":
			return "members of %s" % link(world, "faction:" + Ownership.id_of(key))
	return esc(key)


## An ownership subject ("building:5", "station:9", "lords_forest"...) as a link where it can be.
static func _subject_link(world: WorldState, subject: String) -> String:
	var kind := _kind(subject)
	if kind in ["building", "station", "pawn", "household", "cart", "animal"] and _key(subject).is_valid_int():
		return link(world, subject)
	if kind == "field":
		return "field of " + _owner_link(world, _key(subject))
	return esc(subject)


static func _tile_link(t: Vector2i) -> String:
	return "[url=tile:%d,%d](%d, %d)[/url]" % [t.x, t.y, t.x, t.y]


static func _capped(parts: PackedStringArray) -> String:
	if parts.size() <= MAX_LIST:
		return ", ".join(parts)
	return ", ".join(parts.slice(0, MAX_LIST)) + ", ... %d more" % (parts.size() - MAX_LIST)


static func _minutes(ticks: int) -> int:
	return roundi(ticks * SimClock.GAME_SECONDS_PER_TICK / 60.0)


## A tick as "day N hh:mm".
static func _when(tick: int) -> String:
	var minutes := (tick % SimClock.TICKS_PER_DAY) * 60 / SimClock.TICKS_PER_HOUR
	return "day %d %02d:%02d" % [tick / SimClock.TICKS_PER_DAY + 1, minutes / 60, minutes % 60]


static func _settlement_name(settlement: String) -> String:
	return "Hale Market" if settlement == "hale_market" else settlement.capitalize()


static func _kind(ref: String) -> String:
	var at := ref.find(":")
	return ref if at < 0 else ref.substr(0, at)


static func _key(ref: String) -> String:
	var at := ref.find(":")
	return "" if at < 0 else ref.substr(at + 1)


static func _tile(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i(-1, -1)
	return Vector2i(parts[0].to_int(), parts[1].to_int())
