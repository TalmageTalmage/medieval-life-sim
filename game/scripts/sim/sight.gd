class_name Sight
extends RefCounted
## Who can see what (GDD §4, §37).
##
##   Range: someone sees a spot up to (8 + Perception) x the light there tiles away,
##     and never less than 2. A person carrying a lit torch is seen from twice as far.
##   Only the living and awake see.
##   Walls block sight: someone indoors is seen only by those in the same building, and
##     outdoors a building between two people hides them from each other.
##   Distances are straight lines between tile centres.
##
## Witnesses: whoever sees a crime as it happens is recorded with it
## (WorldState.record_crime). Reports to the reeve or the steward come in Phase 1c.

const BASE_RANGE := 8.0
const MIN_RANGE := 2.0
const TORCH_FACTOR := 2.0


## How far away someone with this Perception sees a spot with this light, in tiles.
static func range_for(perception: int, light: float, torch: bool) -> float:
	var r := maxf((BASE_RANGE + perception) * light, MIN_RANGE)
	return r * TORCH_FACTOR if torch else r


## Whether `observer` sees the spot `tile`, lit `light`, where someone stands (with a lit
## torch or not).
static func sees(world: WorldState, observer: Pawn, tile: Vector2i, light: float, torch: bool) -> bool:
	if not observer.alive or observer.asleep:
		return false
	var r := range_for(observer.attribute(Attributes.Id.PERCEPTION), light, torch)
	if Vector2(observer.tile).distance_to(Vector2(tile)) > r:
		return false
	return clear_line(world, observer.tile, tile)


## Whether `observer` sees `target` now.
static func sees_pawn(world: WorldState, observer: Pawn, target: Pawn) -> bool:
	if observer == target:
		return false
	var tick := world.clock.tick
	return sees(world, observer, target.tile, Light.at(world, target.tile, tick), target.has_lit_torch(tick))


## Everyone who sees `actor` at `tile` now, by id (the actor left out).
static func witnesses(world: WorldState, actor: Pawn, tile: Vector2i) -> Array[int]:
	var tick := world.clock.tick
	var light := Light.at(world, tile, tick)
	var torch := actor != null and actor.has_lit_torch(tick)
	var out: Array[int] = []
	for pawn_id in world.people_ids():
		if actor != null and pawn_id == actor.id:
			continue
		if sees(world, world.people[pawn_id], tile, light, torch):
			out.append(pawn_id)
	return out


## Whether nothing blocks the straight line from tile a to tile b: both in the same
## building, or both outdoors with no building on the tiles between.
static func clear_line(world: WorldState, a: Vector2i, b: Vector2i) -> bool:
	var space := world.space_at(a)
	if world.space_at(b) != space:
		return false
	if space != 0:
		return true
	var d := b - a
	var steps := maxi(absi(d.x), absi(d.y))
	for i in range(1, steps):
		var f := float(i) / steps
		if world.space_at(Vector2i(roundi(a.x + d.x * f), roundi(a.y + d.y * f))) != 0:
			return false
	return true
