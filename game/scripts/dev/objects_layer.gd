class_name ObjectsLayer
extends Node2D
## Placeholder drawing of everything on the map that isn't ground: buildings
## (floor, walls and doorway, cut away so you can see inside), trees, deadwood,
## crops, stations, goods lying around, deer, and people at true scale (a tile is
## 1.5 m; a person 0.5 m across and 1.7 m tall). Only what's in view is drawn.
## Painted sprites replace this in Phase 9.

const STATION_COLORS := {
	"hearth": Color("d9822b"), "bed": Color("8c6d46"), "table": Color("a68a5b"), "oven": Color("c4572d"),
	"quern": Color("9a9a9a"), "forge": Color("e04a1f"), "well": Color("4f8fbf"), "barn": Color("8a5a2b"),
	"threshing_floor": Color("c9b26b"), "market_cross": Color("e0d6b8"), "market_square": Color("e0d6b8"),
	"sawpit": Color("7a5a3a"), "workbench": Color("9c7a52"), "chopping_block": Color("6e4f30"),
	"charcoal_clamp": Color("3a3a3a"), "smokehouse": Color("6b6b6b"), "butchering_block": Color("9e3b3b"),
}
const STATION_LABELS := {
	"hearth": "H", "bed": "b", "table": "t", "oven": "Ov", "quern": "Q", "forge": "F", "well": "W", "barn": "Barn",
	"threshing_floor": "Th", "market_cross": "+", "market_square": "Sq", "sawpit": "Sp", "workbench": "Wb",
	"chopping_block": "Cb", "charcoal_clamp": "Cc", "smokehouse": "Sm", "butchering_block": "Bu",
}
const FLOOR_COLORS := {"timber": Color("7d6447"), "stone": Color("8a857b")}
const WALL_COLORS := {"timber": Color("5e4127"), "stone": Color("9d9a92")}
## Back walls are drawn standing up; front walls as a low line so you can see in.
const WALL_HEIGHT := 46.0
## Pixels per metre for upright things (people): about 55.
const PERSON_HEIGHT := 92.0
const PERSON_WIDTH := 26.0

var world: WorldState
var origin: FloatingOrigin
var camera: Camera2D
var font: Font


func setup(target: WorldState, floating_origin: FloatingOrigin, cam: Camera2D) -> void:
	world = target
	origin = floating_origin
	camera = cam
	font = ThemeDB.fallback_font
	z_index = 50


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var view := Rect2(camera.position - get_viewport_rect().size * 0.5 / camera.zoom, get_viewport_rect().size / camera.zoom).grow(300.0)
	var detail := camera.zoom.x > 0.12
	for tile in world.crops:
		var p := origin.tile_to_render(Vector2(tile))
		if view.has_point(p):
			_diamond(p, 0.6, Color("d8c25a") if world.is_ripe(world.crops[tile]) else Color("7fb04a"))
	for building_id in world.buildings:
		_draw_building(world.buildings[building_id], view, detail)
	if detail:
		for household_id in world.households:
			var hh: Household = world.households[household_id]
			var hp := origin.tile_to_render(Vector2(hh.home_tile))
			if hh.home_tile.x >= 0 and view.has_point(hp):
				draw_rect(Rect2(hp + Vector2(-14, -16), Vector2(28, 16)), Color("6e4a22"))
				draw_rect(Rect2(hp + Vector2(-14, -20), Vector2(28, 6)), Color("8f6532"))
	for station_id in world.stations:
		var s: Station = world.stations[station_id]
		var p := origin.tile_to_render(Vector2(s.tile))
		if not view.has_point(p):
			continue
		var color: Color = STATION_COLORS.get(s.def_id, Color.WHITE)
		if s.def_id == "hearth" and s.fuel_hours <= 0.0:
			color = color.darkened(0.6)
		_diamond(p, 0.42, color)
		if detail and font != null:
			draw_string(font, p + Vector2(-20, 8), STATION_LABELS.get(s.def_id, "?"), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Color(0, 0, 0, 0.85))
	for tile in world.trees:
		var p := origin.tile_to_render(Vector2(tile))
		if view.has_point(p):
			draw_rect(Rect2(p + Vector2(-6, -40), Vector2(12, 40)), Color("4a3320"))
			draw_circle(p + Vector2(0, -92), 54.0, Color("2f5a28"))
			draw_circle(p + Vector2(-16, -106), 30.0, Color("3d7033"))
	if detail:
		for tile in world.deadwood:
			var p := origin.tile_to_render(Vector2(tile))
			if view.has_point(p):
				draw_line(p + Vector2(-16, -4), p + Vector2(16, 4), Color("7a5634"), 5.0)
				draw_line(p + Vector2(-12, 6), p + Vector2(14, -6), Color("6a4a2c"), 5.0)
		for tile in world.ground:
			var p := origin.tile_to_render(Vector2(tile))
			if view.has_point(p):
				draw_circle(p, 9.0, Color("c8b89a"))
	for cart_id in world.carts:
		_draw_cart(world.carts[cart_id], view)
	for tile: Vector2i in world.fires:
		var p := origin.tile_to_render(Vector2(tile))
		if view.has_point(p):
			var heat := float(world.fires[tile]["intensity"])
			_diamond(p, 0.9, Color(0.35, 0.1, 0.0, 0.6))
			draw_circle(p + Vector2(0, -18 - 22 * heat), 14.0 + 20.0 * heat, Color(1.0, 0.45, 0.05, 0.85))
			draw_circle(p + Vector2(0, -14 - 14 * heat), 8.0 + 10.0 * heat, Color(1.0, 0.85, 0.3, 0.9))
	if detail:
		for tile: Vector2i in world.burnt:
			var p := origin.tile_to_render(Vector2(tile))
			if view.has_point(p) and not world.fires.has(tile):
				_diamond(p, 0.8, Color(0.08, 0.06, 0.05, 0.55))
		for tile: Vector2i in world.dropped_torches:
			var p := origin.tile_to_render(Vector2(tile))
			if view.has_point(p):
				draw_line(p + Vector2(-10, 2), p + Vector2(10, -2), Color("6a4a2c"), 4.0)
				draw_circle(p + Vector2(12, -4), 6.0, Color("ffb347"))
	for a in world.animal_list():
		_draw_animal(a, view, detail)
	for pawn_id in world.people_ids():
		_draw_person(world.people[pawn_id], view, detail)


## The mule cart: a box on two wheels with the mule ahead, about a tile and a half long.
func _draw_cart(cart: Cart, view: Rect2) -> void:
	var tile_pos := Vector2(cart.tile)
	if cart.move_progress > 0.0:
		tile_pos = tile_pos.lerp(Vector2(cart.move_next), cart.move_progress)
	var p := origin.tile_to_render(tile_pos)
	if not view.has_point(p):
		return
	draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 70.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(p + Vector2(-60, -54), Vector2(84, 34)), Color("7a5530"))
	draw_rect(Rect2(p + Vector2(-60, -60), Vector2(84, 8)), Color("9a7044"))
	draw_circle(p + Vector2(-40, -14), 16.0, Color("3d2a18"))
	draw_circle(p + Vector2(4, -14), 16.0, Color("3d2a18"))
	draw_rect(Rect2(p + Vector2(30, -62), Vector2(40, 30)), Color("6b5a48"))  # the mule
	draw_rect(Rect2(p + Vector2(62, -78), Vector2(16, 22)), Color("6b5a48"))
	if font != null:
		draw_string(font, p + Vector2(-80, -70), "Cart", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color("fff3d6"))


func _draw_building(b: Building, view: Rect2, detail: bool) -> void:
	var def := world.content.building(b.def_id)
	var x0 := b.rect.position.x - 0.5
	var y0 := b.rect.position.y - 0.5
	var x1 := b.rect.end.x - 0.5
	var y1 := b.rect.end.y - 0.5
	var corners := PackedVector2Array([
		origin.tile_to_render(Vector2(x0, y0)), origin.tile_to_render(Vector2(x1, y0)),
		origin.tile_to_render(Vector2(x1, y1)), origin.tile_to_render(Vector2(x0, y1))])
	var bounds := Rect2(corners[3].x, corners[0].y, corners[1].x - corners[3].x, corners[2].y - corners[0].y)
	if not view.intersects(bounds):
		return
	draw_colored_polygon(corners, FLOOR_COLORS.get(def.wall_material, Color.GRAY).darkened(0.6 if b.burned else 0.0))
	var wall: Color = WALL_COLORS.get(def.wall_material, Color.DIM_GRAY)
	if b.burned:
		wall = wall.darkened(0.7)
	# Back walls (north and west edges) stand up; front walls (south and east) are low lines.
	for x in range(b.rect.position.x, b.rect.end.x):
		if not (b.door_side == "north" and x == b.door_inside.x):
			_wall(Vector2(x - 0.5, y0), Vector2(x + 0.5, y0), wall, true)
		if not (b.door_side == "south" and x == b.door_inside.x):
			_wall(Vector2(x - 0.5, y1), Vector2(x + 0.5, y1), wall, false)
	for y in range(b.rect.position.y, b.rect.end.y):
		if not (b.door_side == "west" and y == b.door_inside.y):
			_wall(Vector2(x0, y - 0.5), Vector2(x0, y + 0.5), wall, true)
		if not (b.door_side == "east" and y == b.door_inside.y):
			_wall(Vector2(x1, y - 0.5), Vector2(x1, y + 0.5), wall, false)
	if detail and font != null:
		var label := def.display_name
		var hh: Household = world.households.get(b.household_id)
		if hh != null and hh.home_rect == b.rect:
			label = hh.name
		draw_string(font, corners[0] + Vector2(-120, -WALL_HEIGHT - 10), label, HORIZONTAL_ALIGNMENT_CENTER, 240, 24, Color("fff3d6"))


func _wall(a_tile: Vector2, b_tile: Vector2, color: Color, standing: bool) -> void:
	var a := origin.tile_to_render(a_tile)
	var b := origin.tile_to_render(b_tile)
	if standing:
		var up := Vector2(0, -WALL_HEIGHT)
		draw_colored_polygon(PackedVector2Array([a, b, b + up, a + up]), color)
		draw_line(a + up, b + up, color.lightened(0.25), 3.0)
	else:
		draw_line(a, b, color, 6.0)


func _draw_person(pawn: Pawn, view: Rect2, detail: bool) -> void:
	var tile_pos := Vector2(pawn.tile)
	if pawn.move_progress > 0.0:
		tile_pos = tile_pos.lerp(Vector2(pawn.move_next), pawn.move_progress)
	var p := origin.tile_to_render(tile_pos)
	if not view.has_point(p):
		return
	var body := Color("c9a46a") if pawn.alive else Color("555555")
	var head := Color("f0d0a8") if pawn.alive else Color("777777")
	draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if pawn.asleep or not pawn.alive:
		draw_rect(Rect2(p + Vector2(-PERSON_HEIGHT * 0.4, -16), Vector2(PERSON_HEIGHT * 0.65, 18)), body.darkened(0.3))
		draw_circle(p + Vector2(PERSON_HEIGHT * 0.32, -8), 10.0, head.darkened(0.3))
	else:
		var top := PERSON_HEIGHT - 22.0
		draw_rect(Rect2(p + Vector2(-PERSON_WIDTH * 0.5, -top), Vector2(PERSON_WIDTH, top)), body)
		draw_circle(p + Vector2(0, -top - 11.0), 11.0, head)
		if pawn.has_lit_torch(world.clock.tick):  # held up in the off hand
			var hand := p + Vector2(PERSON_WIDTH * 0.5 + 6.0, -top * 0.55)
			draw_line(hand, hand + Vector2(4, -34), Color("6a4a2c"), 4.0)
			draw_circle(hand + Vector2(5, -42), 9.0, Color("ffb347"))
			draw_circle(hand + Vector2(5, -44), 5.0, Color("fff1c1"))
	if detail and font != null:
		draw_string(font, p + Vector2(-60, -PERSON_HEIGHT - 12), pawn.given_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 20, Color.WHITE)


## A deer: a brown body on four legs with a pale rump, about 1.5 m long, head up; running,
## it's stretched out. A wounded one is darker.
func _draw_animal(a: Animal, view: Rect2, detail: bool) -> void:
	var tile_pos := Vector2(a.tile)
	if a.move_progress > 0.0:
		tile_pos = tile_pos.lerp(Vector2(a.move_next), a.move_progress)
	var p := origin.tile_to_render(tile_pos)
	if not view.has_point(p):
		return
	var hp := float(world.content.animal(a.def_id).hp)
	var coat := Color("9a6a3a").lerp(Color("5a3a22"), clampf(1.0 - a.hp / hp, 0.0, 1.0))
	var facing := -1.0 if a.move_next.x < a.tile.x or (a.move_next.x == a.tile.x and a.move_next.y > a.tile.y) else 1.0
	var running := a.state == "flee"
	draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var legs := 26.0 if not running else 20.0
	var body := Rect2(p + Vector2(-34, -legs - 22), Vector2(68, 22))
	for x: float in [-26.0, -16.0, 16.0, 26.0]:
		var spread := (x * 0.35) if running else 0.0
		draw_line(p + Vector2(x, -legs), p + Vector2(x + spread, 0), coat.darkened(0.3), 4.0)
	draw_rect(body, coat)
	draw_circle(p + Vector2(-30 * facing, -legs - 14), 8.0, Color("e8dcc4"))  # the pale rump
	var neck := p + Vector2(30 * facing, -legs - 18)
	var head := neck + Vector2(10 * facing, -24 if not running else -12)
	draw_line(neck, head, coat, 9.0)
	draw_circle(head + Vector2(4 * facing, 0), 8.0, coat)
	if detail and font != null and a.state == "flee":
		draw_string(font, p + Vector2(-60, -legs - 50), "!", HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Color.WHITE)


func _diamond(p: Vector2, scale: float, color: Color) -> void:
	var w := FloatingOrigin.HALF_TILE_W * scale
	var h := FloatingOrigin.HALF_TILE_H * scale
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, 0), p + Vector2(0, h), p + Vector2(-w, 0)]), color)
