class_name SimRunner
extends RefCounted
## Turns real time into fixed simulation ticks (0.1 real s each at 1x).
## The world's state at a given tick never depends on frame timing: the runner
## only decides how many ticks to run this frame.

## Dev speeds (GDD §3: dev builds have 1-100x). Keys 1-7 pick them in the game.
const SPEEDS := [1.0, 2.0, 5.0, 10.0, 25.0, 50.0, 100.0]
## If a frame would need more ticks than this, the backlog is dropped instead of
## letting the game fall further and further behind.
const MAX_TICKS_PER_FRAME := 500

var world: WorldState
var paused := false
var speed_index := 0
var last_frame_ticks := 0
var last_frame_usec := 0
var _accumulator := 0.0


func _init(target: WorldState) -> void:
	world = target


func speed() -> float:
	return float(SPEEDS[speed_index])


func set_speed_index(index: int) -> void:
	speed_index = clampi(index, 0, SPEEDS.size() - 1)


func advance(real_delta: float) -> void:
	last_frame_ticks = 0
	last_frame_usec = 0
	if paused:
		return
	_accumulator += real_delta * speed()
	var due := int(_accumulator / SimClock.TICK_REAL_SECONDS)
	if due > MAX_TICKS_PER_FRAME:
		due = MAX_TICKS_PER_FRAME
		_accumulator = 0.0
	else:
		_accumulator -= due * SimClock.TICK_REAL_SECONDS
	var started := Time.get_ticks_usec()
	world.run_ticks(due)
	last_frame_usec = Time.get_ticks_usec() - started
	last_frame_ticks = due


func step_once() -> void:
	world.step()
