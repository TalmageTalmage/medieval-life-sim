extends SimSystem
## Test-only system that records the ticks it ran on.

var ticks := PackedInt64Array()


func get_id() -> StringName:
	return &"counting"


func run(_world: WorldState, tick: int) -> void:
	ticks.append(tick)
