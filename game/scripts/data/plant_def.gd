class_name PlantDef
extends Resource
## A crop or tree (GDD §31). What harvesting gives is defined by its harvest recipe.

enum Kind { CROP, TREE }

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.CROP

@export_group("Growth")
## In-game days from sowing (or sprouting) to ripe or mature.
@export var grow_days: float = 0.0
## Seasons it can be sown in (SimClock.Season values). Empty = it spreads by itself.
@export var sow_seasons: PackedInt32Array = PackedInt32Array()
@export var seed_item: String = ""
## Seed per tile, in the seed item's base unit.
@export var seed_per_tile: int = 0
@export var harvest_recipe: String = ""

@export_group("Weather")
## Frost kills it if it is still in the field in winter.
@export var killed_by_frost: bool = false
## Most of its yield a summer dry spell can take (0.3 = up to 30%).
@export var dry_spell_yield_loss: float = 0.0

@export_group("Trees")
## Saplings each mature tree spreads per day, where there is room.
@export var spread_per_day: float = 0.0
## Deadwood bundles each mature tree drops per day.
@export var deadwood_per_day: float = 0.0
