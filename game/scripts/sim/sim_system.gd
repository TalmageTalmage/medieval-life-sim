class_name SimSystem
extends RefCounted
## Base for simulation systems. WorldState calls run() on the schedule the system
## was added with (every N ticks, at an offset), always in registration order.


func get_id() -> StringName:
	return &"unnamed"


func run(_world: WorldState, _tick: int) -> void:
	pass


## State that belongs in the daily hash (and, from step 7, the save).
func get_state() -> Dictionary:
	return {}
