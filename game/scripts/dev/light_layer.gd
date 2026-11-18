class_name LightLayer
extends Node2D
## Firelight on the map: every tile a hearth, oven, forge or torch lights glows by the light
## it adds over the sky's (Light), so the night view shows exactly what the simulation sees,
## walls and shadows included. By day the sky's light is already full and nothing glows.
## It is drawn additively on its own canvas layer, above the sky's darkening (CanvasModulate),
## which would otherwise dim it too.

const GLOW := Color(1.0, 0.6, 0.25)
const STRENGTH := 0.6

var world: WorldState
var origin: FloatingOrigin
var camera: FreeCamera
## Tile -> light the sources add there (before the cap of 1), for the tick in _tick.
var _added: Dictionary = {}
var _tick := -1
var _area := Rect2i()


func setup(target: WorldState, floating_origin: FloatingOrigin, cam: FreeCamera) -> void:
	world = target
	origin = floating_origin
	camera = cam
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(_delta: float) -> void:
	if world == null:
		return
	var area := _view_tiles()
	if world.clock.tick != _tick or not _area.encloses(area):
		_tick = world.clock.tick
		_area = area.grow(8)
		_added = Light.added_map(world, Light.sources(world, _tick), _area)
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var w := FloatingOrigin.HALF_TILE_W
	var h := FloatingOrigin.HALF_TILE_H
	for tile: Vector2i in _added:
		var sky := Light.sky_at(world, tile, _tick)
		var glow := minf(float(_added[tile]), 1.0 - sky)
		if glow <= 0.0:
			continue
		var p := origin.tile_to_render(Vector2(tile))
		var c := GLOW * (glow * STRENGTH)
		c.a = 1.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, 0), p + Vector2(0, h), p + Vector2(-w, 0)]), c)


## The tiles the camera sees (a box around the view's diamond in tile space).
func _view_tiles() -> Rect2i:
	var view := camera.view_rect()
	var corners := [view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector2 in corners:
		var t := origin.render_to_tile(c)
		lo = Vector2(minf(lo.x, t.x), minf(lo.y, t.y))
		hi = Vector2(maxf(hi.x, t.x), maxf(hi.y, t.y))
	return Rect2i(Vector2i(floori(lo.x) - 1, floori(lo.y) - 1), Vector2i(ceili(hi.x - lo.x) + 3, ceili(hi.y - lo.y) + 3))
