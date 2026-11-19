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
##   --inspect=what       open the inspector on a tile ("x,y") or a reference ("pawn:12", "item:grain"...)
##   --overlay=mode       start with a map overlay: fertility, ownership, fire, light, paths, reputation
##   --console=a;b        run console commands at the start (e.g. "advance 2h;fire 40,110"), in order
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
var inspector: InspectorPanel
var console: ConsolePanel
var dashboard: DashboardPanel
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
	# On a layer of its own that follows the camera, above the night's tint (sky_tint).
	var overlay_layer := CanvasLayer.new()
	overlay_layer.name = "DevOverlayLayer"
	overlay_layer.layer = 2
	overlay_layer.follow_viewport_enabled = true
	add_child(overlay_layer)
	overlay_layer.add_child(overlays)
	overlays.setup(world, origin, streamer, camera)
	overlays.set_mode(str(_args.get("overlay", "off")))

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
	inspector = InspectorPanel.new()
	add_child(inspector)
	inspector.setup(world)
	inspector.follow_requested.connect(_follow)
	dashboard = DashboardPanel.new()
	add_child(dashboard)
	dashboard.setup(world)
	console = ConsolePanel.new()
	add_child(console)
	console.command_entered.connect(_run_command)
	for line in str(_args.get("console", "")).split(";", false):
		if not console.is_open():
			console.toggle()
		console.say("> " + line)
		_run_command(line)
	var inspect := str(_args.get("inspect", ""))
	if inspect.contains(":"):
		inspector.open(inspect)
	elif inspect != "":
		var at := _parse_vec2(inspect, Vector2(-1, -1))
		inspector.inspect_tile(Vector2i(roundi(at.x), roundi(at.y)))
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
	overlays.selected_area = inspector.selected_area()
	camera.keys_enabled = not console.is_open()
	hud.set_legend(MapOverlay.legend(world, overlays.mode, overlays.owners_on_view))
	sky_tint.color = sky_color(world.weather.sky_light(world.clock.tick))
	hud.set_status(_status_text())
	_frames += 1
	if _screenshot_path != "" and not _screenshot_taken and _frames >= SCREENSHOT_MIN_FRAMES and streamer.is_idle():
		_screenshot_taken = true
		_take_screenshot()


func _unhandled_input(event: InputEvent) -> void:
	var typed := event as InputEventKey
	if typed != null and console.is_open() and not (typed.keycode >= KEY_F1 and typed.keycode <= KEY_F12):
		return  # typing belongs to the console; only the F keys still work
	if dashboard.is_open() and (event.is_action_pressed(&"inspector_close") or event.is_action_pressed(&"inspector_back")):
		if event.is_action_pressed(&"inspector_close"):
			dashboard.toggle()  # Esc closes the dashboard, not the inspector behind it
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var at := origin.render_to_tile(overlays.get_global_mouse_position())
		inspector.inspect_tile(Vector2i(roundi(at.x), roundi(at.y)))
	elif event.is_action_pressed(&"inspector_close"):
		inspector.close()
	elif event.is_action_pressed(&"inspector_back"):
		inspector.back()
	elif event.is_action_pressed(&"sim_pause"):
		runner.paused = not runner.paused
	elif event.is_action_pressed(&"sim_step", true):
		runner.paused = true
		runner.step_once()
	elif event.is_action_pressed(&"dashboard"):
		dashboard.toggle()
	elif event.is_action_pressed(&"overlay_next"):
		overlays.set_mode(MapOverlay.next_mode(overlays.mode))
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


## Runs a console command and does what it asks of the view.
func _run_command(line: String) -> void:
	var result := DevConsole.run(world, line, {"selected": inspector.ref, "camera": camera.focus_tile})
	console.say(str(result["text"]), bool(result["ok"]))
	var ui: Dictionary = result["ui"]
	if ui.has("look"):
		following = false
		camera.focus_tile = Vector2(ui["look"])
	if ui.has("inspect"):
		inspector.open(str(ui["inspect"]))
	if ui.has("follow"):
		_follow(int(ui["follow"]))
	if ui.has("speed"):
		runner.set_speed_index(int(ui["speed"]))
		runner.paused = false
	if ui.has("dashboard"):
		if str(ui["dashboard"]) == "":
			dashboard.toggle()
		else:
			dashboard.show_settlement(str(ui["dashboard"]))
	if ui.has("overlay"):
		overlays.set_mode(str(ui["overlay"]))
	if ui.has("pause"):
		runner.paused = not runner.paused
		console.say("Paused" if runner.paused else "Running")


## Follows a person with the camera (the inspector's "follow" link).
func _follow(pawn_id: int) -> void:
	watched = world.people.get(pawn_id)
	following = watched != null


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
	var dev_commands := int(world.stats.get("dev_commands", 0))
	lines.append("Last daily hash: %s    Ledger: %s%s" % [last_hash, ledger_text,
		"    changed by %d console command%s" % [dev_commands, "" if dev_commands == 1 else "s"] if dev_commands > 0 else ""])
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
		lines.append(Describe.pawn_line(world, watched))
	var here := Describe.tile_text(world, _hover_tile)
	if here != "":
		lines.append("")
		lines.append(here)
	return "\n".join(lines)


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
