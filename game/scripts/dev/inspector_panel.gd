class_name InspectorPanel
extends CanvasLayer
## The inspector's panel on the right of the screen (step 8a). Clicking a tile inspects the
## most specific thing on it (a person before their house); the header lists everything
## else on that tile. Links go to whatever is mentioned, Backspace goes back and Esc closes.
## The text is rebuilt 4 times a second while the panel is open, so it follows the world.

signal follow_requested(pawn_id: int)

const REFRESH_SECONDS := 0.25
const WIDTH := 560
const MAX_BACK := 50

var world: WorldState
## What's being inspected ("" when the panel is shut).
var ref := ""

var _back: PackedStringArray = []
var _on_tile: PackedStringArray = []
var _panel: PanelContainer
var _header: RichTextLabel
var _body: RichTextLabel
var _since := 0.0
var _shown_ref := ""


func _ready() -> void:
	layer = 11
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -WIDTH - 10
	_panel.offset_right = -10
	_panel.offset_top = 10
	_panel.offset_bottom = -10
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.04, 0.86)
	style.set_content_margin_all(10)
	style.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_header = _rich(true)
	box.add_child(_header)
	box.add_child(HSeparator.new())
	_body = _rich(false)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_panel.visible = false


func setup(target: WorldState) -> void:
	world = target


func is_open() -> bool:
	return ref != ""


## Inspects what's on a tile (nothing there but the tile itself still opens the tile).
func inspect_tile(tile: Vector2i) -> void:
	var found := Inspector.targets_at(world, tile)
	if found.is_empty():
		return
	_on_tile = found
	open(found[0])


func open(target: String) -> void:
	if ref != "" and target != ref:
		_back.append(ref)
		if _back.size() > MAX_BACK:
			_back.remove_at(0)
	ref = target
	_panel.visible = true
	refresh()


func back() -> void:
	if _back.is_empty():
		return
	ref = _back[_back.size() - 1]
	_back.remove_at(_back.size() - 1)
	refresh()


func close() -> void:
	ref = ""
	_back.clear()
	_on_tile.clear()
	_panel.visible = false


## The tiles of what's being inspected, for the map marker (an empty rect when shut).
func selected_area() -> Rect2i:
	return Inspector.area_of(world, ref) if is_open() else Rect2i()


func _process(delta: float) -> void:
	if not is_open():
		return
	_since += delta
	if _since >= REFRESH_SECONDS:
		refresh()


func refresh() -> void:
	_since = 0.0
	if not is_open():
		return
	if not _on_tile.has(ref):
		_on_tile.clear()  # followed a link off the clicked tile: its list no longer applies
	var head := "[b]Inspector[/b]   %s" % Inspector.esc(Inspector.title(world, ref))
	head += "      [url=back]back[/url]" if not _back.is_empty() else ""
	head += "   [url=close]close[/url]"
	if _on_tile.size() > 1:
		var others := PackedStringArray()
		for other in _on_tile:
			others.append(("[b]%s[/b]" if other == ref else "%s") % Inspector.link(world, other))
		head += "\nOn that tile: " + ", ".join(others)
	_header.text = head
	var text := Inspector.inspect(world, ref)
	if text == _body.text and ref == _shown_ref:
		return
	var scroll := _body.get_v_scroll_bar().value if ref == _shown_ref else 0.0
	_body.text = text
	_shown_ref = ref
	_restore_scroll.call_deferred(scroll)


func _restore_scroll(value: float) -> void:
	_body.get_v_scroll_bar().value = value


func _on_meta(meta: Variant) -> void:
	var target := str(meta)
	if target == "back":
		back()
	elif target == "close":
		close()
	elif target.begins_with("follow:"):
		follow_requested.emit(target.substr(7).to_int())
	else:
		open(target)


func _rich(fit: bool) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = fit
	label.scroll_active = not fit
	label.selection_enabled = true
	label.add_theme_font_size_override("normal_font_size", 14)
	label.add_theme_font_size_override("bold_font_size", 14)
	label.add_theme_color_override("default_color", Color(0.92, 0.92, 0.9))
	label.meta_underlined = true
	label.meta_clicked.connect(_on_meta)
	return label
