class_name DashboardPanel
extends CanvasLayer
## The economy dashboard (step 8d): F6, or the console's `dashboard`. One settlement at a
## time: four charts over the days sampled so far (board prices of the staples, the living,
## the households' coin, and food in store in days), and a table of its goods (stock, what
## it made, used and lost this week, prices), its households' coin and its dead. Numbers from
## EconomyStats; the table refreshes once a second while open.

const REFRESH_SECONDS := 1.0

var world: WorldState
var settlement := "hamlet"

var _panel: PanelContainer
var _header: RichTextLabel
var _charts: Array[DashboardChart] = []
var _table: RichTextLabel
var _since := 0.0
var _charted_day := -2
var _charted_settlement := ""


func _ready() -> void:
	layer = 13
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 16
	_panel.offset_top = 16
	_panel.offset_right = -16
	_panel.offset_bottom = -16
	var style := StyleBoxFlat.new()
	style.bg_color = DashboardChart.SURFACE
	style.border_color = DashboardChart.GRID
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	style.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	_header = _rich()
	_header.fit_content = true
	_header.scroll_active = false
	box.add_child(_header)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_stretch_ratio = 1.15
	row.add_child(grid)
	for i in 4:
		var chart := DashboardChart.new()
		chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(chart)
		_charts.append(chart)
	_table = _rich()
	_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_table)
	_panel.visible = false


func setup(target: WorldState) -> void:
	world = target


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		refresh(true)


func show_settlement(which: String) -> void:
	settlement = which
	_panel.visible = true
	refresh(true)


func _process(delta: float) -> void:
	if not is_open():
		return
	_since += delta
	if _since >= REFRESH_SECONDS:
		refresh(false)


func refresh(force: bool) -> void:
	_since = 0.0
	var links := PackedStringArray()
	for s in Inspector.settlements(world):
		var label := Inspector.title(world, "settlement:" + s)
		links.append("[b]%s[/b]" % label if s == settlement else "[url=%s]%s[/url]" % [s, label])
	var sampled := world.economy_history.size()
	_header.text = "[font_size=18][b]Economy[/b][/font_size]   %s      [url=close]close[/url] (F6)\n[color=#9b9890]%s %s. One sample a night: %d day%s so far. Hover over a chart for a day's values.[/color]" % [
		"   ".join(links), world.clock.date_string(), world.clock.time_string(), sampled, "" if sampled == 1 else "s"]
	# Charts again after each new sample (by its day: the history stops growing at 120 days).
	var last_day := int(world.economy_history[sampled - 1]["day"]) if sampled > 0 else -1
	if force or last_day != _charted_day or settlement != _charted_settlement:
		_chart()
	_table.text = EconomyStats.report(world, settlement)


func _chart() -> void:
	_charted_day = int(world.economy_history[world.economy_history.size() - 1]["day"]) if not world.economy_history.is_empty() else -1
	_charted_settlement = settlement
	var days := EconomyStats.days(world)
	var prices: Array[Dictionary] = []
	for item_id in EconomyStats.STAPLES:
		prices.append({"name": world.content.item(item_id).display_name.to_lower(),
			"values": EconomyStats.price_series(world, settlement, item_id)})
	_charts[0].set_data("Board prices (per kg or piece)", days, prices, "f")
	_charts[1].set_data("People living", days, _one("living", EconomyStats.series(world, settlement, "alive")))
	_charts[2].set_data("Coin held by its households", days, _one("coin", EconomyStats.series(world, settlement, "coin")), "f")
	_charts[3].set_data("Food in store, in days at 2 meals a day", days, _one("days", EconomyStats.series(world, settlement, "food_days")))


static func _one(label: String, values: PackedFloat32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"name": label, "values": values}]
	return out


func _on_meta(meta: Variant) -> void:
	var target := str(meta)
	if target == "close":
		toggle()
	else:
		show_settlement(target)


func _rich() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.selection_enabled = true
	label.add_theme_font_size_override("normal_font_size", 14)
	label.add_theme_font_size_override("bold_font_size", 14)
	label.add_theme_color_override("default_color", DashboardChart.INK)
	label.meta_underlined = true
	label.meta_clicked.connect(_on_meta)
	return label
