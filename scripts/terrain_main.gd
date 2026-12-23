extends Node2D
## Milestone 6: the generated terrain (water by wave function collapse), then
## play on the finished map: trees grow on forest floor and orc bases spawn out
## of the forests (forest_world.gd). Generation either plays out on screen
## (S.WATCH) or finishes at once; play starts as soon as it is done.
##
## Keys: H cycles the view (types, water, roots, smoothness, moisture, and
## forests with their tree counts once play starts); + and - step the speed
## through 1x, 2x and 4x; Space finishes generation now; R regenerates the
## same seed; N picks a new seed.
## Command line (after --): --seed=N, --instant, --watch, --time-scale=N,
## --play-seconds=N (print a summary and quit after N seconds of play),
## --screenshot=res://path.png [--screenshot-delay=S] [--view=forests].

const S := preload("res://scripts/terrain_settings.gd")
const Generator := preload("res://scripts/terrain_generator.gd")
const ForestWorldScene := preload("res://scenes/forest_world.tscn")
const ForestLabels := preload("res://scripts/forest_labels.gd")

var gen
var watch: bool = S.WATCH
var seed_value: int = S.SEED

var _budget := 0.0                  # updates owed while watching
var _updates_in_second := 0
var _second_clock := 0.0
var _updates_per_second := 0
var _started_msec := 0
var _wall_seconds := 0.0
var _dirty := true
var world = null                    # the forest world, once play has started
var _labels: Node2D
var _play_seconds := -1.0           # --play-seconds: quit after this much play
var _speed_index := 0               # into S.SPEEDS
var _smooth_clock := 0.0

@onready var view = $Terrain
@onready var readout: Label = $HUD/Readout


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = arg.trim_prefix("--seed=").to_int()
		elif arg == "--instant":
			watch = false
		elif arg == "--watch":
			watch = true
		elif arg.begins_with("--time-scale="):
			Engine.time_scale = arg.trim_prefix("--time-scale=").to_float()
		elif arg.begins_with("--play-seconds="):
			_play_seconds = arg.trim_prefix("--play-seconds=").to_float()
	_labels = Node2D.new()
	_labels.set_script(ForestLabels)
	_labels.visible = false
	$HUD.add_child(_labels)
	$HUD.move_child(_labels, 0)
	start(seed_value)
	_maybe_take_screenshot()


func start(p_seed: int) -> void:
	seed_value = p_seed
	if world != null:
		world.queue_free()
		world = null
		_labels.world = null
		view.forests = null
		if view.mode_name() == "forests":
			view.cycle_mode()
	gen = Generator.new(p_seed, S.MAP_SIZE)
	_budget = 0.0
	_started_msec = Time.get_ticks_msec()
	_wall_seconds = 0.0
	if not watch:
		_finish_now()
	_dirty = true


func _finish_now() -> void:
	var before: int = gen.updates
	gen.run_to_end()
	_updates_in_second += gen.updates - before
	_mark_done()
	_dirty = true


func _mark_done() -> void:
	_wall_seconds = (Time.get_ticks_msec() - _started_msec) / 1000.0
	if not gen.is_stalled():
		_start_play()


## Play starts on the finished map.
func _start_play() -> void:
	world = ForestWorldScene.instantiate()
	world.setup(gen.map, seed_value)
	add_child(world)
	move_child(world, view.get_index() + 1)     # above the ground, under the camera and HUD
	view.forests = world.forests
	_labels.world = world


func _process(delta: float) -> void:
	if not gen.is_done():
		_budget += delta * S.WATCH_UPDATES_PER_SECOND
		while _budget >= 1.0 and not gen.is_done():
			gen.update()
			_budget -= 1.0
			_updates_in_second += 1
			_dirty = true
		if gen.is_done():
			_mark_done()
	_second_clock += delta
	if _second_clock >= 1.0:
		_updates_per_second = _updates_in_second
		_updates_in_second = 0
		_second_clock -= 1.0
	# Smoothing changes smoothness, moisture and roots live, and grays the ground:
	# redraw the views that show it a few times a second while it changes.
	_smooth_clock += delta
	if world != null and world.smooth_changed and view.mode_name() in ["types", "smoothness", "moisture", "roots"] and _smooth_clock >= 0.25:
		world.smooth_changed = false
		_smooth_clock = 0.0
		_dirty = true
	if _dirty:
		view.redraw(gen.map, gen.stall_tile)
		_dirty = false
	_labels.visible = world != null and view.mode_name() == "forests"
	_update_readout()
	if world != null and _play_seconds >= 0.0 and world.game_time >= _play_seconds:
		_print_summary()
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_H:
			view.cycle_mode()
			_dirty = true
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			_set_speed(_speed_index + 1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_set_speed(_speed_index - 1)
		KEY_SPACE:
			if not gen.is_done():
				_finish_now()
		KEY_R:
			start(seed_value)
		KEY_N:
			start(randi())


func _set_speed(k: int) -> void:
	_speed_index = clampi(k, 0, S.SPEEDS.size() - 1)
	Engine.time_scale = S.SPEEDS[_speed_index]


func _update_readout() -> void:
	if world != null:
		var t: float = world.game_time
		var orb_text := "no orb"
		if world.orb != null:
			orb_text = "orbholders %d  orb %d/%d" % [world.orbholder_count(), int(world.orb.store), int(S.ORB_CAPACITY)]
		readout.text = "seed %d  play %d:%02d  speed %dx [+/-]  view: %s [H]\nbases %d  orcs %d  trees %d  cacti %d  %s\nfish %d  starved %d  seaweed %d  crabs %d  coral %d  %d updates/s" % [
			seed_value, int(t) / 60, int(t) % 60, int(Engine.time_scale), view.mode_name(),
			world.alive_factions().size(), world.orc_count(), world.trees.size(), world.cacti.size(),
			orb_text, world.water_life.fish.size(), world.water_life.starved, world.water_life.seaweed.size(),
			world.water_life.crabs.size(), world.water_life.coral.age.size(),
			Engine.get_frames_per_second()]
		return
	var took := _wall_seconds if gen.is_done() else (Time.get_ticks_msec() - _started_msec) / 1000.0
	var state: String = gen.phase_name()
	readout.text = "seed %d  %s  water %.1f%%  view: %s [H]\n%d updates/s  gen %.2f s, %d updates, %d ms compute" % [
		seed_value, state, gen.water_fraction() * 100.0, view.mode_name(), _updates_per_second,
		took, gen.updates, gen.compute_usec / 1000]
	if gen.is_stalled():
		readout.text += "\nSTALLED: collapse dead end at (%d, %d): %s" % [
			gen.stall_tile.x, gen.stall_tile.y, gen.stall_reason]


func _print_summary() -> void:
	var flags := 0
	var huts := 0
	for f in world.factions:
		for b in f.buildings:
			if b.kind == 1 and b.built:
				flags += 1
			elif b.kind == 2 and b.built:
				huts += 1
	print("  expansion flags built %d, supply huts built %d, orc deaths %d, logs held %d" % [
		flags, huts, world.orc_deaths, world.factions.reduce(func(acc, f): return acc + f.logs, 0)])
	var wl = world.water_life
	print("  fish %d (spawned %d, starved %d, %d of them in deep water), corpses %d, seaweed %d (eaten %d)" % [
		wl.fish.size(), wl.spawned, wl.starved, wl.starved_deep, wl.corpses, wl.seaweed.size(), wl.eaten])
	print("  crabs %d in %d reefs (called %d times), coral %d, fish born at reefs %d, culled %d, strays caught %d, deep tiles left %d" % [
		wl.crabs.size(), wl.reefs.size(), wl.arrivals, wl.coral.age.size(), wl.reef_fish, wl.culled, wl.strays_caught, wl._deep.size()])
	for r in wl.reefs:
		print("    reef %s: crabs %d, coral %d, fish near %d of %d kept" % [str(r.home), r.crabs.size(), r.coral.size(), r.fish_near(), r.fish_kept()])
	if world.orb != null:
		var o = world.orb
		var states := {}
		for h in o.orbholders:
			states[h.STATE_NAMES[h.state]] = states.get(h.STATE_NAMES[h.state], 0) + 1
		var top := 0.0
		for h in o.orbholders:
			top = maxf(top, h.top_speed)
		print("  orb: patch %d tiles, store %.1f, orbholders %d (spawned %d, died %d) %s, delivered %.1f, overflow %.1f, upkeep paid %.1f unpaid %.1f, debt %.1f, starved %d" % [
			world.orb_patch_tiles, o.store, o.orbholders.size(), o.spawned, world.orbholder_deaths, str(states),
			o.delivered, o.overflow, o.upkeep_paid, o.upkeep_unpaid, o.debt, o.starved])
		print("  runs %d, best top speed %.2f, peak orbholders %d, smoothing touches %d, momentum dropped %.1f, cacti %d" % [
			world.runs_total, world.best_top_speed, world.peak_orbholders, world.tiles_smoothed,
			world.momentum_dropped, world.cacti.size()])
	else:
		print("  no orb (biggest empty-sand patch %d tiles), cacti %d" % [world.orb_patch_tiles, world.cacti.size()])
	print("SUMMARY seed %d after %.0fs: bases alive %d of %d spawned, orcs %d, trees %d, forests with >=%d tiles %d" % [
		seed_value, world.game_time, world.alive_factions().size(), world.factions.size(),
		world.orc_count(), world.trees.size(), S.BASE_FIRST_TREES,
		world.forests.tiles.filter(func(f): return f.size() >= S.BASE_FIRST_TREES).size()])


## Dev helper: saves the viewport at 4x after a delay, then quits.
func _maybe_take_screenshot() -> void:
	var path := ""
	var delay := 3.0
	var mode_name := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			path = arg.trim_prefix("--screenshot=")
		elif arg.begins_with("--screenshot-delay="):
			delay = arg.trim_prefix("--screenshot-delay=").to_float()
		elif arg.begins_with("--view="):
			mode_name = arg.trim_prefix("--view=")
	if path == "":
		return
	while view.mode_name() != mode_name and mode_name in view.MODE_NAMES:
		view.cycle_mode()
	_dirty = true
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
	get_tree().quit()
