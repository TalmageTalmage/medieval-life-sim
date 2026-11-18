class_name SkillSystem
extends SimSystem
## Skill levels and their slow decay (GDD §7). Levels run 0-20.
##   Total XP to reach level n: 100 x n^1.5
##   XP per use: base_xp x difficulty x (0.7 + 0.06 x primary attribute)
##   Decay: 1% of XP per day after 3 idle days, never below 50% of the peak level.
## Runs daily, at midnight.

const MAX_LEVEL := 20
const IDLE_DAYS_BEFORE_DECAY := 3
const DECAY_PER_DAY := 0.01
const DECAY_FLOOR := 0.5


static func xp_for_level(level: int) -> float:
	return 100.0 * pow(float(level), 1.5)


static func level_for_xp(xp: float) -> int:
	var level := 0
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1) - 0.000001:
		level += 1
	return level


static func xp_per_use(base_xp: float, difficulty: float, attribute_value: int) -> float:
	return base_xp * difficulty * (0.7 + 0.06 * attribute_value)


func get_id() -> StringName:
	return &"skills"


func run(world: WorldState, _tick: int) -> void:
	var today := world.clock.day_index()
	for pawn_id in world.people_ids():
		var pawn: Pawn = world.people[pawn_id]
		if pawn.alive:
			decay(pawn, today)


static func decay(pawn: Pawn, today: int) -> void:
	for skill_id in pawn.skills:
		var entry: Dictionary = pawn.skills[skill_id]
		if today - int(entry["last_used"]) <= IDLE_DAYS_BEFORE_DECAY:
			continue
		var floor_xp := xp_for_level(floori(int(entry["peak"]) * DECAY_FLOOR))
		entry["xp"] = maxf(float(entry["xp"]) * (1.0 - DECAY_PER_DAY), minf(floor_xp, float(entry["xp"])))
