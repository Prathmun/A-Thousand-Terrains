# godot --path . --script tools/play_test.gd -- --seed=5 : a pretend player presses everything once.
extends SceneTree
var fails := 0
func check(what: String, ok: bool) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok: fails += 1
func frames(n: int) -> void:
	for i in n: await process_frame
func key(k: Key) -> void:
	for p in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = p; Input.parse_input_event(e); await frames(2)
func mouse(at: Vector2, b: MouseButton, down: bool) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; Input.parse_input_event(m); await frames(2)
	var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = b; e.pressed = down; Input.parse_input_event(e); await frames(2)
func click(at: Vector2, b := MOUSE_BUTTON_LEFT) -> void: await mouse(at, b, true); await mouse(at, b, false)
func _initialize() -> void:
	var g = load("res://ecology.tscn").instantiate(); root.add_child(g); await frames(10); var h = g.hud; h.close_cards()
	await key(KEY_EQUAL); check("+ speeds up", g.speed_i == 2); await key(KEY_SPACE); check("space pauses", g.speed_i == 0); var t0 = float(g.sim.cmd("time")); await frames(20); check("paused world stands still", float(g.sim.cmd("time")) == t0); await key(KEY_SPACE); check("space resumes at the same speed", g.speed_i == 2)
	g.set_speed(5); await frames(90); check("frames stay smooth at max (%d fps)" % int(Engine.get_frames_per_second()), Engine.get_frames_per_second() >= 25); check("max speed runs over 60x (got %.0fx)" % g.real_speed, g.real_speed > 60); g.set_speed(0)
	while float(g.sim.cmd("time")) < 1500: g.sim.cmd("run 20 200")
	var c: Vector2 = root.get_visible_rect().size / 2; await click(c); check("a click opens a card", h.card.visible and (h.focus_at != Vector2i(-1, -1) or h.unit_at.x >= 0)); h.close_cards()
	for kind in [1, 4, 5, 6, 9, 10]:          # every people's unit answers a click, with a line of its own
		var u := {}
		for n in 14300: var q: Dictionary = JSON.parse_string(g.sim.cmd("pick %d %d" % [40 + n % 110, 30 + n / 110 % 130])); if not q.is_empty() and int(q.k) == kind: u = q; break
		if u.is_empty(): print("      no ", EcoWords.UNIT[kind], " in this world yet"); continue
		g.cam = Vector2(u.x, u.y); g.cam_to = g.cam; await frames(2); await click(c); var last: Label = h.card_box.get_child(h.card_box.get_child_count() - 1); check("a click on a %s says what it is doing (%s; \"%s\")" % [EcoWords.UNIT[kind], h.card_box.get_node("act").text if h.unit_at.x >= 0 else "no card", last.text], h.unit_at.x >= 0 and h.card_box.get_node("act").text != "" and last.text != ""); h.close_cards()
	var mv := InputEventMouseMotion.new(); mv.position = c + Vector2(40, 30); mv.global_position = mv.position; Input.parse_input_event(mv); await create_timer(0.8).timeout; check("resting the pointer gives a tooltip (%d px tall)" % h.hover.size.y, h.hover.visible and h.hover.size.y < 220)
	await key(KEY_T); check("T hides the deeds", not g.deeds); await key(KEY_T)
	var z = g.zoom_i; await click(c, MOUSE_BUTTON_WHEEL_UP); check("the wheel zooms", g.zoom_i == z + 1); var c0: Vector2 = g.cam; await mouse(c, MOUSE_BUTTON_LEFT, true)
	for i in 5: var m := InputEventMouseMotion.new(); m.position = c - Vector2(20, 10) * (i + 1); m.global_position = m.position; m.relative = Vector2(-20, -10); m.button_mask = MOUSE_BUTTON_MASK_LEFT; Input.parse_input_event(m); await frames(2)
	await mouse(c - Vector2(100, 50), MOUSE_BUTTON_LEFT, false); check("dragging moves the camera", g.cam.distance_to(c0) > 8); check("a drag is not a click", not h.card.visible)
	await key(KEY_G); check("G shows the hand", h.hand.visible); g.brush = "water"; g.brush_r = 3; await frames(60); var tile: Vector2i = g.tile_at((c - root.get_visible_rect().size / 2) / g.zoom() + g.cam); await click(c); var i = JSON.parse_string(g.sim.cmd("info %d %d" % [tile.x, tile.y])); check("the hand makes water (%s, mouse %s, aimed %s, brush [%s])" % [EcoWords.LAND[int(i.land)], g.tile_at(g.mouse_world()), tile, g.brush], i.land <= 2); await key(KEY_ESCAPE); check("escape puts the hand down", g.brush == "")
	h.refresh(true); check("peoples are listed (%d)" % h.list.get_child_count(), h.list.get_child_count() > 0); check("the chronicle has lines (%d)" % h.story.get_child_count(), h.story.get_child_count() > 3)
	h.list.get_child(0).pressed.emit(); await frames(3); check("a people's card opens", h.shown > 0 and h.card.visible); g.sim.cmd("policy %d 2 2.5" % h.shown); check("a policy sticks", absf(JSON.parse_string(g.sim.cmd("colony %d" % h.shown)).pol[2] - 2.5) < .01)
	await key(KEY_R); await frames(20); check("the replay shows an old map", g.past >= 0 and g.past_view.visible); h.stop_past(); check("and comes back to now", g.past == -1 and not g.past_view.visible)
	await key(KEY_P); check("P colours by people", g.peoples); await key(KEY_C); await frames(5); check("C wanders", g.wander); await key(KEY_H); check("H hides the writing", not h.root.visible); await key(KEY_H); await key(KEY_F1); check("F1 shows help", h.help_p != null); h.close_cards()
	var p: String = ProjectSettings.globalize_path("user://play_test.sav"); var s0 = g.sim.cmd("stats"); check("saves", g.sim.cmd("save " + p) == "ok"); g.new_world(9); check("a new world is another world", g.sim.cmd("stats") != s0); check("loads", g.sim.cmd("load " + p) == "ok"); check("and is the same world again", g.sim.cmd("stats") == s0)
	var f := FileAccess.open(p, FileAccess.WRITE); f.store_string("not a world"); f.close(); check("a broken save is refused", g.sim.cmd("load " + p) == "bad"); check("and the world survives it", g.sim.cmd("stats") == s0); DirAccess.remove_absolute(p)
	print("%d failures" % fails); quit(fails)
