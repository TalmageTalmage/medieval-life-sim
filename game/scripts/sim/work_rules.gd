class_name WorkRules
extends RefCounted
## How skill affects work (GDD §30 "Quality", §7). Phase 1 numbers, tunable.
##   Time:    recipe time x (1.2 - 0.02 x skill): 20% slower at skill 0, 20% faster at 20,
##            divided by the worker's speed factor (tired 0.9, exhausted 0.75).
##   Quality: center (0.15 + 0.035 x skill) + roll x spread (0.35 - 0.01 x skill),
##            roll in -1..+1 peaked at 0. Poor < 0.2 <= Plain < 0.55 <= Good < 0.75 <= Fine < 0.9 <= Masterwork.
##            Skill 5 makes mostly Plain, 10 Plain to Good, 15 mostly Good, 20 Fine to Masterwork.
##   XP:      10 per hour of work, times the recipe's difficulty and the primary attribute factor.
##            Skill 10 takes about 2 years of full-time work, skill 20 about 6.
##   Dark:    work begun where the light is below 0.3 takes 1.5x as long and comes out a little
##            worse (quality value -0.05). A torch in hand or a fire nearby adds light (Light).

const XP_PER_HOUR := 10.0
const DARK_BELOW := 0.3
const DARK_WORK_MULT := 1.5
const DARK_QUALITY_PENALTY := 0.05
const UNSKILLED_LEVEL := 10  # recipes with no skill run at normal speed
const QUALITY_BANDS := [0.2, 0.55, 0.75, 0.9]


static func time_multiplier(skill_level: int) -> float:
	return 1.2 - 0.02 * skill_level


static func work_ticks(recipe: RecipeDef, skill_level: int, speed_factor: float) -> int:
	var minutes := recipe.work_minutes * time_multiplier(skill_level) / maxf(speed_factor, 0.1)
	return maxi(1, roundi(minutes * 60.0 / SimClock.GAME_SECONDS_PER_TICK))


static func quality_value(skill_level: int, roll: float) -> float:
	return (0.15 + 0.035 * skill_level) + roll * (0.35 - 0.01 * skill_level)


static func quality_tier(value: float) -> int:
	var tier := 0
	for band in QUALITY_BANDS:
		if value >= band:
			tier += 1
	return tier


## A roll in -1..+1, most often near 0 (the sum of two uniform draws).
static func roll(rng: RandomNumberGenerator) -> float:
	return rng.randf() + rng.randf() - 1.0


static func xp_for(recipe: RecipeDef) -> float:
	return XP_PER_HOUR * recipe.work_minutes / 60.0
