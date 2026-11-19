class_name Inventory
extends RefCounted
## A list of item stacks: what a person carries, or a household's stores.
## Weight-only in Phase 1 (bulk comes in Phase 2). Adding never checks capacity;
## callers ask can_fit() first. Moving items between inventories never touches
## the ledger: only creating, consuming and destroying do (see WorldState).

var stacks: Array[ItemStack] = []
## Kilograms this inventory can hold. INF for stores.
var capacity_kg: float = INF


## Adds a stack, merging it into the matching one closest in age if there is one.
## Returns the stack it ended up in. Stacks of one item are kept oldest (most spoiled)
## first, so everything that takes from the front (take(), eating, recipes, selling)
## uses the oldest first.
func add(stack: ItemStack) -> ItemStack:
	if stack.quantity <= 0:
		return stack
	var into: ItemStack = null
	for existing in stacks:
		if existing.can_merge_with(stack) and (into == null
				or absf(existing.spoilage - stack.spoilage) < absf(into.spoilage - stack.spoilage)):
			into = existing
	if into == null:
		_insert(stack)
		return stack
	var before := into.spoilage
	into.absorb(stack)
	if into.spoilage != before:
		stacks.erase(into)
		_insert(into)
	return into


## Puts a stack before the first fresher stack of the same item (at the end if none).
func _insert(stack: ItemStack) -> void:
	for i in stacks.size():
		var other := stacks[i]
		if other.item_id == stack.item_id and other.spoilage < stack.spoilage:
			stacks.insert(i, stack)
			return
	stacks.append(stack)


## Removes up to `qty` of an item (optionally only one owner's), oldest stacks first,
## and returns what was removed. Part of a stack is split off with a new id from `ids`.
func take(item_id: String, qty: int, ids: IdAllocator, owner: String = "") -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var remaining := qty
	for stack in stacks.duplicate():
		if remaining <= 0:
			break
		if stack.item_id != item_id or (owner != "" and stack.owner != owner):
			continue
		if stack.quantity <= remaining:
			stacks.erase(stack)
			out.append(stack)
			remaining -= stack.quantity
		else:
			out.append(stack.split(remaining, ids.next("stack")))
			remaining = 0
	return out


func remove_stack(stack: ItemStack) -> bool:
	var index := stacks.find(stack)
	if index == -1:
		return false
	stacks.remove_at(index)
	return true


func find(stack_id: int) -> ItemStack:
	for stack in stacks:
		if stack.id == stack_id:
			return stack
	return null


func count(item_id: String, owner: String = "") -> int:
	var total := 0
	for stack in stacks:
		if stack.item_id == item_id and (owner == "" or stack.owner == owner):
			total += stack.quantity
	return total


func weight_kg(db: ContentDB) -> float:
	var total := 0.0
	for stack in stacks:
		total += db.item(stack.item_id).weight_kg(stack.quantity)
	return total


func can_fit(db: ContentDB, item_id: String, qty: int, already_kg: float = -1.0) -> bool:
	var used := already_kg if already_kg >= 0.0 else weight_kg(db)
	return used + db.item(item_id).weight_kg(qty) <= capacity_kg + 0.000001


## item id -> total quantity, for the ledger.
func totals(into: Dictionary) -> void:
	for stack in stacks:
		into[stack.item_id] = int(into.get(stack.item_id, 0)) + stack.quantity


func get_state() -> Dictionary:
	var states := []
	for stack in stacks:
		states.append(stack.get_state())
	return {"capacity_kg": capacity_kg if capacity_kg != INF else -1.0, "stacks": states}


## An inventory rebuilt from get_state(), its stacks in the same order (loading a save).
static func from_state(state: Dictionary) -> Inventory:
	var inv := Inventory.new()
	var capacity := float(state["capacity_kg"])
	inv.capacity_kg = INF if capacity < 0.0 else capacity
	for stack_state in state["stacks"]:
		inv.stacks.append(ItemStack.from_state(stack_state))
	return inv
