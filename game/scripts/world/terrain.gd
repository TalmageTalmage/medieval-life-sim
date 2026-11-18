class_name Terrain
extends RefCounted
## Ground types. Phase 1a draws them as flat placeholder colors; painted tiles
## replace them in Phase 9. Trees, buildings and crops are objects on top of
## the ground, added in later steps.

enum { GRASS, MEADOW, FOREST, WATER, ROAD, FIELD, YARD, PASTURE, SQUARE }

const COUNT := 9
const NAMES := ["Grass", "Meadow", "Forest floor", "Water", "Road", "Field", "Yard", "Pasture", "Market square"]
const WALKABLE := [true, true, true, false, true, true, true, true, true]
## How slow each ground is to walk on (1 = grass). Roads are faster, forest and ploughed fields slower.
const MOVE_COST := [1.0, 1.1, 1.4, 0.0, 0.8, 1.3, 1.0, 1.1, 0.9]
## Bare earth, which rain turns to mud: the road, ploughed fields and yards.
const DIRT := [false, false, false, false, true, true, true, false, false]

static var COLORS: Array[Color] = [
	Color("5f7d3b"),  # grass
	Color("7f8b46"),  # meadow
	Color("3d5330"),  # forest floor
	Color("3f6f8e"),  # water
	Color("8b7455"),  # road
	Color("6f5337"),  # field (ploughed)
	Color("8e7e5d"),  # yard (packed earth)
	Color("6e8f44"),  # pasture
	Color("9a917d"),  # market square
]


static func name_of(terrain: int) -> String:
	if terrain < 0 or terrain >= COUNT:
		return "outside the map"
	return NAMES[terrain]


static func is_dirt(terrain: int) -> bool:
	return terrain >= 0 and terrain < COUNT and DIRT[terrain]


static func is_walkable(terrain: int) -> bool:
	return terrain >= 0 and terrain < COUNT and WALKABLE[terrain]
