extends Node
## Phase 1a entry point. Runs the simulation in real time and shows the map
## through the chunk streamer, with a free dev camera and the dev HUD.
##
## Command-line options (after `--`):
##   --seed=N             world seed (default 1)
##   --focus=x,y          tile to center the camera on (default: the hamlet)
##   --zoom=z             camera zoom (default 0.35)
##   --paused             start paused
##   --advance-hours=N    run the simulation N in-game hours before showing it
##   --screenshot=path    save a PNG once the view has loaded, then quit
##   --empty              don't build the starting village and its people
##   --watch=Name         follow one person (by given name) and show what they're doing; F3 toggles following
##   --hover=x,y          describe this tile as if the mouse were over it (for screenshots)
##   --continue           go on with the seed's saved world instead of starting a new one
##                        (--advance-hours then runs it on from there)
##   --no-save            don't write the autosave (screenshot runs and --empty never do)
##
## Saving (D20): the world is autosaved to its seed's one slot on quit and every 10 real
## minutes. A plain start makes a new world, which replaces the slot at its first autosave.
## If --continue finds a save it can't load, the game starts a new world with the autosave
## off, so the save is kept. F5 takes a dev snapshot in memory and F9 goes back to it (the
## scene reloads around it).

const DEFAULT_SEED := 1
const DEFAULT_ZOOM := 0.35
const SCREENSHOT_MIN_FRAMES := 20

var world: WorldState
var runner: SimRunner
var origin: FloatingOrigin
var streamer: ChunkStreamer
var overlays: DevOverlays
var objects: ObjectsLayer
var camera: FreeCamera
var hud: DevHud
## Darkens the map by the sky light; the firelight layer brightens what fires and torches light.
var sky_tint: CanvasModulate
var firelight: LightLayer
var village: Dictionary = {}
var watched: Pawn = null
var following := true

var _args: Dictionary = {}
var _hover_tile := Vector2i(-1, -1)
var _frames := 0
var _screenshot_path := ""
var _screenshot_taken := false
var _saving := true
var _since_save := 0.0
## The tick at which the world was last saved, or started (nothing to save until it runs);
## -1 when the slot holds some other world (after F9).
var _saved_tick := -1
## What the last save, snapshot or load did (on the HUD's Save line).
var _save_note := ""
## A load that failed or warned, kept on the HUD's Loading line.
var _load_problem := ""

## The dev snapshot (F5), and while F9 reloads the scene, the world loaded from it and how
## the view stood.
static var _snapshot := PackedByteArray()
static var _snapshot_label := ""
static var _restoring := false
static var _restored: Dictionary = {}
static var _restore_view: Dictionary = {}
## Set when --continue found a save it couldn't load: the autosave stays off (F9 too), so
## that save isn't written over.
static var _keep_slot := false


func _ready() -> void:
	_args = CmdArgs.parse(OS.get_cmdline_user_args())
	DevInput.register()
	get_window().title = "Medieval life sim - Phase 1a (dev)"
	RenderingServer.set_default_clear_color(Color(0.07, 0.08, 0.09))

	_saving = not (_args.has("no-save") or _args.has("screenshot") or _args.has("empty"))
	var seed_value := str(_args.get("seed", DEFAULT_SEED)).to_int()
	if _restoring:
		# F9 loaded the snapshot before reloading the scene; the slot holds another world.
		_restoring = false
		world = _open_save(_restored, "snapshot")
		_restored = {}
	else:
		if _args.has("continue"):
			var slot := SaveManager.slot_path(seed_value)
			world = _open_save(SaveManager.load_world(slot), "save")
			if world != null:
				_saved_tick = world.clock.tick
			elif SaveManager.exists(slot):
				_keep_slot = true
				_load_problem += " The autosave is off, so the save is kept."
		if world == null:
			world = WorldState.new(seed_value)
			if not _args.has("empty"):
				village = StartingVillage.build(world)
				StartingPeople.populate(world, village)
			_saved_tick = world.clock.tick
		if _args.has("advance-hours"):
			world.run_ticks(SimClock.hours_to_ticks(str(_args["advance-hours"]).to_float()))
	if _keep_slot:
		_saving = false
	var watch_name := str(_args.get("watch", ""))
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if watch_name != "" and p.given_name.to_lower() == watch_name.to_lower():
			watched = p
			break
	runner = SimRunner.new(world)
	runner.paused = bool(_restore_view["paused"]) if _restore_view.has("paused") else _args.has("paused")

	origin = FloatingOrigin.new()
	var view := Node2D.new()
	view.name = "WorldView"
	add_child(view)

	streamer = ChunkStreamer.new()
	streamer.name = "ChunkStreamer"
	view.add_child(streamer)
	streamer.setup(world.map, origin, PlaceholderTiles.build())

	camera = FreeCamera.new()
	camera.name = "FreeCamera"
	view.add_child(camera)
	camera.setup(origin, Rect2(Vector2.ZERO, Vector2(world.map.width_tiles() - 1, world.map.height_tiles() - 1)))
	var default_focus := Vector2(world.plan.hamlet_center)
	if watched != null:
		default_focus = Vector2(watched.tile)
	camera.focus_tile = _parse_vec2(str(_args.get("focus", "")), default_focus)
	if _restore_view.has("focus"):
		camera.focus_tile = _restore_view["focus"]

	objects = ObjectsLayer.new()
	objects.name = "Objects"
	view.add_child(objects)
	objects.setup(world, origin, camera)
	camera.set_zoom_level(float(_restore_view.get("zoom", str(_args.get("zoom", DEFAULT_ZOOM)).to_float())))
	_restore_view = {}
	camera.make_current()

	overlays = DevOverlays.new()
	overlays.name = "DevOverlays"
	view.add_child(overlays)
	overlays.setup(world.map, origin, streamer, camera)

	sky_tint = CanvasModulate.new()
	sky_tint.name = "SkyTint"
	add_child(sky_tint)
	# Firelight goes on its own layer (following the camera), so the sky's tint doesn't dim it.
	var glow := CanvasLayer.new()
	glow.name = "Firelight"
	glow.layer = 1
	glow.follow_viewport_enabled = true
	add_child(glow)
	firelight = LightLayer.new()
	firelight.name = "LightLayer"
	glow.add_child(firelight)
	firelight.setup(world, origin, camera)

	hud = DevHud.new()
	add_child(hud)
	_screenshot_path = str(_args.get("screenshot", ""))


func _process(delta: float) -> void:
	runner.advance(delta)
	_since_save += delta
	if _since_save >= SaveManager.AUTOSAVE_SECONDS:
		_autosave()
	if watched != null and following:
		var at := Vector2(watched.tile)
		if watched.move_progress > 0.0:
			at = at.lerp(Vector2(watched.move_next), watched.move_progress)
		camera.focus_tile = at
	var view := camera.view_rect()
	streamer.set_view(view.grow(view.size.x * 0.1), view.grow(view.size.x * 0.4))
	var mouse_tile := origin.render_to_tile(overlays.get_global_mouse_position())
	if _args.has("hover"):
		mouse_tile = _parse_vec2(str(_args["hover"]), mouse_tile)
	_hover_tile = Vector2i(roundi(mouse_tile.x), roundi(mouse_tile.y))
	overlays.hover_tile = _hover_tile
	sky_tint.color = sky_color(world.weather.sky_light(world.clock.tick))
	hud.set_status(_status_text())
	_frames += 1
	if _screenshot_path != "" and not _screenshot_taken and _frames >= SCREENSHOT_MIN_FRAMES and streamer.is_idle():
		_screenshot_taken = true
		_take_screenshot()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sim_pause"):
		runner.paused = not runner.paused
	elif event.is_action_pressed(&"sim_step", true):
		runner.paused = true
		runner.step_once()
	elif event.is_action_pressed(&"toggle_chunk_borders"):
		overlays.show_chunk_borders = not overlays.show_chunk_borders
	elif event.is_action_pressed(&"toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed(&"snapshot_take"):
		_snapshot = SaveManager.to_bytes(world)
		_snapshot_label = "%s %s" % [world.clock.date_string(), world.clock.time_string()]
		_save_note = "Snapshot taken: %s (%.0f KB)" % [_snapshot_label, _snapshot.size() / 1024.0]
	elif event.is_action_pressed(&"snapshot_back"):
		if _snapshot.is_empty():
			_save_note = "No snapshot yet (F5 takes one)"
		else:
			# Loaded before the scene goes, so a snapshot that won't load leaves this world running.
			var result := SaveManager.from_bytes(_snapshot)
			if result["world"] == null:
				_save_note = "Could not go back to the snapshot: %s" % result["error"]
				push_warning(_save_note)
			else:
				_restored = result
				_restoring = true
				_restore_view = {"focus": camera.focus_tile, "zoom": camera.zoom.x, "paused": runner.paused}
				get_tree().reload_current_scene()
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var key := key_event.physical_keycode
			if key >= KEY_1 and key <= KEY_7:
				runner.set_speed_index(key - KEY_1)
			elif key == KEY_F3:
				following = not following


## Quitting, however it happens, saves (but not the scene reload that F9 does).
func _exit_tree() -> void:
	if world != null and not _restoring:
		_autosave()


## Writes the world's save slot, unless saving is off or nothing has happened since the last save.
func _autosave() -> void:
	_since_save = 0.0
	if not _saving or world.clock.tick == _saved_tick:
		return
	var path := SaveManager.slot_path(world.world_seed)
	var error := SaveManager.save_world(world, path)
	if error == OK:
		_saved_tick = world.clock.tick
		_save_note = "Saved %s %s" % [world.clock.date_string(), world.clock.time_string()]
	else:
		_save_note = "SAVING FAILED (error %d): %s" % [error, ProjectSettings.globalize_path(path)]
		push_error(_save_note)


## The world from a load result ("save" or "snapshot"), or null if it failed. What happened
## goes in the save note; a failure or any warnings also go on the Loading line and the console.
func _open_save(result: Dictionary, what: String) -> WorldState:
	if result["world"] == null:
		_load_problem = "Could not load the %s: %s. Started a new world." % [what, result["error"]]
		push_warning(_load_problem)
		return null
	var loaded: WorldState = result["world"]
	if what == "snapshot":
		_save_note = "Back to the snapshot of %s" % _snapshot_label
	else:
		_save_note = "Continued the save of %s %s" % [loaded.clock.date_string(), loaded.clock.time_string()]
	var warnings := PackedStringArray()
	for warning in result["warnings"]:
		push_warning("Loading the %s: %s" % [what, warning])
		warnings.append("WARNING: %s" % warning)
	_load_problem = "; ".join(warnings)
	return loaded


func _status_text() -> String:
	var clock := world.clock
	var lines := PackedStringArray()
	lines.append("%s    %s    tick %d" % [clock.date_string(), clock.time_string(), clock.tick])
	lines.append("Weather: %s" % world.weather.describe(clock.tick))
	var speed_text := "PAUSED" if runner.paused else "%dx" % int(runner.speed())
	lines.append("Speed %s    sim: %d ticks, %.2f ms this frame" % [speed_text, runner.last_frame_ticks, runner.last_frame_usec / 1000.0])
	lines.append("Camera tile (%.1f, %.1f)    zoom %.2f" % [camera.focus_tile.x, camera.focus_tile.y, camera.zoom.x])
	lines.append("Mouse tile (%d, %d)    %s" % [_hover_tile.x, _hover_tile.y, Terrain.name_of(world.map.get_terrain(_hover_tile))])
	lines.append("Chunks shown %d, loading %d    generated %d of %d    origin (%d, %d)" % [
		streamer.loaded_count(), streamer.pending_count(), world.map.generated_count(),
		world.map.width_chunks * world.map.height_chunks, origin.origin_tile.x, origin.origin_tile.y])
	var last_hash := "none yet (first at midnight)"
	if not world.daily_hashes.is_empty():
		last_hash = StateHash.short(world.daily_hashes[world.daily_hashes.size() - 1])
	var ledger_text := "clean" if world.ledger_problems.is_empty() else "%d problems" % world.ledger_problems.size()
	lines.append("Last daily hash: %s    Ledger: %s" % [last_hash, ledger_text])
	var save_text := "autosave every %d min and on quit" % int(SaveManager.AUTOSAVE_SECONDS / 60.0) if _saving else "autosave off"
	if not _snapshot_label.is_empty():
		save_text += "    snapshot: %s" % _snapshot_label
	if not _save_note.is_empty():
		save_text += "    " + _save_note
	lines.append("Save: %s" % save_text)
	if not _load_problem.is_empty():
		lines.append("Loading: %s" % _load_problem)
	lines.append("Content: %s" % world.content.summary())
	lines.append("FPS %d" % Engine.get_frames_per_second())
	var alive := 0
	for pawn_id in world.people_ids():
		if (world.people[pawn_id] as Pawn).alive:
			alive += 1
	lines.append("People: %d living" % alive)
	if watched != null:
		lines.append("")
		lines.append(_describe_pawn(watched))
	var here := _describe_tile(_hover_tile)
	if here != "":
		lines.append("")
		lines.append(here)
	return "\n".join(lines)


## What's on a tile, for the hover readout.
func _describe_tile(tile: Vector2i) -> String:
	var out := PackedStringArray()
	if world.map.tile_in_bounds(tile):
		out.append(Light.describe(world, tile, world.clock.tick))
	var b := world.building_at(tile)
	if b != null:
		var bdef := world.content.building(b.def_id)
		out.append("Inside the %s (%s, %s walls, %s roof)" % [bdef.display_name.to_lower(), world.ownership.owner_of(b.subject()),
			bdef.wall_material, bdef.roof_material])
	var s := world.station_at(tile)
	if s != null:
		var def := world.content.workstation(s.def_id)
		var line := "%s (%s)" % [def.display_name, world.ownership.owner_of(s.subject())]
		if def.fuel_item != "":
			line += "  fuel %.1f h" % s.fuel_hours
		if not s.batch.is_empty():
			line += "  working: %s" % s.batch["recipe"]
		out.append(line)
		if not s.pile.stacks.is_empty():
			out.append("  pile: " + _stacks_text(s.pile))
		for settlement in world.market.settlements():
			if int(world.market.boards[settlement]["station"]) == s.id:
				out.append_array(_board_text(settlement))
	for household_id in world.households:
		var h: Household = world.households[household_id]
		if h.home_tile == tile or (b != null and h.home_rect == b.rect):
			if h.home_tile == tile:
				out.append("The %s household's stores (%s)" % [h.name, h.role])
				out.append("  " + _stacks_text(h.stores))
			out.append_array(_shop_text(h))
			out.append_array(_plan_text(h))
	if world.fires.has(tile):
		var f: Dictionary = world.fires[tile]
		out.append("BURNING (%s): intensity %.2f, about %d minutes of fuel left" % [f["kind"], float(f["intensity"]),
			roundi(int(f["fuel"]) * FireSystem.STEP_TICKS * SimClock.GAME_SECONDS_PER_TICK / 60.0)])
	elif world.burnt.has(tile):
		out.append("Burned out on day %d" % (int(world.burnt[tile]) + 1))
	else:
		var fl := FireSystem.flammability(world, tile)
		if fl > 0.0:
			out.append("Would burn: %s, flammability %.1f" % [FireSystem.kind_at(world, tile), fl])
	if world.dropped_torches.has(tile):
		out.append("A lit torch lies here")
	if b != null and b.burned:
		out.append("The building is burned out")
	if world.trees.has(tile):
		out.append("Tree (%s)" % world.trees[tile]["stage"])
	if world.space_at(tile) == 0 and world.map.get_terrain(tile) == Terrain.FOREST:
		out.append("The lord's forest: %d deer" % world.herd("deer").size())
	if world.deadwood.has(tile):
		out.append("Deadwood: %d bundles" % world.deadwood[tile])
	if world.fields.has(tile):
		var crop: Dictionary = world.crops.get(tile, {})
		var state := "ploughed" if crop.is_empty() else ("ripe wheat" if world.is_ripe(crop) else "growing wheat")
		if not crop.is_empty() and FloraSystem.crop_yield(crop) < 1.0:
			state += " (yield %.0f%% after the dry spell)" % (FloraSystem.crop_yield(crop) * 100.0)
		out.append("Field of %s: %s" % [world.fields[tile], state])
	var g := world.ground_at(tile)
	if g != null:
		out.append("On the ground: " + _stacks_text(g))
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		if absi(cart.tile.x - tile.x) <= 1 and absi(cart.tile.y - tile.y) <= 1:
			out.append_array(_cart_text(cart))
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if p.tile == tile:
			out.append(_describe_pawn(p))
	for a in world.animal_list():
		if absi(a.tile.x - tile.x) <= 1 and absi(a.tile.y - tile.y) <= 1:
			out.append(_describe_animal(a))
	return "\n".join(out)


## A wild animal: what it's doing, its health, the herd, and how close an average person can come.
func _describe_animal(a: Animal) -> String:
	var def := world.content.animal(a.def_id)
	var doing: String = {"graze": "grazing", "walk": "wandering", "flee": "running"}.get(a.state, a.state)
	if a.state == "graze" and a.alert_until > world.clock.tick:
		doing = "alert"
	var line := "%s (%s's, one of %d): %s, %.0f/%d HP" % [def.display_name, world.ownership.owner_of(Hunting.FOREST),
		world.herd(a.def_id).size(), doing, a.hp, def.hp]
	if not a.inventory.stacks.is_empty():
		line += ", with %s in it" % _stacks_text(a.inventory)
	var light := Light.at(world, a.tile, world.clock.tick)
	return line + "; runs from someone %.1f tiles away (Stealth 0), %.1f (Stealth 5)" % [
		maxf(def.flee_distance, 0.0) * light, maxf(def.flee_distance - 5.0, 0.0) * light]


## The cart: where it is or is going, its next departure, who rides it and its load.
func _cart_text(cart: Cart) -> PackedStringArray:
	var out := PackedStringArray()
	var where := "standing at %s" % cart.at if cart.at != "" else "on the road to %s" % cart.heading
	var next := cart.next_departure()
	var leaves := ""
	if not next.is_empty():
		leaves = ", leaves for %s at %02d:%02d" % [next[0], int(next[1]), roundi(fmod(float(next[1]), 1.0) * 60.0)]
	out.append("The %s household's mule cart, %s%s%s" % [(world.households[cart.household_id] as Household).name, where, leaves,
		"" if cart.mule_fed else " (the mule has no straw)"])
	var riders := PackedStringArray()
	for pawn_id in cart.riders():
		var p: Pawn = world.people[pawn_id]
		riders.append(p.given_name + (" (driving)" if pawn_id == cart.driver_id else ""))
	out.append("  Aboard: %s   Load %.0f/%.0f kg: %s" % [", ".join(riders) if not riders.is_empty() else "nobody",
		cart.inventory.weight_kg(world.content), Cart.CAPACITY_KG, _stacks_text(cart.inventory) if not cart.inventory.stacks.is_empty() else "empty"])
	return out


## A household's plan in a few lines (hover over its home).
func _plan_text(h: Household) -> PackedStringArray:
	var out := PackedStringArray()
	var plan := h.plan
	if plan.is_empty() or not plan.has("food"):
		return out
	var food: Dictionary = plan["food"]
	var fuel: Dictionary = plan["fuel"]
	var coin: Dictionary = plan["coin"]
	out.append("  Plan (day %d): food %.1f days (%s ration, until day %d)   fuel %.1f days%s   coin %df, saving for %.0ff" % [
		int(plan["day"]) + 1, food["days"], food["ration"], int(plan["day"]) + int(food["horizon_days"]) + 1,
		fuel["days"], " (rationing)" if fuel["ration"] else "", coin["have"], coin["savings_target"]])
	var hunt: Dictionary = plan.get("hunt", {})
	if not hunt.is_empty():
		out.append("  Hunting: the lord's herd %d (hunts above %d), venison %.1f of %.1f kg wanted" % [int(hunt["herd"]),
			HouseholdPlanner.HUNT_ABOVE, int(hunt["venison_g"]) / 1000.0, int(hunt["target_g"]) / 1000.0])
	var agenda := PackedStringArray()
	for entry in plan["agenda"]:
		agenda.append("%s %s %.0f%%" % [entry["task"], entry.get("item", ""), float(entry["priority"]) * 100.0])
	if not agenda.is_empty():
		out.append("  Agenda: " + ", ".join(agenda))
	var orders := PackedStringArray()
	for o in plan["orders"]["buy"]:
		orders.append("buy %s %s (bid x%.2f)" % [world.content.item(o["item"]).format_quantity(o["qty"]), o["item"], o["bid_mult"]])
	for o in plan["orders"]["sell"]:
		orders.append("sell %s %s" % [world.content.item(o["item"]).format_quantity(o["qty"]), o["item"]])
	if not orders.is_empty():
		out.append("  Orders for the board: " + ", ".join(orders))
	var trip: Dictionary = plan.get("trip", {})
	if not trip.is_empty():
		var goods := PackedStringArray()
		for b in trip["buy"]:
			goods.append("%s %s" % [world.content.item(b["item"]).format_quantity(b["qty"]), b["item"]])
		out.append("  Trip to %s's board%s: %s" % [trip["to"], " (done)" if trip["done"] else "", ", ".join(goods)])
	var deals := PackedStringArray()
	for deal in world.market.deals_for(h.owner_key()):
		deals.append("%s %s for %df (%s)" % [world.content.item(deal["item"]).format_quantity(int(deal["qty"]) - int(deal["collected"])),
			deal["item"], deal["total_f"], "paid, to collect" if deal["paid"] else "to pay and collect"])
	if not deals.is_empty():
		out.append("  Bought: " + ", ".join(deals))
	var errands := PackedStringArray()
	for entry in plan.get("shopping", []):
		errands.append("%s %s%s" % [world.content.item(entry["item"]).format_quantity(int(entry["qty"])), entry["item"],
			" (done)" if entry.get("done", false) else ""])
	for order in world.services.orders_of(h.owner_key()):
		errands.append("%s at the smith's (%s)" % [order["item"], "ready" if order["done"] else "waiting"])
	for stack_id in plan.get("repairs", []):
		errands.append("take a worn tool to the smith")
	if not errands.is_empty():
		out.append("  Errands: " + ", ".join(errands))
	var owed := PackedStringArray()
	for o in Obligations.owed(world, h):
		owed.append("%s %df%s" % [o["what"], o["amount_f"], " (overdue)" if o["overdue"] else ""])
	if not owed.is_empty():
		out.append("  Owes the lord: " + ", ".join(owed))
	return out


## A household's shop: open or shut, and what it has for sale at what price.
func _shop_text(h: Household) -> PackedStringArray:
	var out := PackedStringArray()
	var goods: Array = Shops.GOODS.get(h.role, [])
	if goods.is_empty() and h.role != "inn":
		return out
	var parts := PackedStringArray()
	for item_id in goods:
		var n := Shops.for_sale(world, h, item_id)
		if n > 0:
			var d := world.content.item(item_id)
			parts.append("%s %s at %.2ff" % [d.format_quantity(n), item_id, Shops.unit_price(world, h, null, item_id) * d.units_per_display_unit()])
	if h.role == "inn":
		parts.append("%d meals at %df" % [maxi(floori(Shops.meals_for_sale(world, h)), 0), Shops.MEAL_PRICE_F])
	out.append("  Shop %s: %s" % ["open" if Shops.is_open(world, h) else "shut", ", ".join(parts) if not parts.is_empty() else "nothing for sale"])
	return out


## A board's prices and orders (hover over the market cross or square).
func _board_text(settlement: String) -> PackedStringArray:
	var out := PackedStringArray()
	var market := world.market
	var items := {}
	for order in market.orders(settlement):
		items[order["item"]] = true
	for item_id in ["grain", "bread", "firewood", "charcoal", "plank"]:
		items[item_id] = true
	var sorted := items.keys()
	sorted.sort()
	out.append("  Board of %s (prices per kg or piece):" % settlement)
	for item_id in sorted:
		var d := world.content.item(item_id)
		var unit := d.units_per_display_unit()
		var bid_qty := 0
		var ask_qty := 0
		var best_bid := 0.0
		var best_ask := INF
		for order in market.orders(settlement):
			if order["item"] != item_id:
				continue
			if order["side"] == "bid":
				bid_qty += int(order["qty"])
				best_bid = maxf(best_bid, float(order["price"]))
			else:
				ask_qty += int(order["qty"])
				best_ask = minf(best_ask, float(order["price"]))
		var line := "    %s %.2ff (base %.2f)" % [d.display_name, market.ref_price(settlement, item_id) * unit, d.base_value_f]
		if bid_qty > 0:
			line += "   wanted %s up to %.2ff" % [d.format_quantity(bid_qty), best_bid * unit]
		if ask_qty > 0:
			line += "   offered %s from %.2ff" % [d.format_quantity(ask_qty), best_ask * unit]
		out.append(line)
	return out


func _describe_pawn(p: Pawn) -> String:
	var doing := "idle"
	if not p.actions.is_empty():
		var a: Dictionary = p.actions[0]
		doing = "[%s] %s" % [p.job_kind, a["type"]]
		if a.has("recipe"):
			doing += " " + str(a["recipe"])
		if a.has("end_tick"):
			doing += " (%d min left)" % roundi((int(a["end_tick"]) - world.clock.tick) * SimClock.GAME_SECONDS_PER_TICK / 60.0)
		doing += ", %d more queued" % (p.actions.size() - 1)
	var text := "%s: %s   hunger %.0f  rest %.0f   carrying %s" % [p.full_name(), doing, p.hunger, p.rest, _stacks_text(p.inventory)]
	if p.has_lit_torch(world.clock.tick):
		text += "   with a lit torch (%d min left)" % roundi((p.torch_until - world.clock.tick) * SimClock.GAME_SECONDS_PER_TICK / 60.0)
	if p.last_failure != "":
		text += "\n  last problem: " + p.last_failure
	return text


func _stacks_text(inv: Inventory) -> String:
	if inv.stacks.is_empty():
		return "nothing"
	var parts := PackedStringArray()
	for stack in inv.stacks:
		var d := world.content.item(stack.item_id)
		var text := "%s %s" % [d.format_quantity(stack.quantity), d.display_name.to_lower()]
		if d.spoil_hours > 0.0:
			text += " (%d%% fresh)" % roundi((1.0 - stack.spoilage) * 100.0)
		parts.append(text)
		if parts.size() >= 8:
			parts.append("...")
			break
	return ", ".join(parts)


func _take_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(_screenshot_path)
	if err != OK:
		push_error("Could not save screenshot to %s (error %d)" % [_screenshot_path, err])
	else:
		print("Screenshot saved: %s" % _screenshot_path)
	get_tree().quit()


## The tint for a sky light level: full colour by day, a dim blue at night.
static func sky_color(light: float) -> Color:
	var night := Color(0.22, 0.26, 0.42)
	return night.lerp(Color.WHITE, clampf((light - Weather.SKY_MOONLESS) / (Weather.SKY_DAY - Weather.SKY_MOONLESS), 0.0, 1.0))


static func _parse_vec2(text: String, fallback: Vector2) -> Vector2:
	var parts := text.split(",")
	if parts.size() != 2:
		return fallback
	return Vector2(parts[0].to_float(), parts[1].to_float())
