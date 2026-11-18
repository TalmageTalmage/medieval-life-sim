class_name StateHash
extends RefCounted
## SHA-256 of nested simulation state, for the daily determinism check.
## Every value is tagged with its type, and dictionaries are hashed in sorted-key
## order, so insertion order never matters but 1, 1.0 and "1" all differ.

const _T_NIL := 0
const _T_BOOL := 1
const _T_INT := 2
const _T_FLOAT := 3
const _T_STRING := 4
const _T_VECTOR2I := 5
const _T_VECTOR2 := 6
const _T_RECT2I := 7
const _T_BYTES := 8
const _T_INTS := 9
const _T_FLOATS := 10
const _T_STRINGS := 11
const _T_ARRAY := 12
const _T_DICT := 13
const _T_OTHER := 255


static func hex(value: Variant) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	_feed(ctx, value)
	return ctx.finish().hex_encode()


## The first 12 hex digits, for display.
static func short(hex_string: String) -> String:
	return hex_string.substr(0, 12)


static func _feed(ctx: HashingContext, value: Variant) -> void:
	match typeof(value):
		TYPE_NIL:
			_tag(ctx, _T_NIL)
		TYPE_BOOL:
			_tag(ctx, _T_BOOL)
			_tag(ctx, 1 if value else 0)
		TYPE_INT:
			_tag(ctx, _T_INT)
			_int(ctx, value)
		TYPE_FLOAT:
			_tag(ctx, _T_FLOAT)
			_float(ctx, value)
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			_tag(ctx, _T_STRING)
			_bytes(ctx, String(value).to_utf8_buffer())
		TYPE_VECTOR2I:
			var v: Vector2i = value
			_tag(ctx, _T_VECTOR2I)
			_int(ctx, v.x)
			_int(ctx, v.y)
		TYPE_VECTOR2:
			var v: Vector2 = value
			_tag(ctx, _T_VECTOR2)
			_float(ctx, v.x)
			_float(ctx, v.y)
		TYPE_RECT2I:
			var r: Rect2i = value
			_tag(ctx, _T_RECT2I)
			_int(ctx, r.position.x)
			_int(ctx, r.position.y)
			_int(ctx, r.size.x)
			_int(ctx, r.size.y)
		TYPE_PACKED_BYTE_ARRAY:
			_tag(ctx, _T_BYTES)
			_bytes(ctx, value)
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			_tag(ctx, _T_INTS)
			_int(ctx, value.size())
			for item in value:
				_int(ctx, item)
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			_tag(ctx, _T_FLOATS)
			_int(ctx, value.size())
			for item in value:
				_float(ctx, item)
		TYPE_PACKED_STRING_ARRAY:
			_tag(ctx, _T_STRINGS)
			_int(ctx, value.size())
			for item in value:
				_bytes(ctx, String(item).to_utf8_buffer())
		TYPE_ARRAY:
			_tag(ctx, _T_ARRAY)
			_int(ctx, value.size())
			for item in value:
				_feed(ctx, item)
		TYPE_DICTIONARY:
			var d: Dictionary = value
			_tag(ctx, _T_DICT)
			_int(ctx, d.size())
			var pairs := []
			for key in d:
				pairs.append([_sort_key(key), key])
			pairs.sort_custom(func(a, b): return a[0] < b[0])
			for pair in pairs:
				_feed(ctx, pair[1])
				_feed(ctx, d[pair[1]])
		_:
			_tag(ctx, _T_OTHER)
			_bytes(ctx, var_to_bytes(value))


static func _sort_key(key: Variant) -> String:
	return "%d:%s" % [typeof(key), var_to_str(key)]


static func _tag(ctx: HashingContext, tag: int) -> void:
	ctx.update(PackedByteArray([tag]))


static func _int(ctx: HashingContext, value: int) -> void:
	var buf := PackedByteArray()
	buf.resize(8)
	buf.encode_s64(0, value)
	ctx.update(buf)


static func _float(ctx: HashingContext, value: float) -> void:
	var buf := PackedByteArray()
	buf.resize(8)
	buf.encode_double(0, value)
	ctx.update(buf)


## Length-prefixed, so ["ab", "c"] and ["a", "bc"] hash differently.
static func _bytes(ctx: HashingContext, data: PackedByteArray) -> void:
	_int(ctx, data.size())
	if not data.is_empty():
		ctx.update(data)
