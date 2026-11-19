class_name Hunting
extends RefCounted
## Hunting with a bow (GDD §30, §31, §36, C2). NPCs and the player shoot by the same rules;
## the hunt action that uses them is in JobSystem.
##
##   Drawing: 1.2 real seconds x (1 - 0.025 x Archery).
##   Hit chance: 50% + 3% x Archery, -2% per tile beyond 10, x0.5 when the light at the
##     target is below 0.3, and -15% against a moving target (5% to 95%).
##   Damage: 22 x (0.7 + 0.03 x Archery) x (0.8 + 0.04 x Strength), the C2 skill and
##     strength factors; a vital hit (20% + 2% x Archery of hits) does x1.5. Full damage to
##     20 tiles, falling to half at the bow's 40-tile reach. A deer has 50 HP.
##   Arrows: half of those shot break or are lost; the rest can be picked up again, on the
##     ground by the deer for a miss, or with the carcass for a hit.
##   Every shot startles the deer, hit or not, and it runs (FaunaSystem.flee).
##   The kill: a carcass on the ground where it fell. It is the hunter's household's with
##     the lord's hunting licence; without it, the deer stays the lord's and it's poaching,
##     recorded with whoever saw it.
## NPCs close in to SHOT_RANGE (inside it the hit chance is whole) and shoot at a deer
## that isn't running.

const SHOT_RANGE := 10.0
const MAX_RANGE := 40.0
const FULL_DAMAGE_RANGE := 20.0
const DARK_BELOW := 0.3
const BASE_DAMAGE := 22.0
const DRAW_SECONDS := 1.2
const ARROW_LOST_CHANCE := 0.5
const RIGHT := "hunting_licence"
const FOREST := "lords_forest"
## Skill gained: Archery for each shot, Hunting for each hour of a hunt that ends in a kill.
const ARCHERY_XP_PER_SHOT := 2.0
const HUNTING_XP_PER_HOUR := 10.0


static func hit_chance(archery: int, distance: float, light: float, moving: bool) -> float:
	var chance := 0.5 + 0.03 * archery - 0.02 * maxf(distance - SHOT_RANGE, 0.0)
	if light < DARK_BELOW:
		chance *= 0.5
	if moving:
		chance -= 0.15
	return clampf(chance, 0.05, 0.95)


static func vital_chance(archery: int) -> float:
	return 0.2 + 0.02 * archery


static func damage(archery: int, strength: int, distance: float, vital: bool) -> float:
	var dmg := BASE_DAMAGE * (0.7 + 0.03 * archery) * (0.8 + 0.04 * strength)
	if distance > FULL_DAMAGE_RANGE:
		dmg *= 1.0 - 0.5 * clampf((distance - FULL_DAMAGE_RANGE) / (MAX_RANGE - FULL_DAMAGE_RANGE), 0.0, 1.0)
	return dmg * (1.5 if vital else 1.0)


## Ticks to draw the bow (a tick is 0.1 real seconds).
static func draw_ticks(archery: int) -> int:
	return maxi(roundi(DRAW_SECONDS * (1.0 - 0.025 * archery) / SimClock.TICK_REAL_SECONDS), 1)


## An arrow the pawn carries and may shoot (their own or their household's), or null.
static func arrow(world: WorldState, p: Pawn) -> ItemStack:
	for stack in p.inventory.stacks:
		if stack.item_id == "arrow" and world.ownership.belongs_to(p, stack.owner):
			return stack
	return null


## Looses one arrow at an animal. Returns {"chance", "hit", "vital", "damage", "killed",
## "tile" (where it fell, if killed)}, or {} with no arrow to shoot.
static func shoot(world: WorldState, p: Pawn, a: Animal, tick: int) -> Dictionary:
	var shaft := arrow(world, p)
	if shaft == null:
		return {}
	var archery := p.skill_level("archery")
	var distance := Vector2(p.tile).distance_to(Vector2(a.tile))
	var chance := hit_chance(archery, distance, Light.at(world, a.tile, tick), a.is_moving())
	var rng := world.rng.stream("hunt")
	var hit := distance <= MAX_RANGE and rng.randf() < chance
	var vital := hit and rng.randf() < vital_chance(archery)
	var dmg := damage(archery, p.attribute(Attributes.Id.STRENGTH), distance, vital) if hit else 0.0
	if rng.randf() < ARROW_LOST_CHANCE:
		world.destroy_items(p.inventory, shaft, 1, "lost:arrow")
	else:
		world.move_items(p.inventory, a.inventory if hit else world.ground_at(a.tile, true), "arrow", 1, shaft.owner)
	p.forget_missing_equipment()
	var day := world.clock.day_index()
	p.gain_skill_xp(world.content.skill("archery"), ARCHERY_XP_PER_SHOT, 1.0, day, p.trait_multiplier(world.content, "xp_mult"))
	var out := {"chance": chance, "hit": hit, "vital": vital, "damage": dmg, "killed": false}
	a.hp -= dmg
	if a.hp <= 0.0:
		out["killed"] = true
		out["tile"] = kill(world, p, a)
	else:
		FaunaSystem.flee(world, a, p.tile, tick)
	return out


## The animal dies where it stands: its carcass, and the arrows in it, lie there. Returns the tile.
static func kill(world: WorldState, p: Pawn, a: Animal) -> Vector2i:
	var tile := a.tile
	var verdict := world.ownership.check_right(world, p, RIGHT, FOREST, world.clock.day_index())
	var owner := p.owner_key()
	if not verdict["allowed"]:
		owner = world.ownership.owner_of(FOREST)  # the lord's still: poached
		world.record_crime(p, str(verdict["crime"]), FOREST)
	var g := world.ground_at(tile, true)
	world.create_items(g, world.content.animal(a.def_id).carcass_item, 1, owner, "hunted")
	for stack in a.inventory.stacks.duplicate():
		a.inventory.remove_stack(stack)
		g.add(stack)
	world.remove_animal(a)
	world.record_event({"type": "kill", "animal": a.def_id, "pawn": p.id, "tile": tile, "poached": not verdict["allowed"]})
	return tile
