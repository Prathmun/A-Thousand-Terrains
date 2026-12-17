extends Node2D
## Milestone 5: the generated terrain on its own, water laid by wave function
## collapse. Generation either plays out
## on screen (S.WATCH) or finishes at once; afterwards nothing changes unless a
## key asks for it.
##
## Keys: H cycles the view (types, water, roots, smoothness, moisture);
## Space finishes generation now; R regenerates the same seed; N picks a new seed.
## Command line (after --): --seed=N, --instant, --watch,
## --screenshot=res://path.png [--screenshot-delay=S] [--view=moisture].

const S := preload("res://scripts/terrain_settings.gd")
const Generator := preload("res://scripts/terrain_generator.gd")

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
	start(seed_value)
	_maybe_take_screenshot()


func start(p_seed: int) -> void:
	seed_value = p_seed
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
	if _dirty:
		view.redraw(gen.map, gen.stall_tile)
		_dirty = false
	_update_readout()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_H:
			view.cycle_mode()
			_dirty = true
		KEY_SPACE:
			if not gen.is_done():
				_finish_now()
		KEY_R:
			start(seed_value)
		KEY_N:
			start(randi())


func _update_readout() -> void:
	var took := _wall_seconds if gen.is_done() else (Time.get_ticks_msec() - _started_msec) / 1000.0
	var state: String = gen.phase_name()
	readout.text = "seed %d  %s  water %.1f%%  view: %s [H]\n%d updates/s  gen %.2f s, %d updates, %d ms compute" % [
		seed_value, state, gen.water_fraction() * 100.0, view.mode_name(), _updates_per_second,
		took, gen.updates, gen.compute_usec / 1000]
	if gen.is_stalled():
		readout.text += "\nSTALLED: collapse dead end at (%d, %d): %s" % [
			gen.stall_tile.x, gen.stall_tile.y, gen.stall_reason]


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
