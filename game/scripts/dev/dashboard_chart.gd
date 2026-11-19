class_name DashboardChart
extends Control
## A line chart for the economy dashboard (step 8d). One y-axis from 0; at most three series,
## in the first three colours of the validated dark palette (blue, orange, aqua: they pass the
## colour-blindness and contrast checks against this surface); day numbers along the bottom.
## Two or more series get a legend and a value at each line's end; text stays in the ink
## colours, never a series colour. Under the mouse: a crosshair and that day's values.

const SURFACE := Color("#1a1a19")
const SERIES := [Color("#3987e5"), Color("#d95926"), Color("#199e70")]
const INK := Color("#e8e6e1")
const MUTED := Color("#9b9890")
const GRID := Color("#383835")
const FONT_SIZE := 13
const LEFT := 46.0
const RIGHT := 78.0
const BOTTOM := 20.0

var title := ""
## Appended to values ("f" for farthings).
var unit := ""
var days := PackedInt32Array()
## {"name": String, "values": PackedFloat32Array}, one value per day.
var series: Array[Dictionary] = []

var _hover := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(380, 200)
	mouse_exited.connect(func() -> void:
		_hover = -1
		queue_redraw())


func set_data(chart_title: String, chart_days: PackedInt32Array, chart_series: Array[Dictionary], value_unit: String = "") -> void:
	title = chart_title
	days = chart_days
	series = chart_series.slice(0, SERIES.size())
	unit = value_unit
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null or days.is_empty():
		return
	var plot := _plot_rect()
	var t := clampf((motion.position.x - plot.position.x) / maxf(plot.size.x, 1.0), 0.0, 1.0)
	var index := roundi(t * (days.size() - 1))
	if index != _hover:
		_hover = index
		queue_redraw()


func _plot_rect() -> Rect2:
	var top := 30.0 if series.size() < 2 else 56.0
	return Rect2(LEFT, top, size.x - LEFT - RIGHT, size.y - top - BOTTOM)


func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), SURFACE)
	draw_string(font, Vector2(4, 16), title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE + 1, INK)
	if series.size() >= 2:
		var x := 4.0
		for i in series.size():
			draw_line(Vector2(x, 34), Vector2(x + 14, 34), SERIES[i], 2.0)
			var label := str(series[i]["name"])
			draw_string(font, Vector2(x + 18, 38), label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
			x += 30.0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var plot := _plot_rect()
	if days.is_empty():
		draw_string(font, plot.position + Vector2(0, plot.size.y * 0.5), "No days closed yet (a sample is taken each midnight)",
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, MUTED)
		return
	var top_value := 0.0
	for s in series:
		for v in (s["values"] as PackedFloat32Array):
			top_value = maxf(top_value, v)
	top_value = _nice_ceiling(top_value)
	# Recessive grid: zero, half and the top, with their values.
	for f: float in [0.0, 0.5, 1.0]:
		var y := plot.end.y - plot.size.y * f
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), GRID, 1.0)
		draw_string(font, Vector2(0, y + 4), _format(top_value * f), HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 6, FONT_SIZE - 1, MUTED)
	draw_string(font, Vector2(plot.position.x, size.y - 4), "day %d" % (days[0] + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE - 1, MUTED)
	draw_string(font, Vector2(plot.end.x - 80, size.y - 4), "day %d" % (days[days.size() - 1] + 1), HORIZONTAL_ALIGNMENT_RIGHT, 80,
		FONT_SIZE - 1, MUTED)
	var ends: Array[float] = []
	for i in series.size():
		var values: PackedFloat32Array = series[i]["values"]
		var points := PackedVector2Array()
		for j in values.size():
			points.append(_point(plot, j, values[j], top_value))
		if points.size() == 1:
			draw_circle(points[0], 4.0, SERIES[i])
		elif points.size() > 1:
			draw_polyline(points, SERIES[i], 2.0, true)
		if series.size() >= 2 and not points.is_empty():
			# The value at the line's end, nudged clear of the others.
			var y := points[points.size() - 1].y
			for other in ends:
				if absf(other - y) < 14.0:
					y = other + 14.0 * (1.0 if y >= other else -1.0)
			ends.append(y)
			draw_line(Vector2(plot.end.x + 4, y), Vector2(plot.end.x + 12, y), SERIES[i], 2.0)
			draw_string(font, Vector2(plot.end.x + 15, y + 4), _format(values[values.size() - 1]), HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE - 1, INK)
	if _hover >= 0 and _hover < days.size():
		var x := _point(plot, _hover, 0.0, top_value).x
		draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), MUTED, 1.0)
		var lines := PackedStringArray(["day %d" % (days[_hover] + 1)])
		for i in series.size():
			var values: PackedFloat32Array = series[i]["values"]
			if _hover < values.size():
				draw_circle(_point(plot, _hover, values[_hover], top_value), 4.0, SERIES[i])
				lines.append("%s %s" % [series[i]["name"], _format(values[_hover])])
		var box := Vector2(0, 6 + 16 * lines.size())
		for line in lines:
			box.x = maxf(box.x, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 12)
		var at := Vector2(x + 8 if x + 8 + box.x < size.x else x - 8 - box.x, plot.position.y)
		draw_rect(Rect2(at, box), Color(0.05, 0.05, 0.05, 0.92))
		for k in lines.size():
			draw_string(font, at + Vector2(6, 16 + 16 * k), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)


func _point(plot: Rect2, index: int, value: float, top_value: float) -> Vector2:
	var t := 0.0 if days.size() <= 1 else float(index) / (days.size() - 1)
	return Vector2(plot.position.x + plot.size.x * t, plot.end.y - plot.size.y * (value / maxf(top_value, 0.000001)))


func _format(value: float) -> String:
	if absf(value) >= 100.0:
		return "%d%s" % [roundi(value), unit]
	if absf(value) >= 10.0:
		return "%.1f%s" % [value, unit]
	return "%.2f%s" % [value, unit]


## 1, 2 or 5 times a power of ten, at or above the value (so the axis reads cleanly).
static func _nice_ceiling(value: float) -> float:
	if value <= 0.0:
		return 1.0
	var power := pow(10.0, floorf(log(value) / log(10.0)))
	for step in [1.0, 2.0, 5.0, 10.0]:
		if value <= step * power:
			return step * power
	return 10.0 * power
