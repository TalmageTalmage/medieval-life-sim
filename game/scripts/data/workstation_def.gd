class_name WorkstationDef
extends Resource
## A place where work is done or that serves a purpose: hearth, oven, forge,
## well, bed, market cross... (GDD §29). Buildings that hold them come in Phase 3;
## in Phase 1 they are placed at world creation.

enum LitMode { NEVER, WHILE_FUELED, WHILE_WORKING }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Fire and light")
@export var lit_mode: LitMode = LitMode.NEVER
## Light radius in tiles while lit (GDD §38).
@export var light_radius: float = 0.0
## Item it burns to stay lit (hearths), and how long one unit lasts.
@export var fuel_item: String = ""
@export var fuel_hours_per_unit: float = 0.0
## How much faster it burns fuel in winter (hearths: 2).
@export var winter_fuel_multiplier: float = 1.0
## Can throw sparks and start fires while lit (GDD §39).
@export var spark_source: bool = false

@export_group("Purpose")
## People who can sleep in it.
@export var sleep_capacity: int = 0
@export var is_storage: bool = false
## How fast perishables kept in its pile spoil, relative to normal: granaries (the
## lord's barns) 0.5 (GDD §28).
@export var spoil_rate: float = 1.0
@export var is_water_source: bool = false
## Unattended work (a recipe with wait_hours): how many loads of it go in at once, as one
## batch that finishes wait_hours after the last load (the smokehouse: 4 loads, a deer's worth).
@export var batch_loads: int = 1
## Holds a bulk board (market cross, market square).
@export var has_board: bool = false
## Has stall spaces on market day.
@export var has_stalls: bool = false
