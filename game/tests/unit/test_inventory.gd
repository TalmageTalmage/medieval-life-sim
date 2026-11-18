extends TestCase
## Inventories and item stacks (GDD §8, §12).

const Village := preload("res://tests/support/village.gd")


func test_stacks_merge_only_with_the_same_owner_and_quality() -> void:
	var inv := Inventory.new()
	inv.add(ItemStack.new(1, "grain", 1000, "household:1"))
	inv.add(ItemStack.new(2, "grain", 500, "household:1"))
	inv.add(ItemStack.new(3, "grain", 700, "household:2"))
	inv.add(ItemStack.new(4, "bread", 2, "household:1", ItemStack.Quality.GOOD))
	inv.add(ItemStack.new(5, "bread", 3, "household:1", ItemStack.Quality.PLAIN))
	assert_eq(inv.stacks.size(), 4)
	assert_eq(inv.count("grain"), 2200)
	assert_eq(inv.count("grain", "household:1"), 1500)
	assert_eq(inv.count("bread"), 5)


func test_take_splits_with_a_new_id_and_respects_owner() -> void:
	var ids := IdAllocator.new()
	var inv := Inventory.new()
	inv.add(ItemStack.new(ids.next("stack"), "grain", 1000, "household:2"))
	inv.add(ItemStack.new(ids.next("stack"), "grain", 1000, "household:1"))
	var taken := inv.take("grain", 1500, ids, "household:1")
	assert_eq(taken.size(), 1)
	assert_eq(taken[0].quantity, 1000, "only household 1's grain")
	assert_eq(inv.count("grain"), 1000)
	var part := inv.take("grain", 250, ids)
	assert_eq(part[0].quantity, 250)
	assert_eq(part[0].id, 3, "split part gets a new id")
	assert_eq(inv.count("grain"), 750)


func test_spoilage_averages_when_merging() -> void:
	var a := ItemStack.new(1, "venison_raw", 3000, "x")
	a.spoilage = 0.5
	var b := ItemStack.new(2, "venison_raw", 1000, "x")
	b.spoilage = 0.42
	var inv := Inventory.new()
	inv.add(a)
	inv.add(b)
	assert_eq(inv.stacks.size(), 1, "within a tenth of their life: one batch")
	assert_near(a.spoilage, 0.48, 0.0001)
	var c := ItemStack.new(3, "venison_raw", 1000, "x")
	inv.add(c)
	assert_eq(inv.stacks.size(), 2, "a fresh batch stays apart")


func test_weight_and_capacity() -> void:
	var db := ContentDB.shared()
	var inv := Inventory.new()
	inv.capacity_kg = 50.0
	inv.add(ItemStack.new(1, "grain", 12500, "x"))
	inv.add(ItemStack.new(2, "firewood", 3, "x"))
	assert_near(inv.weight_kg(db), 27.5, 0.0001)
	assert_true(inv.can_fit(db, "plank", 3))
	assert_false(inv.can_fit(db, "plank", 4))


func test_tools_are_separate_stacks_with_durability() -> void:
	var w := Village.build()
	var h: Household = w.households[2]
	var axes := w.create_items(h.stores, "axe", 3, h.owner_key(), "test")
	assert_eq(axes.size(), 3)
	assert_eq(h.stores.stacks.size(), 3)
	assert_eq(axes[0].durability, 400)
	assert_eq(axes[0].max_durability, 400)
	assert_ne(axes[0].id, axes[1].id)
