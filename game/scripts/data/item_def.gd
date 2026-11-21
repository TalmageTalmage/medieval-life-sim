class_name ItemDef
extends Resource
## One kind of item (GDD §28).
##
## Quantities are always whole numbers in the item's base unit:
##   measure = GRAMS  - goods sold by weight (grain, flour, venison, salt): 1 unit = 1 g
##   measure = PIECES - everything else: 1 unit = 1 piece (a log, a loaf, a bundle, a farthing)
## Prices and meals are given per kilogram for GRAMS goods and per piece otherwise,
## matching the tables in the design doc.

enum Measure { PIECES, GRAMS }
enum Category { MATERIAL, FUEL, FOOD, TOOL, WEAPON, AMMUNITION, CLOTHING, CONTAINER, MONEY, MISC }
enum Slot { NONE, MAIN_HAND, OFF_HAND, TWO_HANDED, CLOTHING, BACK }
## Where an item comes from ("everything comes from somewhere"):
##   MADE        - the output of a recipe
##   NATURE      - comes straight from the world by an action that isn't a recipe (a hunted carcass)
##   WORLD_STOCK - in Phase 1 it exists only in the stores made at world creation (imports come in Phase 4)
##   MONEY       - struck at a mint (Phase 4); in Phase 1 only world-creation coin exists
enum Origin { MADE, NATURE, WORLD_STOCK, MONEY }

const GRAMS_PER_KG := 1000

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.MISC
@export var measure: Measure = Measure.PIECES
@export var origin: Origin = Origin.MADE

@export_group("Weight and value")
## Kilograms per piece. Must be 0 for GRAMS goods, which weigh 1 g per unit.
@export var piece_mass_kg: float = 0.0
## Base reference price in farthings, per piece (or per kg for GRAMS goods).
@export var base_value_f: float = 0.0
## Size of one lot on the bulk board, in base units (grams or pieces). 0 = not traded in bulk.
@export var bulk_lot: int = 0

@export_group("Food and spoilage")
## Meals provided, per piece (or per kg for GRAMS goods). 0 = not eaten as is.
@export var meals: float = 0.0
## Hours until it spoils at normal temperature; winter and granaries halve the rate. 0 = never.
@export var spoil_hours: float = 0.0
## How a food tastes, for the Mood need (deferred): "tasty", "plain" or "dull". Until Mood
## exists it stands in as taste: households pay a little more a meal for tasty food.
@export var mood_tags: PackedStringArray = PackedStringArray()

@export_group("Equipment")
@export var slot: Slot = Slot.NONE
## Uses before it breaks (tools, weapons), or days of wear (clothing).
## Each repair restores 50% but lowers the maximum by 20%. Worn-out clothes can
## still be worn until Warmth and Mood exist. 0 = no durability (and the item stacks).
@export var max_durability: int = 0
## Worn out, it breaks and is thrown away instead of being kept for repair (a cooking pot, D39).
@export var breaks: bool = false
## Whether made pieces carry a quality (Poor / Plain / Good / Fine / Masterwork).
@export var has_quality: bool = false
## Kept for the Warmth need (deferred).
@export var warmth: float = 0.0
## Extra carrying capacity while worn (packs).
@export var carry_bonus_kg: float = 0.0

@export_group("Light and use")
## Light radius in tiles while lit (torches).
@export var light_radius: float = 0.0
## Hours a lit piece burns before it is used up.
@export var burn_hours: float = 0.0
## Chance a used piece can be picked up again (arrows).
@export var recover_chance: float = 0.0


## Base units per kilogram or per piece: 1000 for GRAMS goods, 1 otherwise.
func units_per_display_unit() -> int:
	return GRAMS_PER_KG if measure == Measure.GRAMS else 1


func weight_kg(quantity: int) -> float:
	if measure == Measure.GRAMS:
		return quantity / float(GRAMS_PER_KG)
	return quantity * piece_mass_kg


## Base reference price of one base unit (one gram or one piece), in farthings.
func base_price_per_unit() -> float:
	return base_value_f / units_per_display_unit()


func meals_in(quantity: int) -> float:
	return meals * quantity / units_per_display_unit()


func is_stackable() -> bool:
	return max_durability == 0


## "12.5 kg" for GRAMS goods, "3" for pieces.
func format_quantity(quantity: int) -> String:
	if measure == Measure.GRAMS:
		return "%s kg" % String.num(quantity / float(GRAMS_PER_KG), 3)
	return str(quantity)
