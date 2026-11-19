class_name NeedsSystem
extends SimSystem
## Hunger, Rest and health (GDD §32), updated every 100 ticks (6 in-game minutes).
##   Hunger: -4 an hour; a meal gives +50. Below 30 hungry, below 10 starving.
##   Rest: -5 an hour awake, +12.5 an hour asleep. Below 25 tired, below 10
##         exhausted; at 0 the person collapses asleep.
##   Health (Phase 1: one pool of 100): -1 an hour while starving, -2 an hour at
##         zero Hunger (death in about 2 days); +2 an hour asleep while fed.
## Eating and choosing to sleep are actions (step 4); this system only drains and restores.

const PERIOD_TICKS := 100
const MAX := 100.0
const HUNGER_PER_HOUR := 4.0
const MEAL := 50.0
const REST_PER_HOUR_AWAKE := 5.0
const REST_PER_HOUR_ASLEEP := 12.5
const HUNGRY := 30.0
const STARVING := 10.0
const TIRED := 25.0
const EXHAUSTED := 10.0
const STARVING_DAMAGE_PER_HOUR := 1.0
const EMPTY_DAMAGE_PER_HOUR := 2.0
const HEAL_PER_HOUR := 2.0


func get_id() -> StringName:
	return &"needs"


func run(world: WorldState, _tick: int) -> void:
	var hours := PERIOD_TICKS / float(SimClock.TICKS_PER_HOUR)
	for pawn_id in world.people_ids():
		var pawn: Pawn = world.people[pawn_id]
		if pawn.alive:
			var awake := not pawn.asleep
			update(pawn, hours, pawn.trait_multiplier(world.content, "hunger_mult"))
			if awake and pawn.asleep:
				FireSystem.drop_torch(world, pawn)  # collapsed, torch and all
			if pawn.health <= 0.0:
				world.kill(pawn, "starvation")


static func update(pawn: Pawn, hours: float, hunger_mult: float = 1.0) -> void:
	pawn.hunger = maxf(pawn.hunger - HUNGER_PER_HOUR * hunger_mult * hours, 0.0)
	if pawn.asleep:
		pawn.rest = minf(pawn.rest + REST_PER_HOUR_ASLEEP * hours, MAX)
	else:
		pawn.rest = maxf(pawn.rest - REST_PER_HOUR_AWAKE * hours, 0.0)
		if pawn.rest <= 0.0:
			pawn.asleep = true  # collapse
	if pawn.hunger <= 0.0:
		pawn.health -= EMPTY_DAMAGE_PER_HOUR * hours
	elif pawn.hunger < STARVING:
		pawn.health -= STARVING_DAMAGE_PER_HOUR * hours
	elif pawn.asleep and pawn.hunger >= HUNGRY:
		pawn.health = minf(pawn.health + HEAL_PER_HOUR * hours, MAX)
	pawn.health = maxf(pawn.health, 0.0)
