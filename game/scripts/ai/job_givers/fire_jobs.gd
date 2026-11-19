extends RefCounted
## Fire (GDD §37, §39): anyone on a burning tile, or inside a burning building, gets out at once
## (even from bed); the household of a burning home keeps away from it until it's out, unless
## they're fighting it; adults who hear the alarm form the bucket line; borrowed buckets go back.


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


## The bucket line (GDD §39): an adult who hears the alarm takes a bucket (the household's, unless
## that home is the one burning, or one of the well's) and joins the line from the well nearest
## the fire to it, standing a few tiles further back than the last to join. They stay while the
## line has fire within reach of its head, then join again where it still burns.
class Fight extends JobGiver:
	func kind() -> String:
		return "fight"

	func offer(ctx: AIContext) -> Dictionary:
		var world := ctx.world
		if world.alarms.is_empty() or not FireSystem.fights(world, ctx.pawn):
			return {}
		var alarm := FireSystem.alarm_near(world, ctx.pawn.tile)
		if alarm.is_empty():
			return {}
		var p := ctx.pawn
		var well := FireSystem.line_well(world, p, alarm["tile"])
		if well == null:
			return {}
		var fight := FireSystem.fire_to_fight(world, alarm, well.tile)
		if fight.is_empty():
			return {}
		var head: Vector2i = fight[1]
		var length := Vector2(head).distance_to(Vector2(well.tile))
		if length > FireSystem.LINE_MAX:
			return {}
		var actions: Array = []
		if not ctx.has_tool("bucket"):
			var home_burning := true
			if ctx.has_home() and ctx.home_count("bucket") > 0:
				var home := world.building_at(ctx.household.home_tile)
				home_burning = home != null and FireSystem.building_burning(world, home)
			var home_d := INF if home_burning else Vector2(p.tile).distance_to(Vector2(ctx.household.home_tile))
			if well.pile.count("bucket") > 0 and Vector2(p.tile).distance_to(Vector2(well.tile)) < home_d:
				actions.append(JobScripts.go(well.tile))
				actions.append(JobScripts.take("station:%d" % well.id, "bucket", 1))
			elif home_d < INF:
				actions.append(JobScripts.go(ctx.household.home_tile))
				actions.append(JobScripts.take(home_ref(ctx), "bucket", 1, p.owner_key()))
			else:
				return {}  # no bucket to be had: keep clear
		var slot := 0
		for pawn_id in world.people_ids():
			var other: Pawn = world.people[pawn_id]
			if other != p and other.alive and other.job_kind == "fight":
				slot += 1
		actions.append(JobScripts.go(FireSystem.line_spot(world, head, well.tile, slot)))
		actions.append({"type": "bucket_line", "head": head, "every": FireSystem.line_ticks(length)})
		return job(98.0, "fight:%d" % p.id, actions)


## A bucket borrowed from a well goes back to it once the fire is out.
class ReturnBucket extends JobGiver:
	func kind() -> String:
		return "return_bucket"

	func offer(ctx: AIContext) -> Dictionary:
		if not FireSystem.alarm_near(ctx.world, ctx.pawn.tile).is_empty():
			return {}
		for stack in ctx.pawn.inventory.stacks:
			if stack.item_id == "bucket" and Ownership.kind_of(stack.owner) == "commons":
				var well := ctx.nearest_usable("well")
				if well == null:
					return {}
				var put := JobScripts.drop("station:%d" % well.id, "bucket")
				put["stack"] = stack.id
				return job(55.0, "return_bucket:%d" % ctx.pawn.id, [JobScripts.go(well.tile), put])
		return {}
