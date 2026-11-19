class_name SimSystem
extends RefCounted
## Base for simulation systems. WorldState calls run() on the schedule the system
## was added with (every N ticks, at an offset), always in registration order.


func get_id() -> StringName:
	return &"unnamed"


func run(_world: WorldState, _tick: int) -> void:
	pass


## State that belongs in the daily hash and the save.
func get_state() -> Dictionary:
	return {}


## Restores what get_state() gave (loading a save).
func set_state(_state: Dictionary) -> void:
	pass
