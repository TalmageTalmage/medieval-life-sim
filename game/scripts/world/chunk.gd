class_name Chunk
extends RefCounted
## One 32 x 32 block of tiles. `base` is exactly what the generator produced
## from the seed and never changes; `overrides` records every tile that now
## differs from it. Only overrides go into the hash and the save, so an
## untouched chunk costs nothing to store.

var coords: Vector2i
var base: PackedByteArray
var terrain: PackedByteArray
## Local tile index -> terrain id, for tiles that differ from base.
var overrides: Dictionary = {}


func _init(chunk_coords: Vector2i, generated: PackedByteArray) -> void:
	coords = chunk_coords
	base = generated
	terrain = generated.duplicate()


func set_local(index: int, value: int) -> void:
	terrain[index] = value
	if base[index] == value:
		overrides.erase(index)
	else:
		overrides[index] = value
