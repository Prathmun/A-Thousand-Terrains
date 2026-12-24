# The world you come back to. The simulation lives in bin/terrains.dll (source in sim/);
# this scene shows it, moves the camera, saves it, and passes the player's hand on to it.
extends Node2D
const SAVE := "user://world.sav"
const ZOOMS: Array[float] = [0.5, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0]
const SPEEDS := [0.0, 1.0, 4.0, 16.0, 64.0, 100000.0]
var sim: RefCounted
var size := 192
var cam := Vector2(768, 768); var cam_to := Vector2(768, 768); var zoom_i := 3; var speed_i := 1; var last_speed := 1
var clock := 0.0; var ground_wait := 0.0; var save_wait := 120.0; var real_speed := 0.0; var ran := 0; var ran_since := 0.0
var brush := ""; var brush_r := 3.0; var brush_wait := 0.0; var peoples := false; var deeds := true; var wander := false; var wander_wait := 0.0; var wander_seen := -1.0
var drag := false; var drag_from := Vector2.ZERO; var dragged := false; var past := -1
var ground: ColorRect; var past_view: ColorRect; var sprites: MultiMeshInstance2D; var glow: MultiMeshInstance2D; var world: Node2D; var hud: Node; var ring: Node2D
var tex: Array[ImageTexture] = []; var past_tex: ImageTexture; var test := {}

func _ready() -> void:
	var w := get_window(); w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; w.min_size = Vector2i(960, 600)
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("="); test[p[0]] = p[1] if p.size() > 1 else "1"
	var scr := DisplayServer.screen_get_usable_rect(w.current_screen).size; var want := Vector2i(mini(1600, int(scr.x * 0.9)), mini(940, int(scr.y * 0.88)))
	if test.has("w"): want = Vector2i(int(test.w), int(test.h))
	if not Engine.is_embedded_in_editor(): w.size = want; w.move_to_center()
	RenderingServer.set_default_clear_color(Color("0d0b1a")); get_tree().auto_accept_quit = false
	if not ClassDB.class_exists("TerrainSim"):
		var l := Label.new(); l.text = "The simulation (bin/terrains.dll) did not load.\nKeep terrains.dll next to the game's .exe."; l.position = Vector2(40, 40); add_child(l); set_process(false); return
	sim = ClassDB.instantiate("TerrainSim"); tune()
	world = Node2D.new(); add_child(world); ground = layer("res://shaders/ground.gdshader"); past_view = null
	sprites = many("res://shaders/sprites.gdshader"); glow = many("res://shaders/glow.gdshader"); ring = Node2D.new(); ring.draw.connect(draw_ring); world.add_child(ring); past_view = layer("res://shaders/past.gdshader"); past_view.visible = false
	hud = preload("res://scripts/ecology/hud.gd").new(); hud.game = self; add_child(hud)
	if test.has("seed"): new_world(int(test.seed))
	elif FileAccess.file_exists(SAVE) and keep_old() and sim.cmd("load " + ProjectSettings.globalize_path(SAVE)) == "ok": opened(); hud.toast("The world as you left it, %s old" % EcoWords.span(float(sim.cmd("time"))))
	else: new_world(randi() % 100000)
	if test.has("zoom"): zoom_i = int(test.zoom)
	if test.has("x"): cam = Vector2(float(test.x), float(test.y)) * 8; cam_to = cam
	if test.has("wander"): wander = true; hud.refresh(true)
	if test.has("shot"): run_test()

func keep_old() -> bool:                     # a world from an older build is copied once, before this build first saves over it
	var f := FileAccess.open(SAVE, FileAccess.READ); var v := f.get_32() if f else 0; if f: f.close()
	if v > 0 and v != int(sim.cmd("version")) and not FileAccess.file_exists("user://world-v%d.sav" % v): DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE), ProjectSettings.globalize_path("user://world-v%d.sav" % v))
	return true

func layer(path: String) -> ColorRect:
	var c := ColorRect.new(); c.size = Vector2(size, size) * 8; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load(path); c.material = m; world.add_child(c); return c

func many(path: String) -> MultiMeshInstance2D:
	var q := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]); a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_VERTEX]; a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3]); q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_2D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.custom_aabb = AABB(Vector3(-400, -400, -1), Vector3(2400, 2400, 2))
	var n := MultiMeshInstance2D.new(); n.multimesh = mm; n.texture = load("res://art/atlas.png"); var m := ShaderMaterial.new(); m.shader = load(path); n.material = m; n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; world.add_child(n); return n

func tune() -> void:                         # tuning.txt beside the game changes any number the world runs on
	for dir in [OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")]:
		var f := FileAccess.open(dir.path_join("tuning.txt"), FileAccess.READ) if dir != "" else null
		if f == null: continue
		for l in f.get_as_text().split("\n"):
			l = l.get_slice("#", 0).strip_edges()
			if l.contains("="): var r: String = sim.cmd("set %s %s" % [l.get_slice("=", 0).strip_edges(), l.get_slice("=", 1).strip_edges()]); if r != "ok": push_warning("tuning.txt: " + r)
		return

func new_world(sd: int) -> void:
	sim.cmd("new %d 192" % sd); opened(); hud.toast("World %d" % sd)
func opened() -> void:
	size = 192; tex.clear(); show_past(-1); wander_seen = float(sim.cmd("time")); update_ground(); hud.refresh(true)
func save() -> bool: return sim.cmd("save " + ProjectSettings.globalize_path(SAVE)) == "ok"
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if sim and not test.has("seed"): save()
		get_tree().quit()

func update_ground() -> void:
	var b: PackedByteArray = sim.buf("ground"); if b.is_empty(): return
	var n := size * size * 4; var m: ShaderMaterial = ground.material
	for k in 4:
		var im := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, b.slice(n * k, n * (k + 1)))
		if tex.size() <= k:
			tex.append(ImageTexture.create_from_image(im)); m.set_shader_parameter(["a_tex", "b_tex", "c_tex", "d_tex"][k], tex[k])
			if k == 0: m.set_shader_parameter("grooves", load("res://art/crabs/coral-grooves.png")); m.set_shader_parameter("glyphs", GLYPHS)
		else: tex[k].update(im)
# The fifteen letters, five rows of three.
var GLYPHS: PackedInt32Array = letters()
static func letters() -> PackedInt32Array:
	var o := PackedInt32Array()
	for g in ["#.####.#..#..#.", "###..#.#.#..###", ".#.#.##.#####..", "#..##.#.#.##..#", "####..##...###.", "#.#.#..#.#.##.#", ".###..#.##...##", "#.##.####..#..#", ".#.###.#.#.##.#", "##...#.#...###.", "#..#.#####.#..#", "####.#..#.#.#..", ".#..#.####.####", "#.###.#..##.#.#", "..#.###.###.#.."]:
		var v := 0
		for i in 15: v |= (1 << i) if g[i] == "#" else 0
		o.append(v)
	return o

func fill(n: MultiMeshInstance2D, b: PackedByteArray) -> void:
	var c := b.size() / 64; var mm := n.multimesh
	if c > mm.instance_count or mm.instance_count == 0: mm.instance_count = maxi(1024, int(c * 1.4))
	mm.visible_instance_count = c
	if c == 0: return
	b.resize(mm.instance_count * 64); mm.buffer = b.to_float32_array()

func zoom() -> float: return ZOOMS[zoom_i]
var mouse_at := Vector2.ZERO
func _input(e: InputEvent) -> void: if e is InputEventMouse: mouse_at = e.position
func mouse_world() -> Vector2: return (mouse_at - get_viewport_rect().size / 2) / zoom() + cam
func tile_at(p: Vector2) -> Vector2i: return Vector2i((p / 8).floor())

func _process(dt: float) -> void:
	clock += dt; var view := get_viewport_rect().size
	if past < 0 and speed_i > 0:
		var n := int(sim.cmd("run %f %f" % [minf(dt, 0.25) * SPEEDS[speed_i], 26.0 if speed_i == SPEEDS.size() - 1 else 12.0])); ran += n
	ran_since += dt
	if ran_since > 0.5: real_speed = ran * 0.1 / ran_since; ran = 0; ran_since = 0
	var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down")); if not hud.typing(): k += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if k != Vector2.ZERO and not hud.typing(): cam_to += k.limit_length() * 900 * dt / zoom(); wander = false; hud.follow = false
	if wander: roam(dt)
	var half := view / zoom() / 2; var full := size * 8.0
	for i in 2: cam_to[i] = full / 2 if half[i] * 2 > full + 200 else clampf(cam_to[i], half[i] - 100, full - half[i] + 100)
	cam = cam.lerp(cam_to, 1 - exp(-dt * (2.0 if wander else 14.0))); if drag: cam = cam_to
	var z := zoom(); world.scale = Vector2(z, z); world.position = (view / 2 - cam * z).round()
	ground_wait -= dt; if ground_wait <= 0: ground_wait = 0.1; update_ground()
	var m: ShaderMaterial = ground.material; m.set_shader_parameter("t", clock); m.set_shader_parameter("peoples", move_toward(float(m.get_shader_parameter("peoples")) if m.get_shader_parameter("peoples") != null else 0.0, float(peoples), dt * 4))
	if past < 0:
		sim.cmd("look %d %d %d" % [int(deeds and zoom() >= 3.0), hud.unit_at.x, hud.unit_at.y]); var a := ((cam - half) / 8).floor(); var b := ((cam + half) / 8).ceil(); fill(sprites, sim.buf("sprites %d %d %d %d %f" % [a.x, a.y, b.x, b.y, clock])); fill(glow, sim.buf("glow"))
	if brush != "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and hud.BRUSH_PAINTS.has(brush) and not hud.over_ui(): brush_wait -= dt; if brush_wait <= 0: brush_wait = 0.12; use_brush()
	ring.queue_redraw(); save_wait -= dt
	if save_wait <= 0: save_wait = 120; if not test.has("seed"): save()

func roam(dt: float) -> void:                # the camera goes where something has just happened
	wander_wait -= dt; if wander_wait > 0: return
	for e in JSON.parse_string(sim.cmd("events 12")):
		if e.t > wander_seen and int(e.kind) != 8: wander_seen = e.t; cam_to = Vector2(e.x, e.y) * 8; wander_wait = 9; return
	wander_wait = 1
func use_brush() -> void: var t := tile_at(mouse_world()); sim.cmd("god %s %d %d %f" % [brush, t.x, t.y, brush_r])
func draw_ring() -> void:
	if brush == "" or hud.over_ui(): 
		if hud.focus_at != Vector2i(-1, -1): ring.draw_rect(Rect2(Vector2(hud.focus_at) * 8 - Vector2(1, 1), Vector2(10, 10)), Color("e8e6ff"), false, 1.0)
		return
	ring.draw_arc(Vector2(tile_at(mouse_world())) * 8 + Vector2(4, 4), maxf(brush_r, 0.7) * 8, 0, TAU, 40, Color("ffe03a"), 1.0)
func set_speed(i: int) -> void:
	speed_i = clampi(i, 0, SPEEDS.size() - 1); hud.refresh(true)
	if speed_i > 0: last_speed = speed_i
func set_zoom(i: int, at: Vector2) -> void:
	i = clampi(i, 0, ZOOMS.size() - 1); if i == zoom_i: return
	var before := (at - get_viewport_rect().size / 2) / zoom() + cam; zoom_i = i; cam = before - (at - get_viewport_rect().size / 2) / zoom(); cam_to = cam
func go(x: float, y: float) -> void: cam_to = Vector2(x, y) * 8 + Vector2(4, 4); wander = false
func show_past(i: int) -> void:              # -1 is now
	past = i; past_view.visible = i >= 0; sprites.visible = i < 0; glow.visible = i < 0
	if i < 0: return
	var im := Image.create_from_data(size, size, false, Image.FORMAT_R8, sim.buf("snap %d" % i)); past_tex = ImageTexture.create_from_image(im); var m: ShaderMaterial = past_view.material; m.set_shader_parameter("snap", past_tex)
	m.set_shader_parameter("land", colours(EcoWords.LAND_RGB)); m.set_shader_parameter("who", colours(EcoWords.KIND_RGB))
static func colours(a: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in 8: var c: Color = a[mini(i, a.size() - 1)]; o.append(Vector3(c.r, c.g, c.b))
	return o

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: set_zoom(zoom_i + 1, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: set_zoom(zoom_i - 1, e.position)
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] or (e.button_index == MOUSE_BUTTON_LEFT and brush == ""):
			if e.pressed: drag = true; dragged = false; drag_from = e.position
			else:
				drag = false
				if not dragged and e.button_index == MOUSE_BUTTON_LEFT: hud.click(mouse_world() / 8)
				elif not dragged: brush = ""; hud.refresh(true)
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed: use_brush(); brush_wait = 0.2
	elif e is InputEventMouseMotion and drag:
		if e.position.distance_to(drag_from) > 5: dragged = true
		if dragged: cam_to = cam - e.relative / zoom(); wander = false; hud.follow = false
	elif e is InputEventKey and e.pressed and not hud.typing():
		match e.keycode:
			KEY_SPACE: set_speed(0 if speed_i > 0 else last_speed)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: set_speed(speed_i + 1)
			KEY_MINUS, KEY_KP_SUBTRACT: set_speed(speed_i - 1)
			KEY_BRACKETLEFT: brush_r = maxf(0, brush_r - 1)
			KEY_BRACKETRIGHT: brush_r = minf(12, brush_r + 1)
			KEY_P: peoples = not peoples; hud.refresh(true)
			KEY_C: wander = not wander; wander_wait = 0; wander_seen = -1; hud.refresh(true)
			KEY_T: deeds = not deeds; hud.refresh(true)
			KEY_H, KEY_TAB: hud.toggle()
			KEY_G: hud.toggle_hand()
			KEY_R: hud.replay()
			KEY_F1: hud.help()
			KEY_F5: hud.toast("Saved" if save() else "Could not save")
			KEY_F11: var w := get_window(); w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_ESCAPE: brush = ""; hud.close_cards()

func run_test() -> void:                     # -- --seed=3 --minutes=60 --shot=out.png [--x --y --zoom --peoples --past=5 --inspect=x,y]
	speed_i = 0; hud.first = false; var until := float(test.get("minutes", "0")) * 60
	while float(sim.cmd("time")) < until: sim.cmd("run 60 200"); await get_tree().process_frame
	if test.has("find"):
		var best := {}; var tries := 0
		while tries < 900 and not JSON.parse_string(sim.cmd("colonies")).any(func(c): return int(c.kind) == int(test.find) and int(c.tier) >= int(test.get("tier", "1"))): sim.cmd("run 2 200"); tries += 1
		for c in JSON.parse_string(sim.cmd("colonies")): if int(c.kind) == int(test.find) and (best.is_empty() or c.area > best.area or c.tier > best.tier): best = c
		if not best.is_empty():
			cam = Vector2(best.x, best.y) * 8; cam_to = cam
			if test.has("card"): hud.show_colony(int(best.id))
	peoples = test.has("peoples"); speed_i = 1; hud.refresh(true)
	if test.has("unit"):                     # --unit=8 : find one of these, go to it and open its card
		var got := {}; for n in 400:
			for y in range(0, size, 3):
				for x in range(0, size, 3):
					var q: Dictionary = JSON.parse_string(sim.cmd("pick %d %d" % [x, y])); if not q.is_empty() and int(q.k) == int(test.unit) and (not test.has("do") or int(q.do) == int(test.do)): got = q; break
				if not got.is_empty(): break
			if not got.is_empty(): break
			sim.cmd("run 5 200")
		if not got.is_empty(): cam = Vector2(got.x, got.y); cam_to = cam; hud.show_unit(got)
	if test.has("inspect"): var q: PackedStringArray = str(test.inspect).split(","); hud.inspect(Vector2i(int(q[0]), int(q[1])))
	if test.has("nohud"): hud.toggle()
	for i in 40: await get_tree().process_frame
	if test.has("past"): show_past(int(test.past)); 
	if test.has("fps"): 
		speed_i = int(test.fps); var t0 := Time.get_ticks_msec(); for i in 120: await get_tree().process_frame
		print("120 frames in ", Time.get_ticks_msec() - t0, " ms, speed ", real_speed, "x")
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(test.shot); print(sim.cmd("stats")); get_tree().quit()
