class_name RngStreams
extends RefCounted
## One seeded random number generator per named stream (usually one per system),
## so a system drawing more or fewer numbers never changes another system's results.
## The same world seed and stream name always give the same sequence.

var world_seed: int
var _streams: Dictionary = {}  # String -> RandomNumberGenerator


func _init(seed_value: int) -> void:
	world_seed = seed_value


func stream(stream_name: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = _streams.get(stream_name)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = derive_seed(world_seed, stream_name)
		_streams[stream_name] = rng
	return rng


## A stable 64-bit seed from a world seed and a name (SHA-256, so it is the same on every platform).
static func derive_seed(seed_value: int, stream_name: String) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var buf := PackedByteArray()
	buf.resize(8)
	buf.encode_s64(0, seed_value)
	ctx.update(buf)
	ctx.update(stream_name.to_utf8_buffer())
	return ctx.finish().decode_s64(0)


## Stream name -> generator state. Seeds are derived, so only the states need saving.
func get_state() -> Dictionary:
	var out := {}
	for stream_name in _streams:
		var rng: RandomNumberGenerator = _streams[stream_name]
		out[stream_name] = rng.state
	return out


func set_state(state: Dictionary) -> void:
	_streams.clear()
	for stream_name in state:
		var rng := stream(stream_name)
		rng.state = int(state[stream_name])
