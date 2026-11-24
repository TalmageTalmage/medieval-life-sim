extends TestCase
## Content checks: the data loads, every reference resolves, the numbers match
## the design doc (GDD §28-31), and "everything comes from somewhere".

## Items with no use yet in Phase 1, on purpose (GDD §28).
const NO_USE_YET := ["bone", "linen_strips"]  # hides are tanned since 12a


func _db() -> ContentDB:
	return ContentDB.shared()


func test_content_loads_and_validates() -> void:
	var db := _db()
	assert_eq(db.load_errors.size(), 0, str(db.load_errors))
	var problems := db.validate()
	assert_eq(problems.size(), 0, str(problems))
	assert_eq(db.skills.size(), 19)
	assert_eq(db.items.size(), 50)
	assert_eq(db.recipes.size(), 42)
	assert_eq(db.workstations.size(), 25)
	assert_eq(db.plants.size(), 3)
	assert_eq(db.animals.size(), 2)
	assert_eq(db.traits.size(), 9)
	assert_eq(db.buildings.size(), 8)


func test_shared_copy_and_world_use_it() -> void:
	assert_true(ContentDB.shared() == ContentDB.shared())
	assert_true(WorldState.new(1).content == ContentDB.shared())


func test_content_hash_is_stable() -> void:
	var a := ContentDB.load_from(ContentDB.DATA_ROOT)
	var b := ContentDB.load_from(ContentDB.DATA_ROOT)
	assert_eq(a.content_hash(), b.content_hash())
	assert_eq(a.content_hash().length(), 64)


func test_items_match_the_design() -> void:
	var db := _db()
	var grain := db.item("grain")
	assert_eq(grain.measure, ItemDef.Measure.GRAMS)
	assert_near(grain.base_price_per_unit() * 1000.0, 1.2, 0.0001, "grain is 1.2f per kg")
	assert_eq(grain.bulk_lot, 10000, "a grain lot is 10 kg")
	assert_near(grain.spoil_hours, 32 * 24.0, 0.001)
	assert_near(grain.weight_kg(2500), 2.5, 0.0001)
	assert_eq(grain.format_quantity(12500), "12.5 kg")
	assert_near(db.item("log").weight_kg(3), 120.0, 0.001)
	assert_near(db.item("bread").meals_in(8), 8.0, 0.001)
	assert_near(db.item("venison_smoked").meals_in(1500), 3.0, 0.001, "2 meals per kg")
	assert_eq(db.item("axe").max_durability, 400)
	assert_false(db.item("axe").is_stackable())
	assert_true(db.item("firewood").is_stackable())
	assert_near(db.item("torch").light_radius, 5.0, 0.001)
	assert_near(db.item("coin").base_value_f, 1.0, 0.001, "coin is counted in farthings")


func test_recipes_match_the_design() -> void:
	var db := _db()
	var thresh := db.recipe("thresh")
	assert_eq(thresh.outputs, {"grain": 1150, "straw": 1}, "1.15 kg a sheaf (D43)")
	assert_eq(thresh.tool, "flail")
	var mill := db.recipe("mill_flour")
	assert_eq(mill.inputs["grain"], 1000)
	assert_eq(mill.outputs["flour"], 900)
	var bake := db.recipe("bake_bread")
	assert_eq(bake.inputs, {"dough": 4, "firewood": 2})
	assert_eq(bake.outputs, {"bread": 8})
	assert_near(db.recipe("burn_charcoal").total_hours(), 13.0, 0.001)
	assert_eq(db.recipe("fell_tree").required_right, "cutting_licence")
	assert_eq(db.recipe("gather_deadwood").required_right, "deadwood_gathering")
	assert_eq(db.workstation("hearth").fuel_item, "firewood")


func test_wheat_yields_about_four_and_a_half_to_one() -> void:
	var db := _db()
	var wheat := db.plant("wheat")
	var sheaves_per_tile: int = db.recipe(wheat.harvest_recipe).outputs["wheat_sheaf"]
	var grain_per_sheaf: int = db.recipe("thresh").outputs["grain"]
	var grain_per_tile := sheaves_per_tile * grain_per_sheaf
	assert_near(float(grain_per_tile) / wheat.seed_per_tile, 4.6, 0.001, "15% over 4:1, a margin for a normal year (D43)")
	assert_eq(db.recipe("sow_wheat").inputs["grain"], wheat.seed_per_tile)


func _base_value(db: ContentDB, amounts: Dictionary, times: int = 1) -> float:
	var total := 0.0
	for item_id in amounts:
		total += db.item(item_id).base_price_per_unit() * amounts[item_id] * times
	return total


func _all_priced(db: ContentDB, amounts: Dictionary) -> bool:
	for item_id in amounts:
		if db.item(item_id).base_value_f <= 0.0:
			return false
	return true


## A specialist only works their trade while it pays (GDD §10), so at base
## prices no trade should lose money and the key chains should clearly pay.
func test_trades_pay_at_base_prices() -> void:
	var db := _db()
	for recipe_id in db.recipes:
		var r: RecipeDef = db.recipes[recipe_id]
		if r.outputs.is_empty() or not _all_priced(db, r.inputs) or not _all_priced(db, r.outputs):
			continue
		var margin := _base_value(db, r.outputs) - _base_value(db, r.inputs)
		check(margin >= 0.0, "%s loses %.2ff at base prices" % [recipe_id, -margin])
	# Bread: knead 4 dough, then bake them.
	var knead := db.recipe("knead_dough")
	var bake := db.recipe("bake_bread")
	var bread_cost := _base_value(db, knead.inputs, bake.inputs["dough"]) + _base_value(db, {"firewood": bake.inputs["firewood"]})
	check(_base_value(db, bake.outputs) > bread_cost, "baking bread pays (cost %.2ff)" % bread_cost)
	# Smithing: every forged tool earns at least 4f an hour.
	for recipe_id in ["forge_axe", "forge_sickle", "forge_knives"]:
		var r := db.recipe(recipe_id)
		var per_hour := (_base_value(db, r.outputs) - _base_value(db, r.inputs)) / (r.work_minutes / 60.0)
		check(per_hour >= 4.0, "%s earns %.2ff an hour" % [recipe_id, per_hour])
	# A harvest's straw is worth well under its grain.
	var thresh := db.recipe("thresh")
	check(_base_value(db, {"straw": thresh.outputs["straw"]}) <= 0.5 * _base_value(db, {"grain": thresh.outputs["grain"]}),
		"straw is a by-product, not half the harvest's value")


func test_everything_comes_from_somewhere() -> void:
	var db := _db()
	for item_id in db.items:
		var d: ItemDef = db.items[item_id]
		var made_by := db.recipes_producing(item_id)
		if d.origin == ItemDef.Origin.MADE:
			check(not made_by.is_empty(), "%s is marked MADE but no recipe makes it" % item_id)
		else:
			check(made_by.is_empty(), "%s is not marked MADE but a recipe makes it" % item_id)


func test_every_item_has_a_use() -> void:
	var db := _db()
	var used := {}
	for recipe_id in db.recipes:
		var r: RecipeDef = db.recipes[recipe_id]
		for item_id in r.inputs:
			used[item_id] = true
		if r.tool != "":
			used[r.tool] = true
	for station_id in db.workstations:
		used[db.workstations[station_id].fuel_item] = true
	for animal_id in db.animals:
		used[db.animals[animal_id].winter_fodder_item] = true
	var unused := []
	for item_id in db.items:
		var d: ItemDef = db.items[item_id]
		var useful: bool = used.has(item_id) or d.meals > 0.0 or d.slot != ItemDef.Slot.NONE \
			or d.light_radius > 0.0 or d.category == ItemDef.Category.MONEY or d.category == ItemDef.Category.AMMUNITION
		if not useful:
			unused.append(item_id)
	unused.sort()
	assert_eq(unused, NO_USE_YET, "only the items the design leaves unused for now")


func test_validation_catches_bad_content() -> void:
	var db := ContentDB.new()
	var r := RecipeDef.new()
	r.id = "broken"
	r.display_name = "Broken"
	r.stations = PackedStringArray(["nowhere"])
	r.inputs = {"unobtainium": 1}
	r.tool = "spoon"
	r.skill = "juggling"
	r.work_minutes = 10.0
	db.add(r)
	var dup := RecipeDef.new()
	dup.id = "broken"
	db.add(dup)
	var problems := "\n".join(db.validate())
	for expected in ["unknown station 'nowhere'", "unknown input item 'unobtainium'", "unknown tool 'spoon'",
			"unknown skill 'juggling'", "makes nothing and has no effect"]:
		check(problems.contains(expected), "validation should report: %s\n%s" % [expected, problems])
	assert_eq(db.load_errors.size(), 1, "the duplicate id is reported")
