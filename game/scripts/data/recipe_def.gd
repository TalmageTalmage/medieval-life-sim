class_name RecipeDef
extends Resource
## A way of turning inputs into outputs (GDD §30). In Phase 1 NPCs and the player
## alike do it as a timed action with a skill roll.
##
## Where it can be done: at any of `stations`, or at a `site` on the map.
## With neither, it can be done anywhere. Quantities are in each item's base
## unit (grams for goods sold by weight, pieces otherwise).

## Map sites a recipe can be done at instead of a workstation.
const SITES := ["", "tree", "deadwood", "field", "ripe_crop", "stream"]
## Effects on the world beyond consuming inputs and making outputs.
const EFFECTS := ["", "fell_tree", "remove_deadwood", "sow", "harvest", "repair_tool"]
## Rights the worker must hold (GDD §9.5, §25).
const RIGHTS := ["", "cutting_licence", "hunting_licence", "deadwood_gathering"]

@export var id: String = ""
@export var display_name: String = ""

@export_group("Where")
@export var stations: PackedStringArray = PackedStringArray()
@export var site: String = ""
## The crop sown (site "field", effect "sow") or harvested (site "ripe_crop", effect "harvest").
@export var plant: String = ""
## The station must be lit (a burning hearth).
@export var needs_lit_station: bool = false
@export var required_right: String = ""

@export_group("Items")
@export var inputs: Dictionary[String, int] = {}
@export var outputs: Dictionary[String, int] = {}
## Item id of a tool the worker must hold; it loses 1 durability per use.
@export var tool: String = ""

@export_group("Work")
@export var skill: String = ""
## In-game minutes of attended work.
@export var work_minutes: float = 0.0
## In-game hours it then needs unattended (charcoal clamp, smokehouse).
@export var wait_hours: float = 0.0
## Scales skill XP and how hard a good result is.
@export var difficulty: float = 1.0

@export_group("Effect")
@export var effect: String = ""
@export var effect_amount: float = 0.0


func total_hours() -> float:
	return work_minutes / 60.0 + wait_hours
