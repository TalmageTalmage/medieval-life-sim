class_name StationSystem
extends SimSystem
## Stations over time, every 100 ticks (6 in-game minutes): hearths burn their
## fuel (twice as fast in winter, GDD §27; half as fast at night, from 21:00 to
## 05:00, when the fire is banked), and unattended work (the charcoal clamp, the
## smokehouse) finishes, putting its output on the station's pile.

const PERIOD_TICKS := 100
const BANKED_FROM := 21.0
const BANKED_UNTIL := 5.0
const BANKED_RATE := 0.5
## Hours of burning a hearth uses in a day: 16 by day and 8 banked at half rate.
const HEARTH_HOURS_PER_DAY := 24.0 - (24.0 - BANKED_FROM + BANKED_UNTIL) * (1.0 - BANKED_RATE)


func get_id() -> StringName:
	return &"stations"


func run(world: WorldState, tick: int) -> void:
	var hours := PERIOD_TICKS / float(SimClock.TICKS_PER_HOUR)
	var winter := world.clock.season() == SimClock.Season.WINTER
	var hour := world.clock.hour_of_day()
	var banked := hour >= BANKED_FROM or hour < BANKED_UNTIL
	var station_ids := world.stations.keys()
	station_ids.sort()
	for station_id in station_ids:
		var s: Station = world.stations[station_id]
		if s.fuel_hours > 0.0:
			var def := world.content.workstation(s.def_id)
			var rate := def.winter_fuel_multiplier if winter else 1.0
			if banked and s.def_id == "hearth":
				rate *= BANKED_RATE
			s.fuel_hours = maxf(s.fuel_hours - hours * rate, 0.0)
		if not s.batch.is_empty() and tick >= int(s.batch["done_tick"]):
			_finish_batch(world, s)


static func _finish_batch(world: WorldState, s: Station) -> void:
	var r := world.content.recipe(str(s.batch["recipe"]))
	for item_id in r.outputs:
		var quality: int = s.batch["quality"] if world.content.item(item_id).has_quality else ItemStack.NO_QUALITY
		world.create_items(s.pile, item_id, r.outputs[item_id] * int(s.batch.get("loads", 1)), str(s.batch["owner"]),
			"recipe:" + r.id, quality, null, s.tile)
	s.batch = {}
