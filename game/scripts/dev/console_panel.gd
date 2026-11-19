class_name ConsolePanel
extends CanvasLayer
## The dev console's panel at the bottom of the screen (step 8b): ` (the key left of 1) opens
## and closes it, Enter runs a command (DevConsole), Up and Down go through earlier ones, Esc
## closes it. While it's open, typing doesn't reach the game.

signal command_entered(line: String)

const MAX_LINES := 14
const MAX_HISTORY := 100

var _panel: PanelContainer
var _log: RichTextLabel
var _line: LineEdit
var _lines: PackedStringArray = []
var _history: PackedStringArray = []
var _history_at := 0


func _ready() -> void:
	layer = 12
	_panel = PanelContainer.new()
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.anchor_right = 0.62
	_panel.offset_left = 10
	_panel.offset_top = -330
	_panel.offset_bottom = -10
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.03, 0.9)
	style.set_content_margin_all(8)
	style.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.selection_enabled = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	box.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "help for the commands"
	_line.add_theme_font_size_override("font_size", 15)
	_line.text_submitted.connect(_submit)
	_line.gui_input.connect(_input_keys)
	box.add_child(_line)
	_panel.visible = false
	say("Dev console. help lists the commands; ` closes it.")


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_line.grab_focus()
	else:
		_line.release_focus()


## Adds a line to the log (in red if it's a refusal).
func say(text: String, ok: bool = true) -> void:
	if text == "":
		return
	var shown := text.replace("[", "[lb]")
	_lines.append(shown if ok else "[color=#f88]%s[/color]" % shown)
	if _lines.size() > MAX_LINES * 4:
		_lines = _lines.slice(_lines.size() - MAX_LINES * 4)
	_log.text = "\n".join(_lines)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_QUOTELEFT:
		toggle()
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_ESCAPE and is_open():
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open() and not _line.has_focus() and not (key.keycode >= KEY_F1 and key.keycode <= KEY_F12):
		# A click elsewhere (an inspector link) took the keyboard: typing goes back to the console.
		_line.grab_focus()


func _submit(line: String) -> void:
	_line.clear()
	if line.strip_edges() == "":
		return
	if _history.is_empty() or _history[_history.size() - 1] != line:
		_history.append(line)
		if _history.size() > MAX_HISTORY:
			_history.remove_at(0)
	_history_at = _history.size()
	say("> " + line)
	command_entered.emit(line)


func _input_keys(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _history.is_empty():
		return
	if key.physical_keycode == KEY_UP:
		_history_at = maxi(_history_at - 1, 0)
	elif key.physical_keycode == KEY_DOWN:
		_history_at = mini(_history_at + 1, _history.size())
	else:
		return
	_line.text = _history[_history_at] if _history_at < _history.size() else ""
	_line.caret_column = _line.text.length()
	_line.accept_event()
