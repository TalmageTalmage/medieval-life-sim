class_name DevInput
extends RefCounted
## Registers the dev input actions in code (physical keys, so they work on any
## keyboard layout). Number keys 1-7 for sim speed are read directly by main.gd.


static func register() -> void:
	_add(&"cam_left", [KEY_A, KEY_LEFT])
	_add(&"cam_right", [KEY_D, KEY_RIGHT])
	_add(&"cam_up", [KEY_W, KEY_UP])
	_add(&"cam_down", [KEY_S, KEY_DOWN])
	_add(&"sim_pause", [KEY_SPACE])
	_add(&"sim_step", [KEY_PERIOD])
	_add(&"toggle_help", [KEY_F1])
	_add(&"toggle_chunk_borders", [KEY_F2])
	_add(&"overlay_next", [KEY_F4])
	_add(&"dashboard", [KEY_F6])
	_add(&"snapshot_take", [KEY_F5])
	_add(&"snapshot_back", [KEY_F9])
	_add(&"inspector_close", [KEY_ESCAPE])
	_add(&"inspector_back", [KEY_BACKSPACE])


static func _add(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
