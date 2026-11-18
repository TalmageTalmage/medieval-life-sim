extends TestCase
## Pawns: skills, traits, carrying, equipment, age (GDD §7-8).

const Village := preload("res://tests/support/village.gd")


func test_skill_levels_follow_the_xp_curve() -> void:
	assert_near(SkillSystem.xp_for_level(1), 100.0, 0.001)
	assert_near(SkillSystem.xp_for_level(4), 800.0, 0.001)
	assert_eq(SkillSystem.level_for_xp(99.9), 0)
	assert_eq(SkillSystem.level_for_xp(100.0), 1)
	assert_eq(SkillSystem.level_for_xp(799.0), 3)
	assert_eq(SkillSystem.level_for_xp(800.0), 4)
	assert_eq(SkillSystem.level_for_xp(1.0e9), SkillSystem.MAX_LEVEL)


func test_xp_per_use_depends_on_the_primary_attribute() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	var archery := w.content.skill("archery")  # Dexterity
	assert_eq(archery.primary_attribute, Attributes.Id.DEXTERITY)
	p.gain_skill_xp(archery, 10.0, 1.0, 0)
	assert_near(p.skill_xp("archery"), 10.0, 0.0001, "Dex 5: x1.0")
	p.attributes[Attributes.Id.DEXTERITY] = 10
	p.gain_skill_xp(archery, 10.0, 2.0, 0)
	assert_near(p.skill_xp("archery"), 10.0 + 26.0, 0.0001, "Dex 10 and difficulty 2: x2.6")
	for i in 40:
		p.gain_skill_xp(archery, 10.0, 1.0, 0)  # 36 + 40 x 13 = 556 XP; level 3 needs 520
	assert_eq(p.skill_level("archery"), 3)
	assert_eq(int(p.skills["archery"]["peak"]), 3)


func test_skills_decay_after_three_idle_days_but_not_below_half_the_peak() -> void:
	var p := Pawn.new()
	p.set_skill_level("farming", 10, 0)
	var start := p.skill_xp("farming")
	SkillSystem.decay(p, 3)
	assert_near(p.skill_xp("farming"), start, 0.0001, "3 idle days: no decay yet")
	SkillSystem.decay(p, 4)
	assert_near(p.skill_xp("farming"), start * 0.99, 0.0001, "then 1% a day")
	for day in range(5, 400):
		SkillSystem.decay(p, day)
	assert_eq(p.skill_level("farming"), 5, "never below half the peak level")


func test_carry_capacity_and_packs() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	assert_near(p.carry_capacity_kg(w.content), 40.0, 0.001, "25 + 3 x Strength 5")
	p.attributes[Attributes.Id.STRENGTH] = 8
	assert_near(p.carry_capacity_kg(w.content), 49.0, 0.001)
	var pack := w.create_items(p.inventory, "pack", 1, Ownership.person(p.id), "test")[0]
	assert_true(p.equip(pack, w.content))
	assert_near(p.carry_capacity_kg(w.content), 64.0, 0.001, "a pack adds 15 kg")
	assert_true(p.can_carry(w.content, "log", 1))
	w.create_items(p.inventory, "firewood", 10, Ownership.person(p.id), "test")
	assert_false(p.can_carry(w.content, "log", 1), "10 firewood (50 kg) + a pack, no room for a 40 kg log")


func test_equipment_slots() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 2)
	var me := Ownership.person(p.id)
	var bow := w.create_items(p.inventory, "hunting_bow", 1, me, "test")[0]
	var axe := w.create_items(p.inventory, "axe", 1, me, "test")[0]
	var bucket := w.create_items(p.inventory, "bucket", 1, me, "test")[0]
	var tunic := w.create_items(p.inventory, "tunic", 1, me, "test")[0]
	assert_true(p.equip(bow, w.content))
	assert_true(p.equipped(Pawn.SLOT_MAIN_HAND) == bow and p.equipped(Pawn.SLOT_OFF_HAND) == bow, "a bow takes both hands")
	assert_true(p.equip(axe, w.content))
	assert_true(p.equipped(Pawn.SLOT_MAIN_HAND) == axe)
	assert_true(p.equipped(Pawn.SLOT_OFF_HAND) == null, "taking the axe puts the bow away entirely")
	assert_true(p.equip(bucket, w.content))
	assert_true(p.equipped(Pawn.SLOT_OFF_HAND) == bucket)
	var before := p.carried_kg(w.content)
	assert_true(p.equip(tunic, w.content))
	assert_near(p.carried_kg(w.content), before - 0.8, 0.0001, "worn clothes don't count as carried")
	assert_false(p.equip(w.create_items(p.inventory, "log", 1, me, "test")[0], w.content), "a log has no slot")
	p.inventory.remove_stack(axe)
	p.forget_missing_equipment()
	assert_true(p.equipped(Pawn.SLOT_MAIN_HAND) == null)


func test_traits_multiply() -> void:
	var w := Village.build()
	var p := Village.pawn(w, 1)
	assert_near(p.trait_multiplier(w.content, "ask_price_mult"), 1.0, 0.0001)
	p.traits.append("greedy")
	assert_true(p.has_trait("greedy"))
	assert_near(p.trait_multiplier(w.content, "ask_price_mult"), 1.15, 0.0001)
	assert_near(p.trait_multiplier(w.content, "savings_mult"), 2.0, 0.0001)


func test_age_and_names() -> void:
	var w := Village.build()
	var cole := Village.pawn(w, 3)
	assert_eq(cole.full_name(), "Cole Tiller")
	assert_eq(cole.age_years(0), 14)
	assert_eq(cole.age_years(SimClock.DAYS_PER_YEAR * 2 - 1), 15)
	assert_eq(cole.faction_id, Village.BARONY, "joins the household's faction")
	assert_eq(Village.pawn(w, 7).household_id, 0)


func test_reputation_tiers() -> void:
	var p := Pawn.new()
	assert_eq(Reputation.tier(Reputation.value(p, "x")), "Neutral")
	for case in [[-100, "Hated"], [-75, "Hated"], [-74, "Hostile"], [-40, "Hostile"], [-39, "Distrusted"], [-10, "Distrusted"],
			[-9, "Neutral"], [9, "Neutral"], [10, "Respected"], [39, "Respected"], [40, "Honored"], [74, "Honored"], [75, "Sworn"]]:
		assert_eq(Reputation.tier(case[0]), case[1], "rep %d" % case[0])
	assert_eq(Reputation.change(p, "x", -150), -100, "clamped")
	assert_eq(Reputation.change(p, "x", 100), 0)
	assert_false(p.faction_rep.has("x"), "zero is not stored")
