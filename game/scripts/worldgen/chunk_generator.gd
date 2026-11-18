class_name ChunkGenerator
extends RefCounted
## Generates one chunk's ground from the world plan. Safe on any thread: it
## only reads the plan and creates its own noise object.

const MEADOW_NOISE_FREQUENCY := 0.035


static func generate(plan: WorldPlan, coords: Vector2i) -> PackedByteArray:
	var size := WorldMap.CHUNK_SIZE
	var out := PackedByteArray()
	out.resize(size * size)
	var noise := FastNoiseLite.new()
	noise.seed = plan.noise_seed
	noise.frequency = MEADOW_NOISE_FREQUENCY
	var ox := coords.x * size
	var oy := coords.y * size
	for ly in size:
		for lx in size:
			out[ly * size + lx] = plan.terrain_at(ox + lx, oy + ly, noise)
	return out
