extends RefCounted
## Keeping clear of fire (GDD §39), until the alarm and bucket lines come (6e2): anyone on
## or beside a burning tile, or inside a burning building, gets out at once (even from their
## bed), and the household of a burning home keeps away from it until it's out.


class Escape extends JobGiver:
	const WAIT_TICKS := 50

	func kind() -> String:
		return "escape"

	func offer(ctx: AIContext) -> Dictionary:
		if not FireSystem.in_danger(ctx.world, ctx.pawn):
			return {}
		var to := FireSystem.safe_spot(ctx.world, ctx.pawn.tile)
		if to.x < 0:
			return {}
		return job(200.0, "escape:%d" % ctx.pawn.id, [JobScripts.go(to), {"type": "wait", "ticks": WAIT_TICKS}])


class KeepAway extends JobGiver:
	const WAIT_TICKS := 300

	func kind() -> String:
		return "keep_away"

	func offer(ctx: AIContext) -> Dictionary:
		if not ctx.has_home() or ctx.world.fires.is_empty():
			return {}
		var home := ctx.world.building_at(ctx.household.home_tile)
		if home == null or not FireSystem.building_burning(ctx.world, home):
			return {}
		var to := FireSystem.safe_spot(ctx.world, ctx.household.home_tile)
		if to.x < 0:
			return {}
		return job(95.0, "keep_away:%d" % ctx.pawn.id, [JobScripts.go(to), {"type": "wait", "ticks": WAIT_TICKS}])
