class_name IdAllocator
extends RefCounted
## Hands out ids per kind ("pawn", "household", "stack"...), starting at 1.
## Each world has its own, so twin worlds number everything identically.

var _next: Dictionary = {}


func next(kind: String) -> int:
	var n: int = _next.get(kind, 1)
	_next[kind] = n + 1
	return n


func get_state() -> Dictionary:
	return _next.duplicate()


func set_state(state: Dictionary) -> void:
	_next = state.duplicate()
