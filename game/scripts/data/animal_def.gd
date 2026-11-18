class_name AnimalDef
extends Resource
## A kind of animal (GDD §31). Wild animals live as a regional population;
## domestic ones are owned and fed.

enum Kind { WILD, DOMESTIC }

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.WILD

@export_group("Body")
@export var hp: int = 0
## Tiles per second.
@export var walk_speed: float = 0.0
@export var flee_speed: float = 0.0
## Base distance in tiles at which it notices people and flees, before the
## other person's Stealth and the light are applied: (base - Stealth) x light.
@export var flee_distance: float = 0.0
## What a killed animal becomes.
@export var carcass_item: String = ""

@export_group("Population (wild)")
## Season births happen in (SimClock.Season), or -1.
@export var birth_season: int = -1
## Net growth per year while below capacity (0.25 = +25%).
@export var growth_per_year: float = 0.0
## Below this many, there are no births.
@export var min_breeding_population: int = 0
@export var default_capacity: int = 0
@export var default_start_population: int = 0

@export_group("Feeding (domestic)")
## Grazes pasture from spring to autumn.
@export var grazes: bool = false
@export var winter_fodder_item: String = ""
## Per day in winter, in the fodder item's base unit.
@export var winter_fodder_per_day: int = 0
