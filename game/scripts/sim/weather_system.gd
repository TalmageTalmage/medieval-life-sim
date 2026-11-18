class_name WeatherSystem
extends SimSystem
## Draws each day's weather (see Weather) from the "weather" random stream: at
## midnight, and when the world is made. Runs hourly so that a world whose clock was
## moved on still gets the right day's weather within the hour.


func get_id() -> StringName:
	return &"weather"


func run(world: WorldState, _tick: int) -> void:
	update(world)


static func update(world: WorldState) -> void:
	var day := world.clock.day_index()
	if world.weather.day != day:
		world.weather.draw_day(day, world.rng.stream("weather"))
