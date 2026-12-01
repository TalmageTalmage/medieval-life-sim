class_name Services
extends RefCounted
## Paid services other than shops and the board (GDD §9.1, §25, §34).
##
## Repairs: the owner pays the smith 4f at his home and leaves the tool on his forge.
## The smith repairs it when he's free (+50% durability; the tool's maximum drops 20%; a bundle
## of charcoal), and the owner collects it from the forge. A tool goes only while the smith has
## room for it (charcoal beyond the tools already waiting, D53, D55). If the smith's household
## is gone (nobody of it left alive), or the tool has waited REPAIR_WAIT_DAYS unmended, the owner
## takes it back unmended: it's still theirs, and the fee stays paid.
##
## The lord's mills and ovens: anyone in the settlement may use them. When someone
## other than the tenant baker does, the baker keeps 1/16 of the flour milled and one
## loaf in 8 baked (the fee in kind).

const REPAIR_FEE_F := 4
## A tool is repaired while its maximum is at least half the new tool's; after that it's replaced.
const REPAIRABLE_ABOVE := 0.5
const TENANT_FEES := {"mill_flour": 1.0 / 16.0, "bake_bread": 1.0 / 8.0}

## order id -> {"id", "customer": owner key, "provider": household id, "forge": station id,
##   "stack": stack id, "item", "day", "done": bool}
var repairs: Dictionary = {}


## The forge of the household that repairs tools in a settlement (the smith), or null.
static func repairer(world: WorldState, settlement: String) -> Household:
	var ids := world.households.keys()
	ids.sort()
	for household_id in ids:
		var h: Household = world.households[household_id]
		if h.settlement == settlement and h.role == "smith" and JobScripts.household_station(world, h.id, "forge") != null \
				and is_going(world, h):
			return h
	return null


## Whether anyone of a household is still alive to do its work.
static func is_going(world: WorldState, h: Household) -> bool:
	for pawn_id in h.member_ids:
		if (world.people[pawn_id] as Pawn).alive:
			return true
	return false


## A tool left at the forge this many days unmended is taken back (the smith has no charcoal).
const REPAIR_WAIT_DAYS := 2


## Whether a repair order can still be done: its provider's household is going, and it hasn't
## waited REPAIR_WAIT_DAYS days unmended.
static func can_be_done(world: WorldState, order: Dictionary) -> bool:
	var provider: Household = world.households.get(int(order["provider"]))
	if provider == null or not is_going(world, provider):
		return false
	return bool(order["done"]) or world.clock.day_index() - int(order["day"]) < REPAIR_WAIT_DAYS


## How many more tools the smith could mend now (D53, D55): his charcoal at his forge and at
## home, a bundle a repair, less the tools already waiting at his forge.
static func repair_room(world: WorldState, provider: Household) -> int:
	var key := provider.owner_key()
	var forge := JobScripts.household_station(world, provider.id, "forge")
	var charcoal := provider.stores.count("charcoal", key) + (forge.pile.count("charcoal", key) if forge != null else 0)
	return charcoal - world.services.waiting_for(provider.id).size()


## Whether the smith could mend one more tool now.
static func ready_to_repair(world: WorldState, provider: Household) -> bool:
	return repair_room(world, provider) > 0


static func any_repairer(world: WorldState, prefer_settlement: String) -> Household:
	var h := repairer(world, prefer_settlement)
	if h != null:
		return h
	for settlement in world.market.settlements():
		h = repairer(world, settlement)
		if h != null:
			return h
	return null


## Whether a worn tool is still worth repairing.
static func repairable(world: WorldState, stack: ItemStack) -> bool:
	var d := world.content.item(stack.item_id)
	return d.max_durability > 0 and not d.breaks and stack.max_durability >= d.max_durability * REPAIRABLE_ABOVE


## Leaves a tool the pawn carries on the provider's forge (the fee already paid). "" or why not.
func drop_off(world: WorldState, p: Pawn, stack_id: int, provider: Household) -> String:
	var forge := JobScripts.household_station(world, provider.id, "forge")
	if forge == null or not world.near(p.tile, forge.tile):
		return "not at the forge"
	var stack := p.inventory.find(stack_id)
	if stack == null or not world.ownership.belongs_to(p, stack.owner):
		return "hasn't got the tool"
	p.inventory.remove_stack(stack)
	forge.pile.add(stack)
	p.forget_missing_equipment()
	var order_id := world.ids.next("repair")
	repairs[order_id] = {"id": order_id, "customer": stack.owner, "provider": provider.id, "forge": forge.id,
		"stack": stack.id, "item": stack.item_id, "day": world.clock.day_index(), "done": false}
	return ""


## Repairs waiting at a provider's forge, oldest first.
func waiting_for(provider_id: int) -> Array:
	var out := []
	for order in _sorted():
		if int(order["provider"]) == provider_id and not order["done"]:
			out.append(order)
	return out


## A customer's orders (waiting or done but not collected), oldest first.
func orders_of(customer: String) -> Array:
	var out := []
	for order in _sorted():
		if order["customer"] == customer:
			out.append(order)
	return out


## Called when a tool has been repaired at a forge.
func repaired(stack_id: int) -> void:
	for order in _sorted():
		if int(order["stack"]) == stack_id and not order["done"]:
			order["done"] = true


## The owner takes a repaired tool back from the forge. "" or why not.
func collect(world: WorldState, p: Pawn, order_id: int) -> String:
	var order: Dictionary = repairs.get(order_id, {})
	if order.is_empty():
		return "no such repair"
	var forge: Station = world.stations.get(int(order["forge"]))
	if forge == null or not world.near(p.tile, forge.tile):
		return "not at the forge"
	var stack := forge.pile.find(int(order["stack"]))
	if stack == null:
		repairs.erase(order_id)
		return "the tool is gone"
	if not world.ownership.belongs_to(p, stack.owner):
		return "not their tool"
	forge.pile.remove_stack(stack)
	p.inventory.add(stack)
	if not order["done"]:
		Shops.count_sale(world, "repair_taken_back", 1)  # a dev count for the survey
	repairs.erase(order_id)
	return ""


func _sorted() -> Array:
	var ids := repairs.keys()
	ids.sort()
	var out := []
	for order_id in ids:
		out.append(repairs[order_id])
	return out


## The tenant household of a lord's station (the baker renting his mill and oven), or 0.
static func tenant_of(world: WorldState, station: Station) -> int:
	var subject := station.subject()
	var ids := world.ownership.grants.keys()
	ids.sort()
	for grant_id in ids:
		var g: Dictionary = world.ownership.grants[grant_id]
		if g["subject"] == subject and g["right"] == Ownership.RIGHT_USE and int(g["kind"]) == Ownership.RightKind.RENTED \
				and Ownership.kind_of(str(g["grantee"])) == "household":
			return Ownership.id_of(str(g["grantee"])).to_int()
	return 0


## The tenant's fee in kind on an output made at the lord's station by someone else:
## [tenant owner key, quantity], or [] if none is due.
static func tenant_fee(world: WorldState, p: Pawn, station: Station, recipe_id: String, qty: int) -> Array:
	if station == null or not TENANT_FEES.has(recipe_id):
		return []
	var tenant := tenant_of(world, station)
	if tenant == 0 or tenant == p.household_id:
		return []
	var fee := floori(qty * float(TENANT_FEES[recipe_id]))
	return [Ownership.household(tenant), fee] if fee > 0 else []


func get_state() -> Dictionary:
	return {"repairs": repairs}


func set_state(state: Dictionary) -> void:
	repairs = state["repairs"]
