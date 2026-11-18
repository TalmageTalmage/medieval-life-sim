extends TestCase
## The ownership core: owners, rights, licences and commons (GDD §9.5, §12, §37).

const Village := preload("res://tests/support/village.gd")
const LORD := "faction:barony_of_hale"


func test_owner_keys() -> void:
	assert_eq(Ownership.person(12), "person:12")
	assert_eq(Ownership.household(3), "household:3")
	assert_eq(Ownership.faction("barony_of_hale"), LORD)
	assert_eq(Ownership.kind_of("commons:hamlet"), "commons")
	assert_eq(Ownership.id_of("commons:hamlet"), "hamlet")
	assert_eq(Ownership.kind_of(Ownership.NOBODY), "nobody")


func test_taking_things() -> void:
	var w := Village.build()
	var alice := Village.pawn(w, 1)
	var take := func(owner: String) -> Dictionary:
		return w.ownership.check_take(w, alice, ItemStack.new(1, "grain", 1000, owner), 0)
	assert_true(take.call(Ownership.household(1))["allowed"], "her household's")
	assert_true(take.call(Ownership.person(1))["allowed"], "her own")
	assert_true(take.call(Ownership.NOBODY)["allowed"], "unowned")
	assert_true(take.call(Ownership.DISPUTED)["allowed"], "disputed: a claim, not theft")
	assert_true(take.call(Ownership.commons("hamlet"))["allowed"], "her settlement's commons")
	var neighbors: Dictionary = take.call(Ownership.household(2))
	assert_false(neighbors["allowed"])
	assert_eq(neighbors["crime"], "theft")
	assert_eq(take.call(Ownership.commons("hale_market"))["crime"], "theft", "another settlement's commons")
	assert_eq(take.call(LORD)["crime"], "theft")


func test_the_reeve_is_entrusted_with_the_lords_goods() -> void:
	var w := Village.build()
	var dena := Village.pawn(w, 5)
	var lords_grain := ItemStack.new(1, "grain", 20000, LORD)
	var g := w.ownership.grant(Ownership.RightKind.ENTRUSTED, Ownership.RIGHT_HANDLE, Ownership.goods_of(LORD),
		Ownership.person(dena.id), LORD, 0)
	assert_true(w.ownership.check_take(w, dena, lords_grain, 3)["allowed"])
	assert_false(w.ownership.check_take(w, Village.pawn(w, 1), lords_grain, 3)["allowed"], "only her")
	w.ownership.revoke(g)
	assert_false(w.ownership.check_take(w, dena, lords_grain, 3)["allowed"])


func test_felling_needs_the_cutting_licence() -> void:
	var w := Village.build()
	var fell := w.content.recipe("fell_tree")
	w.ownership.set_owner("lords_forest", LORD)
	var dena := Village.pawn(w, 5)
	var alice := Village.pawn(w, 1)
	var unlicensed := w.ownership.check_recipe(w, dena, fell, "lords_forest", 0)
	assert_false(unlicensed["allowed"])
	assert_eq(unlicensed["crime"], "timber_theft")
	# A licence for the woodward's household, for this year only (GDD §25).
	w.ownership.grant(Ownership.RightKind.LICENSED, "cutting_licence", "lords_forest", Ownership.household(2), LORD, 0, 15)
	assert_true(w.ownership.check_recipe(w, dena, fell, "lords_forest", 0)["allowed"])
	assert_false(w.ownership.check_recipe(w, alice, fell, "lords_forest", 0)["allowed"], "not her household's licence")
	assert_eq(w.ownership.check_recipe(w, dena, fell, "lords_forest", 16)["crime"], "timber_theft", "expired")
	assert_eq(w.ownership.check_recipe(w, dena, w.content.recipe("split_firewood"), "", 16)["allowed"], true, "no right needed")


func test_residents_may_gather_deadwood() -> void:
	var w := Village.build()
	var gather := w.content.recipe("gather_deadwood")
	w.ownership.set_owner("lords_forest", LORD)
	w.ownership.grant(Ownership.RightKind.COMMUNAL, "deadwood_gathering", "lords_forest", Ownership.members("barony_of_hale"), LORD, 0)
	assert_true(w.ownership.check_recipe(w, Village.pawn(w, 1), gather, "lords_forest", 0)["allowed"])
	assert_true(w.ownership.check_recipe(w, Village.pawn(w, 6), gather, "lords_forest", 0)["allowed"], "townsfolk too")
	assert_eq(w.ownership.check_recipe(w, Village.pawn(w, 7), gather, "lords_forest", 0)["crime"], "theft", "not a stranger")


func test_using_the_lords_oven_and_the_commons() -> void:
	var w := Village.build()
	w.ownership.set_owner("hamlet_oven", LORD)
	w.ownership.set_owner("hamlet_well", Ownership.commons("hamlet"))
	w.ownership.grant(Ownership.RightKind.RENTED, Ownership.RIGHT_USE, "hamlet_oven", Ownership.household(2), LORD, 0)
	assert_true(w.ownership.check_use(w, Village.pawn(w, 5), "hamlet_oven", 0)["allowed"], "the tenant")
	var other := w.ownership.check_use(w, Village.pawn(w, 1), "hamlet_oven", 0)
	assert_false(other["allowed"])
	assert_eq(other["crime"], "", "not allowed, but not a crime either")
	assert_true(w.ownership.check_use(w, Village.pawn(w, 1), "hamlet_well", 0)["allowed"], "hamlet commons")
	assert_false(w.ownership.check_use(w, Village.pawn(w, 6), "hamlet_well", 0)["allowed"], "a townswoman")
	assert_true(w.ownership.check_use(w, Village.pawn(w, 6), "no_record", 0)["allowed"], "unowned")


func test_claims_are_recorded() -> void:
	var w := Village.build()
	w.ownership.add_claim("field_strip_7", Ownership.household(1), Ownership.ClaimBasis.POSSESSION, 0.5, 2)
	assert_eq(w.ownership.owner_of("field_strip_7"), Ownership.NOBODY)
	assert_eq(w.ownership.records["field_strip_7"]["claims"].size(), 1)
