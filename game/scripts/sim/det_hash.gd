class_name DetHash
extends RefCounted
## Small deterministic integer hashes, for per-tile variety that must not draw
## from a random stream (terrain variants, generation details). Values stay
## within 32 bits so the arithmetic never overflows GDScript's 64-bit ints.

const MASK32 := 0xFFFFFFFF


static func mix32(value: int) -> int:
	var h := value & MASK32
	h ^= h >> 16
	h = (h * 0x45d9f3b) & MASK32
	h ^= h >> 16
	h = (h * 0x45d9f3b) & MASK32
	h ^= h >> 16
	return h


## Folds a 64-bit value to 32 bits.
static func fold64(value: int) -> int:
	return (value ^ (value >> 32)) & MASK32


static func hash3(a: int, b: int, c: int) -> int:
	var h := mix32(fold64(a) ^ 0x9e3779b9)
	h = mix32(h ^ fold64(b))
	h = mix32(h ^ mix32(fold64(c) + 0x7f4a7c15))
	return h


## A value in [0, 1).
static func unit3(a: int, b: int, c: int) -> float:
	return float(hash3(a, b, c)) / 4294967296.0
