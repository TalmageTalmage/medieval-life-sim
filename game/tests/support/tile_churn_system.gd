extends SimSystem
## Test-only system: each time it runs, it changes a few random tiles using its
## own random stream, so determinism checks have real state changes to compare.
## Not part of the game.

const CHANGES_PER_RUN := 3

var runs := 0


func get_id() -> StringName:
	return &"tile_churn"


func run(world: WorldState, _tick: int) -> void:
	runs += 1
	var rng := world.rng.stream("tile_churn")
	for i in CHANGES_PER_RUN:
		var tile := Vector2i(rng.randi_range(0, world.map.width_tiles() - 1), rng.randi_range(0, world.map.height_tiles() - 1))
		world.map.set_terrain(tile, rng.randi_range(0, Terrain.COUNT - 1))


func get_state() -> Dictionary:
	return {"runs": runs}


func set_state(state: Dictionary) -> void:
	runs = int(state["runs"])
