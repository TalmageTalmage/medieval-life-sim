class_name ContentDB
extends RefCounted
## All content definitions, loaded from the .tres files under res://data:
##   data/items, data/recipes, data/workstations, data/plants, data/animals, data/skills, data/traits,
##   data/buildings
## Each file holds one definition, and its id must match the file name.
## validate() checks that every reference resolves and the numbers make sense.
## Content never changes during play, so one shared copy serves every world.

const DATA_ROOT := "res://data"
const TABLES := ["items", "recipes", "workstations", "plants", "animals", "skills", "traits", "buildings"]

var items: Dictionary = {}  # id -> ItemDef
var recipes: Dictionary = {}  # id -> RecipeDef
var workstations: Dictionary = {}  # id -> WorkstationDef
var plants: Dictionary = {}  # id -> PlantDef
var animals: Dictionary = {}  # id -> AnimalDef
var skills: Dictionary = {}  # id -> SkillDef
var traits: Dictionary = {}  # id -> TraitDef
var buildings: Dictionary = {}  # id -> BuildingDef
## Problems found while loading (bad files, duplicate ids, ids not matching file names).
var load_errors := PackedStringArray()
var _light_stations: Array[String] = []
var _light_stations_known := false

static var _shared: ContentDB = null


## The game's content, loaded once. Any problem is reported as an engine error.
static func shared() -> ContentDB:
	if _shared == null:
		_shared = load_from(DATA_ROOT)
		for problem in _shared.load_errors + _shared.validate():
			push_error("Content: %s" % problem)
	return _shared


static func load_from(root: String) -> ContentDB:
	var db := ContentDB.new()
	db._load_folder(root.path_join("items"), ItemDef)
	db._load_folder(root.path_join("recipes"), RecipeDef)
	db._load_folder(root.path_join("workstations"), WorkstationDef)
	db._load_folder(root.path_join("plants"), PlantDef)
	db._load_folder(root.path_join("animals"), AnimalDef)
	db._load_folder(root.path_join("skills"), SkillDef)
	db._load_folder(root.path_join("traits"), TraitDef)
	db._load_folder(root.path_join("buildings"), BuildingDef)
	return db


## Adds one definition to the right table (used by the loader and by tests).
func add(def: Resource) -> void:
	var table := _table_for(def)
	var def_id := str(def.get("id"))
	if def_id == "":
		load_errors.append("a %s has no id" % def.get_script().get_global_name())
	elif table.has(def_id):
		load_errors.append("duplicate %s id '%s'" % [def.get_script().get_global_name(), def_id])
	else:
		table[def_id] = def
		_light_stations_known = false


func item(item_id: String) -> ItemDef:
	return items.get(item_id)


func recipe(recipe_id: String) -> RecipeDef:
	return recipes.get(recipe_id)


func workstation(station_id: String) -> WorkstationDef:
	return workstations.get(station_id)


## Workstations that give light while lit (hearth, oven, forge), sorted by id.
func light_stations() -> Array[String]:
	if not _light_stations_known:
		_light_stations.clear()
		for station_id in _sorted_keys(workstations):
			if (workstations[station_id] as WorkstationDef).light_radius > 0.0:
				_light_stations.append(station_id)
		_light_stations_known = true
	return _light_stations


func plant(plant_id: String) -> PlantDef:
	return plants.get(plant_id)


func animal(animal_id: String) -> AnimalDef:
	return animals.get(animal_id)


func skill(skill_id: String) -> SkillDef:
	return skills.get(skill_id)


func building(building_id: String) -> BuildingDef:
	return buildings.get(building_id)


## Recipes that output the item, sorted by id.
func recipes_producing(item_id: String) -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for recipe_id in _sorted_keys(recipes):
		var r: RecipeDef = recipes[recipe_id]
		if r.outputs.has(item_id):
			out.append(r)
	return out


## Recipes that take the item as an input, sorted by id.
func recipes_using(item_id: String) -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for recipe_id in _sorted_keys(recipes):
		var r: RecipeDef = recipes[recipe_id]
		if r.inputs.has(item_id):
			out.append(r)
	return out


func summary() -> String:
	return "%d items, %d recipes, %d workstations, %d buildings, %d plants, %d animals, %d skills, %d traits" % [
		items.size(), recipes.size(), workstations.size(), buildings.size(), plants.size(), animals.size(),
		skills.size(), traits.size()]


## A hash of every definition's data. It changes whenever any content changes,
## so saves (step 7) can tell they were made with different content.
func content_hash() -> String:
	var state := {}
	for table_name in TABLES:
		var table: Dictionary = get(table_name)
		var defs := {}
		for def_id in table:
			defs[def_id] = _def_state(table[def_id])
		state[table_name] = defs
	return StateHash.hex(state)


## Every problem with the content: references that don't resolve and numbers out of range.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	for item_id in _sorted_keys(items):
		_check_item(items[item_id], problems)
	for recipe_id in _sorted_keys(recipes):
		_check_recipe(recipes[recipe_id], problems)
	for station_id in _sorted_keys(workstations):
		_check_workstation(workstations[station_id], problems)
	for plant_id in _sorted_keys(plants):
		_check_plant(plants[plant_id], problems)
	for animal_id in _sorted_keys(animals):
		_check_animal(animals[animal_id], problems)
	for skill_id in _sorted_keys(skills):
		var s: SkillDef = skills[skill_id]
		if s.display_name == "":
			problems.append("skill %s: no display name" % skill_id)
	for trait_id in _sorted_keys(traits):
		var t: TraitDef = traits[trait_id]
		if t.display_name == "":
			problems.append("trait %s: no display name" % trait_id)
		for key in t.modifiers:
			if not TraitDef.MODIFIERS.has(key):
				problems.append("trait %s: unknown modifier '%s'" % [trait_id, key])
			elif t.modifiers[key] <= 0.0:
				problems.append("trait %s: modifier '%s' must be positive" % [trait_id, key])
	for building_id in _sorted_keys(buildings):
		var b: BuildingDef = buildings[building_id]
		if b.display_name == "" or b.size.x < 2 or b.size.y < 2:
			problems.append("building %s: needs a name and a footprint of at least 2x2" % building_id)
		if not BuildingDef.WALL_MATERIALS.has(b.wall_material) or not BuildingDef.ROOF_MATERIALS.has(b.roof_material):
			problems.append("building %s: unknown wall or roof material" % building_id)
	return problems


func _check_item(d: ItemDef, problems: PackedStringArray) -> void:
	var where := "item %s" % d.id
	if d.display_name == "":
		problems.append("%s: no display name" % where)
	if d.measure == ItemDef.Measure.GRAMS:
		if d.piece_mass_kg != 0.0:
			problems.append("%s: goods sold by weight must have piece_mass_kg 0" % where)
	elif d.piece_mass_kg <= 0.0:
		problems.append("%s: piece_mass_kg must be positive" % where)
	if d.base_value_f < 0.0 or d.bulk_lot < 0 or d.meals < 0.0 or d.spoil_hours < 0.0 or d.max_durability < 0:
		problems.append("%s: negative value, lot, meals, spoilage or durability" % where)
	if d.recover_chance < 0.0 or d.recover_chance > 1.0:
		problems.append("%s: recover_chance must be 0-1" % where)
	if (d.light_radius > 0.0) != (d.burn_hours > 0.0):
		problems.append("%s: a light source needs both light_radius and burn_hours" % where)


func _check_recipe(r: RecipeDef, problems: PackedStringArray) -> void:
	var where := "recipe %s" % r.id
	if r.display_name == "":
		problems.append("%s: no display name" % where)
	for station_id in r.stations:
		if not workstations.has(station_id):
			problems.append("%s: unknown station '%s'" % [where, station_id])
		elif r.needs_lit_station and workstation(station_id).lit_mode == WorkstationDef.LitMode.NEVER:
			problems.append("%s: needs a lit station but '%s' is never lit" % [where, station_id])
	if not RecipeDef.SITES.has(r.site):
		problems.append("%s: unknown site '%s'" % [where, r.site])
	if r.site in ["field", "ripe_crop"] and not plants.has(r.plant):
		problems.append("%s: unknown plant '%s'" % [where, r.plant])
	if not RecipeDef.EFFECTS.has(r.effect):
		problems.append("%s: unknown effect '%s'" % [where, r.effect])
	if not RecipeDef.RIGHTS.has(r.required_right):
		problems.append("%s: unknown right '%s'" % [where, r.required_right])
	for item_id in r.inputs:
		_check_amount(where, "input", item_id, r.inputs[item_id], problems)
	for item_id in r.outputs:
		_check_amount(where, "output", item_id, r.outputs[item_id], problems)
	if r.outputs.is_empty() and r.effect == "":
		problems.append("%s: makes nothing and has no effect" % where)
	if r.tool != "":
		var t := item(r.tool)
		if t == null:
			problems.append("%s: unknown tool '%s'" % [where, r.tool])
		elif t.max_durability <= 0:
			problems.append("%s: tool '%s' has no durability" % [where, r.tool])
	if r.skill != "" and not skills.has(r.skill):
		problems.append("%s: unknown skill '%s'" % [where, r.skill])
	if r.work_minutes <= 0.0 or r.wait_hours < 0.0 or r.difficulty <= 0.0:
		problems.append("%s: work time and difficulty must be positive" % where)


func _check_amount(where: String, role: String, item_id: String, amount: int, problems: PackedStringArray) -> void:
	if not items.has(item_id):
		problems.append("%s: unknown %s item '%s'" % [where, role, item_id])
	elif amount <= 0:
		problems.append("%s: %s '%s' must be a positive amount" % [where, role, item_id])


func _check_workstation(w: WorkstationDef, problems: PackedStringArray) -> void:
	var where := "workstation %s" % w.id
	if w.display_name == "":
		problems.append("%s: no display name" % where)
	if w.fuel_item != "":
		if not items.has(w.fuel_item):
			problems.append("%s: unknown fuel '%s'" % [where, w.fuel_item])
		if w.fuel_hours_per_unit <= 0.0:
			problems.append("%s: fuel_hours_per_unit must be positive" % where)
	if (w.lit_mode == WorkstationDef.LitMode.NEVER) != (w.light_radius == 0.0):
		problems.append("%s: a lit station needs a light radius, and only a lit one" % where)
	if w.spoil_rate <= 0.0:
		problems.append("%s: spoil_rate must be positive" % where)


func _check_plant(p: PlantDef, problems: PackedStringArray) -> void:
	var where := "plant %s" % p.id
	if p.grow_days <= 0.0:
		problems.append("%s: grow_days must be positive" % where)
	if p.seed_item != "" and not items.has(p.seed_item):
		problems.append("%s: unknown seed '%s'" % [where, p.seed_item])
	if (p.seed_item != "") != (p.seed_per_tile > 0):
		problems.append("%s: seed item and seed per tile go together" % where)
	if not recipes.has(p.harvest_recipe):
		problems.append("%s: unknown harvest recipe '%s'" % [where, p.harvest_recipe])
	for season in p.sow_seasons:
		if season < 0 or season >= SimClock.SEASONS_PER_YEAR:
			problems.append("%s: bad sowing season %d" % [where, season])


func _check_animal(a: AnimalDef, problems: PackedStringArray) -> void:
	var where := "animal %s" % a.id
	if a.hp <= 0 or a.walk_speed <= 0.0:
		problems.append("%s: hp and walk speed must be positive" % where)
	if a.carcass_item != "" and not items.has(a.carcass_item):
		problems.append("%s: unknown carcass '%s'" % [where, a.carcass_item])
	if a.winter_fodder_item != "" and not items.has(a.winter_fodder_item):
		problems.append("%s: unknown fodder '%s'" % [where, a.winter_fodder_item])
	if a.birth_season < -1 or a.birth_season >= SimClock.SEASONS_PER_YEAR:
		problems.append("%s: bad birth season %d" % [where, a.birth_season])


func _load_folder(path: String, kind: Script) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		load_errors.append("missing content folder %s" % path)
		return
	var names := PackedStringArray()
	for file_name in dir.get_files():
		# Exported builds list "x.tres.remap"; the resource still loads by its original name.
		var resource_name := file_name.trim_suffix(".remap")
		if (resource_name.ends_with(".tres") or resource_name.ends_with(".res")) and not names.has(resource_name):
			names.append(resource_name)
	names.sort()
	for resource_name in names:
		var full_path := path.path_join(resource_name)
		var res = load(full_path)
		if res == null or not is_instance_of(res, kind):
			load_errors.append("%s is not a %s" % [full_path, kind.get_global_name()])
			continue
		if str(res.get("id")) != resource_name.get_basename():
			load_errors.append("%s: id '%s' does not match the file name" % [full_path, res.get("id")])
			continue
		add(res)


func _table_for(def: Resource) -> Dictionary:
	if def is ItemDef:
		return items
	if def is RecipeDef:
		return recipes
	if def is WorkstationDef:
		return workstations
	if def is PlantDef:
		return plants
	if def is AnimalDef:
		return animals
	if def is SkillDef:
		return skills
	if def is TraitDef:
		return traits
	if def is BuildingDef:
		return buildings
	push_error("ContentDB: not a content definition: %s" % def)
	return {}


static func _sorted_keys(table: Dictionary) -> Array:
	var keys := table.keys()
	keys.sort()
	return keys


static func _def_state(def: Resource) -> Dictionary:
	var out := {}
	for prop in def.get_property_list():
		var usage: int = prop["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			out[prop["name"]] = def.get(prop["name"])
	return out
