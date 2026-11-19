class_name DevHud
extends CanvasLayer
## Dev readout in the top-left corner: clock, speed, camera, the tile under
## the mouse, streaming, the last daily hash and the ledger. F1 hides the key help.

const HELP := "WASD / arrows: pan    mouse wheel: zoom    middle-drag: pan\n" \
	+ "Space: pause    .  step one tick    1-7: speed 1x 2x 5x 10x 25x 50x 100x\n" \
	+ "F1: this help    F2: chunk borders    F3: follow the watched person    F4: the next map overlay    F6: the economy dashboard\n" \
	+ "F5: take a dev snapshot    F9: go back to the snapshot (the autosave is written on quit and every 10 minutes)\n" \
	+ "Left click: inspect what's there (links go further)    Backspace: back    Esc: close the dashboard or the inspector\n" \
	+ "` (left of 1): the console (help lists its commands)"

var _status: Label
var _help_panel: Control
var _legend: RichTextLabel


func _ready() -> void:
	layer = 10
	var box := VBoxContainer.new()
	box.position = Vector2(10, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_status = _add_panel(box)
	_legend = RichTextLabel.new()
	_legend.bbcode_enabled = true
	_legend.fit_content = true
	_legend.custom_minimum_size = Vector2(640, 0)
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend.add_theme_font_size_override("normal_font_size", 14)
	var legend_panel := _add_panel(box).get_parent()
	var placeholder := legend_panel.get_child(0)
	legend_panel.remove_child(placeholder)
	placeholder.queue_free()
	legend_panel.add_child(_legend)
	legend_panel.visible = false
	var help := _add_panel(box)
	help.text = HELP
	_help_panel = help.get_parent()


func set_status(text: String) -> void:
	_status.text = text


## The map overlay's legend (BBCode); empty hides it.
func set_legend(text: String) -> void:
	if _legend.text != text:
		_legend.text = text
	_legend.get_parent().visible = text != ""


func toggle_help() -> void:
	_help_panel.visible = not _help_panel.visible


func _add_panel(parent: Control) -> Label:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.62)
	style.set_content_margin_all(8)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 14)
	panel.add_child(label)
	return label
