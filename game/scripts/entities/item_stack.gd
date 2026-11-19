class_name ItemStack
extends RefCounted
## A quantity of one item with one owner (GDD §12: stacks with different owners
## never merge). Quantity is in the item's base unit: grams for goods sold by
## weight, pieces otherwise. Items with durability (tools, clothing) are always
## stacks of one, each with its own wear.
## Where a stack is (which inventory) says who holds it; `owner` says whose it is.

const NO_QUALITY := -1
## Perishable stacks merge only when their spoilage is this close (a tenth of the item's
## life), so batches of different ages stay apart and the oldest can be used first.
const MERGE_SPAN := 0.1
enum Quality { POOR, PLAIN, GOOD, FINE, MASTERWORK }
const QUALITY_NAMES := ["Poor", "Plain", "Good", "Fine", "Masterwork"]

var id: int = 0
var item_id: String = ""
var quantity: int = 0
## An Ownership owner key, e.g. "household:3" or "faction:barony_of_hale".
var owner: String = Ownership.NOBODY
var quality: int = NO_QUALITY
## Current durability and current maximum (repairs lower the maximum). 0 = none.
var durability: int = 0
var max_durability: int = 0
## How much of its life a perishable has used up: 0 = fresh, 1 = spoiled (SpoilageSystem).
var spoilage: float = 0.0
## Where a durable item (a stack of one: tools, clothing, weapons) came from (D23):
## {"cause": the ledger's cause ("recipe:forge_knife", "worldgen"...), "day", "by": the pawn
## who made it (0 for nobody), "at": the tile}. Empty for bulk goods: their history is the
## ledger's, by item.
var made: Dictionary = {}


func _init(stack_id: int = 0, item: String = "", qty: int = 0, owner_key: String = Ownership.NOBODY,
		item_quality: int = NO_QUALITY) -> void:
	id = stack_id
	item_id = item
	quantity = qty
	owner = owner_key
	quality = item_quality


func is_stackable() -> bool:
	return max_durability == 0


func can_merge_with(other: ItemStack) -> bool:
	return other.item_id == item_id and other.owner == owner and other.quality == quality \
		and is_stackable() and other.is_stackable() and absf(other.spoilage - spoilage) <= MERGE_SPAN


## Adds another stack into this one; spoilage averages by quantity.
func absorb(other: ItemStack) -> void:
	var total := quantity + other.quantity
	if total > 0:
		spoilage = (spoilage * quantity + other.spoilage * other.quantity) / total
	quantity = total


## Splits off `qty` into a new stack with the given id.
func split(qty: int, new_id: int) -> ItemStack:
	var part := ItemStack.new(new_id, item_id, qty, owner, quality)
	part.spoilage = spoilage
	part.made = made.duplicate()
	quantity -= qty
	return part


func quality_name() -> String:
	return "" if quality == NO_QUALITY else QUALITY_NAMES[quality]


func get_state() -> Dictionary:
	var state := {"id": id, "item": item_id, "qty": quantity, "owner": owner, "quality": quality,
		"durability": durability, "max_durability": max_durability, "spoilage": spoilage}
	if not made.is_empty():
		state["made"] = made
	return state


static func from_state(state: Dictionary) -> ItemStack:
	var s := ItemStack.new(int(state["id"]), str(state["item"]), int(state["qty"]), str(state["owner"]), int(state["quality"]))
	s.durability = int(state["durability"])
	s.max_durability = int(state["max_durability"])
	s.spoilage = float(state["spoilage"])
	s.made = state.get("made", {})
	return s
