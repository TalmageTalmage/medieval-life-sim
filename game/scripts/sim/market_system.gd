class_name MarketSystem
extends SimSystem
## Turns the market over each dawn, just before households plan (see Market.dawn):
## reference prices move, yesterday's orders come down, unpaid deals lapse.

const RUN_HOUR := 5


func get_id() -> StringName:
	return &"market"


func run(world: WorldState, _tick: int) -> void:
	world.market.dawn(world)
