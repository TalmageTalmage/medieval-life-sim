class_name BuildingDef
extends Resource
## A kind of building (GDD §13, §22). In Phase 1 buildings stand from world
## creation; building them comes in Phase 3. Walls run along the edges of the
## footprint (thin, between tiles), so every footprint tile is floor; people go
## in and out through the one door. Walls block movement, and from step 6 sight.

const WALL_MATERIALS := ["timber", "stone"]
const ROOF_MATERIALS := ["thatch", "slate"]

@export var id: String = ""
@export var display_name: String = ""
## Footprint in tiles (x by y) before rotation. One tile is 1.5 m.
@export var size := Vector2i(3, 3)
@export var wall_material: String = "timber"
@export var roof_material: String = "thatch"
