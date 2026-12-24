# Everything written over the world: time and speed, the peoples, the chronicle, the long
# graph you can scrub back through, the card for whatever you click, and the player's hand.
extends CanvasLayer
const BRUSHES := [["", "Look"], ["water", "Water"], ["land", "Raise land"], ["grow", "Grow"], ["dry", "Dry"], ["smooth", "Smooth"], ["strike", "Strike"], ["wake", "Wake the deep"], ["fish", "Fish"], ["clan", "Orc flag"], ["orb", "Orb"], ["web", "Mushroom ring"], ["reef", "Crabs"]]
const BRUSH_PAINTS := ["water", "land", "grow", "dry", "smooth"]
var game: Node2D; var first := true; var root: Control; var theme_: Theme; var wait := 0.0; var graph_wait := 0.0
var clock: Label; var speeds: Array[Button] = []; var view_btn: Button; var wander_btn: Button; var list: VBoxContainer; var land_bar: Control; var story: VBoxContainer; var graph: Control; var graph_note: Label
var card: PanelContainer; var card_box: VBoxContainer; var hand: PanelContainer; var hand_btns := {}; var toast_l: Label; var toast_t := 0.0; var help_p: PanelContainer; var seed_box: LineEdit
var rows: Array = []; var stats := {}; var focus_at := Vector2i(-1, -1); var shown := 0; var replaying := false; var replay_t := 0.0; var pick := -1; var last_top := ""; var filter := 0; var list_key := ""
var unit_at := Vector2i(-1, 0); var hover: PanelContainer; var hover_box: VBoxContainer; var still := 0.0; var last_mouse := Vector2.ZERO; var deed_btn: Button; var italic: FontVariation; var follow := false; var moved := false
const BRUSH_TIPS := {"": "Click to ask, drag to move.", "water": "Dig ground into water, or water deeper.\n\nThen the land was split with water.", "land": "Raise land out of the sea.\n\nHe molded the Earth from mud.", "grow": "Wake the roots.", "dry": "Parch the ground until it is desert.", "smooth": "Polish it flat.\n\nSomebody round will thank you.", "strike": "Hurt everything here.\n\nThey will explain it to each other for years.", "wake": "Shout into deep water.\n\nYou were told it was sleeping.", "fish": "A dozen fish.", "clan": "Plant an orc flag.", "orb": "Hang an orb over dry land.", "web": "Set down one mushroom ring and two tenders.", "reef": "Three crabs, looking for somewhere to divide."}

func box(bg := Color("0d0b1ae0"), edge := Color("2e2a5c"), pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge; s.set_border_width_all(1); s.set_content_margin_all(pad); return s
func make_theme() -> void:
	theme_ = Theme.new(); theme_.default_font_size = 14; theme_.set_stylebox("panel", "PanelContainer", box())
	for st in [["normal", "1f1a3a", "2e2a5c"], ["hover", "2e2a5c", "8a8fc4"], ["pressed", "4a4e8c", "00e5ff"], ["hover_pressed", "4a4e8c", "00e5ff"], ["disabled", "0d0b1a", "1f1a3a"]]: theme_.set_stylebox(st[0], "Button", box(Color(st[1]), Color(st[2]), 5))
	theme_.set_stylebox("focus", "Button", StyleBoxEmpty.new()); theme_.set_color("font_color", "Button", Color("c8caf0")); theme_.set_color("font_pressed_color", "Button", Color("ffffff")); theme_.set_color("font_color", "Label", Color("d6d8f5")); theme_.set_constant("separation", "VBoxContainer", 3); theme_.set_constant("separation", "HBoxContainer", 4)
func panel(parent: Control, preset: int, off: Rect2) -> PanelContainer:
	var p := PanelContainer.new(); parent.add_child(p); p.set_anchors_preset(preset); p.offset_left = off.position.x; p.offset_top = off.position.y; p.offset_right = off.size.x; p.offset_bottom = off.size.y; return p
func label(parent: Node, text: String, col := Color("d6d8f5"), fs := 14, wrap := false) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_color_override("font_color", col); l.add_theme_font_size_override("font_size", fs); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 60
	parent.add_child(l); return l
func button(parent: Node, text: String, f: Callable, tip := "", toggle_ := false) -> Button:
	var b := Button.new(); b.text = text; b.tooltip_text = tip; b.toggle_mode = toggle_; b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(f); parent.add_child(b); return b

func _ready() -> void:
	make_theme(); root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = theme_; add_child(root)
	var top := panel(root, Control.PRESET_TOP_LEFT, Rect2(10, 10, 10, 10)); var h := HBoxContainer.new(); top.add_child(h); clock = label(h, "", Color("ffe03a"), 15); clock.custom_minimum_size.x = 190
	for i in 6: speeds.append(button(h, ["II", "1x", "4x", "16x", "64x", "Max"][i], func(): stop_past(); game.set_speed(i), ["Pause (Space)", "Slow enough to watch one orc think", "", "", "", "As fast as this computer can go"][i], true))
	view_btn = button(h, "Peoples", func(): game.peoples = not game.peoples; refresh(true), "Colour the map by who holds it (P)", true)
	wander_btn = button(h, "Wander", func(): game.wander = not game.wander; game.wander_wait = 0; game.wander_seen = -1; refresh(true), "The camera goes where things happen (C)\n\nSomeone has to have seen it.", true)
	deed_btn = button(h, "Deeds", func(): game.deeds = not game.deeds; refresh(true), "Icons over units for what they are doing (T).\nRed: harm. Yellow: gathering. Orange: building. White: writing.\nGreen: growing. Blue: water. Violet: stillness.\nA square opening in the colour means it is done.", true)
	button(h, "Hand", toggle_hand, "Reach into the world (G)\n\nThe one thing that may break the rules."); button(h, "New world", ask_new, ""); button(h, "Help", help, "F1")
	var right := panel(root, Control.PRESET_RIGHT_WIDE, Rect2(-290, 10, -10, -150)); var rv := VBoxContainer.new(); right.add_child(rv); label(rv, "The peoples", Color("8a8fc4"), 13); land_bar = Control.new(); land_bar.custom_minimum_size.y = 14; land_bar.draw.connect(draw_land); land_bar.tooltip_text = "What the world is made of right now"; rv.add_child(land_bar)
	var fh := HBoxContainer.new(); rv.add_child(fh)
	for i in 6: button(fh, ["All", "Orc", "Orb", "Ves", "Dre", "Kith"][i], func(): filter = i; refresh(true), "", false).add_theme_color_override("font_color", EcoWords.KIND_RGB[i] if i and i != 4 else Color("8a8fc4"))
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; rv.add_child(sc); list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(list)
	label(rv, "The chronicle", Color("8a8fc4"), 13); var s2 := ScrollContainer.new(); s2.size_flags_vertical = Control.SIZE_EXPAND_FILL; s2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; rv.add_child(s2); story = VBoxContainer.new(); story.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s2.add_child(story)
	var bot := panel(root, Control.PRESET_BOTTOM_WIDE, Rect2(10, -140, -10, -10)); var bv := VBoxContainer.new(); bot.add_child(bv); var bh := HBoxContainer.new(); bv.add_child(bh); graph_note = label(bh, "", Color("8a8fc4"), 13); graph_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(bh, "How did we get here?", replay, "Play the whole history of this world (R)\n\nNobody planned it. It is all written down anyway."); button(bh, "Now", stop_past, "Back to the present")
	graph = Control.new(); graph.size_flags_vertical = Control.SIZE_EXPAND_FILL; graph.mouse_filter = Control.MOUSE_FILTER_STOP; graph.draw.connect(draw_graph); graph.gui_input.connect(graph_input); graph.tooltip_text = "Who held the world, from its beginning to now. Click or drag to see an older map."; bv.add_child(graph)
	hand = panel(root, Control.PRESET_TOP_LEFT, Rect2(10, 58, 10, 10)); var hv := VBoxContainer.new(); hand.add_child(hv); label(hv, "Your hand", Color("ffe03a"), 13)
	for b in BRUSHES: var bb := button(hv, b[1], func(): game.brush = b[0]; refresh(true), BRUSH_TIPS[b[0]], true); bb.alignment = HORIZONTAL_ALIGNMENT_LEFT; hand_btns[b[0]] = bb
	label(hv, "[ ] size", Color("8a8fc4"), 12); hand.visible = false
	card = panel(root, Control.PRESET_BOTTOM_LEFT, Rect2(10, -160, 350, -150)); card.grow_vertical = Control.GROW_DIRECTION_BEGIN; card_box = VBoxContainer.new(); card.add_child(card_box); card.visible = false
	hover = PanelContainer.new(); root.add_child(hover); hover.mouse_filter = Control.MOUSE_FILTER_IGNORE; hover_box = VBoxContainer.new(); hover_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; hover_box.custom_minimum_size.x = 250; hover.add_child(hover_box); hover.visible = false
	toast_l = label(root, "", Color("ffffff"), 18); toast_l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; toast_l.offset_top = 64; toast_l.add_theme_constant_override("outline_size", 6); toast_l.add_theme_color_override("font_outline_color", Color("0d0b1a"))

# The last line of a card or a tooltip, set apart from anything you need to know.
func flavor(parent: Node, text: String) -> void:
	if text == "": return
	if italic == null: italic = FontVariation.new(); italic.base_font = ThemeDB.fallback_font; italic.variation_transform = Transform2D(Vector2(1, 0.18), Vector2(0, 1), Vector2.ZERO)
	var gap := Control.new(); gap.custom_minimum_size.y = 2; gap.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(gap); label(parent, text, Color("9d9ff0"), 13, true).add_theme_font_override("font", italic)
func hovering(dt: float) -> void:            # rest the pointer on anything to be told what it is
	if game.mouse_at.distance_to(last_mouse) > 3: last_mouse = game.mouse_at; still = 0; hover.visible = false; moved = true
	if hover.visible: hover.reset_size(); place_hover()
	still += dt; if hover.visible and (still > 1.0 or over_ui()): hover.visible = false; still = 0.45   # look again: the world moves under the pointer
	if not moved or still < 0.45 or hover.visible or over_ui() or game.drag or game.past >= 0 or not root.visible or help_p: return
	var p: Vector2 = game.mouse_world() / 8; var u: Dictionary = JSON.parse_string(game.sim.cmd("pick %f %f" % [p.x, p.y])); clear(hover_box)
	if not u.is_empty():
		label(hover_box, unit_title(u), tint(u), 15); label(hover_box, EcoWords.doing(u) + ".", Color("d6d8f5"), 13, true); flavor(hover_box, EcoWords.flavor_unit(u))
	else:
		var i: Dictionary = JSON.parse_string(game.sim.cmd("info %d %d" % [floori(p.x), floori(p.y)])); if i.is_empty(): return
		label(hover_box, EcoWords.tile_name(i), Color("ffffff"), 15)
		if i.has("owner"): label(hover_box, "of " + i.owner.name, tint(i), 13)
		if int(i.hue): label(hover_box, EcoWords.HUE_DOES[int(i.hue)], EcoWords.HUE_RGB[int(i.hue)], 13, true)
		if int(i.land) == 0 and i.quiet > 0.1: label(hover_box, "Nothing has stirred here for a long time." if i.quiet < 1 else "So still that a sleeper may die dreaming.", Color("c9a8ff"), 13, true)
		elif int(i.land) < 2 and i.noise > 0.3: label(hover_box, "The deep is restless here." if i.noise < 0.75 else "Something below is about to wake.", Color("8ab8ff"), 13, true)
		flavor(hover_box, EcoWords.flavor_tile(i))
	hover.visible = true; still = 0.45; hover.reset_size(); place_hover()
func place_hover() -> void: var v := root.size; var at: Vector2 = game.mouse_at + Vector2(16, 18); hover.position = Vector2(minf(at.x, v.x - 280), at.y if at.y + hover.size.y + 8 < v.y else game.mouse_at.y - hover.size.y - 10)
func tint(u: Dictionary) -> Color: return Color.hex(int(u.owner.rgb) * 256 + 255).lerp(Color.WHITE, 0.3) if u.has("owner") else Color("ffffff")
func unit_title(u: Dictionary) -> String: return u.owner.name if int(u.k) == 8 else "%s of %s" % [EcoWords.UNIT[int(u.k)], u.owner.name] if u.has("owner") else EcoWords.UNIT[int(u.k)]
func click(p: Vector2) -> void:              # whatever stands there; failing that, the ground
	hover.visible = false; still = -1; var u: Dictionary = JSON.parse_string(game.sim.cmd("pick %f %f" % [p.x, p.y]))
	if u.is_empty(): unit_at = Vector2i(-1, 0); follow = false; inspect(Vector2i(p.floor()))
	else: show_unit(u)
func show_unit(u: Dictionary) -> void:
	shown = 0; focus_at = Vector2i(-1, -1); unit_at = Vector2i(int(u.i), int(u.uid)); open_card(); close_row(unit_title(u), tint(u))
	if int(u.k) == 8: label(card_box, "Dreamer \u00b7 " + EcoWords.TIER[4][clampi(int(u.owner.tier), 1, 3)], Color("8a8fc4"), 13)
	var a := label(card_box, "", Color("ffe03a"), 14, true); a.name = "act"; var l := label(card_box, "", Color("d6d8f5"), 13, true); l.name = "how"; var li := label(card_box, "", Color("ffffff"), 13, true); li.name = "lit"
	var h := HBoxContainer.new(); card_box.add_child(h); var fb := button(h, "Follow", func(): follow = not follow, "Keep the camera on it", true); fb.set_pressed_no_signal(follow)
	if u.has("owner"): var id := int(u.owner.id); button(h, "%s (%s)" % [u.owner.name, EcoWords.title(u.owner)], func(): show_colony(id)).add_theme_color_override("font_color", tint(u))
	flavor(card_box, EcoWords.flavor_unit(u)); fill_unit(u)
func fill_unit(u: Dictionary) -> void:
	var a: Label = card_box.get_node_or_null("act"); if a == null: return
	if u.is_empty(): a.text = "It is gone."; card_box.get_node("how").text = ""; card_box.get_node("lit").text = ""; unit_at = Vector2i(-1, 0); follow = false; return
	a.text = EcoWords.doing(u); card_box.get_node("how").text = EcoWords.condition(u); var li: Label = card_box.get_node("lit"); li.visible = int(u.hue) > 0; li.text = EcoWords.HUE_DOES[int(u.hue)]; li.add_theme_color_override("font_color", EcoWords.HUE_RGB[int(u.hue)])
func watch_unit() -> void:
	if unit_at.x < 0 or not card.visible: return
	var u: Dictionary = JSON.parse_string(game.sim.cmd("unit %d %d" % [unit_at.x, unit_at.y])); fill_unit(u)
	if follow and not u.is_empty(): game.cam_to = Vector2(u.x, u.y); game.wander = false

func typing() -> bool: return seed_box != null and is_instance_valid(seed_box) and seed_box.has_focus()
func over_ui() -> bool: var c := get_viewport().gui_get_hovered_control(); return c != null and c != root
func toggle() -> void: root.visible = not root.visible
func toggle_hand() -> void: hand.visible = not hand.visible; game.brush = game.brush if hand.visible else ""; refresh(true)
func toast(t: String) -> void: toast_l.text = t; toast_t = 4
func close_cards() -> void:
	card.visible = false; shown = 0; focus_at = Vector2i(-1, -1); unit_at = Vector2i(-1, 0); follow = false
	if help_p: help_p.queue_free(); help_p = null
	refresh(true)
func clear(n: Node) -> void: for c in n.get_children(): n.remove_child(c); c.queue_free()

func _process(dt: float) -> void:
	if first and game.sim: first = false; if game.clock < 5 and float(game.sim.cmd("time")) < 5: help()
	hovering(dt); watch_unit(); toast_t -= dt; toast_l.modulate.a = clampf(toast_t, 0, 1); wait -= dt; graph_wait -= dt
	if wait <= 0: wait = 0.5; refresh()
	if graph_wait <= 0: graph_wait = 3.0; var g = JSON.parse_string(game.sim.cmd("graph")); rows = g if g else []; graph.queue_redraw()
	if replaying:
		replay_t += dt * maxf(8, rows.size() / 25.0); if int(replay_t) >= rows.size(): stop_past()
		elif int(replay_t) != pick: see(int(replay_t))

func refresh(now := false) -> void:
	if clock == null: return
	var st = JSON.parse_string(game.sim.cmd("stats")); if st == null: return
	stats = st; var sp: float = game.real_speed; clock.text = "%s   %s" % [EcoWords.span(st.t), "paused" if game.speed_i == 0 else "%.0fx" % sp]; clock.tooltip_text = "World %d" % st.seed
	for i in 6: speeds[i].set_pressed_no_signal(i == game.speed_i)
	view_btn.set_pressed_no_signal(game.peoples); wander_btn.set_pressed_no_signal(game.wander); deed_btn.set_pressed_no_signal(game.deeds); for b in hand_btns: hand_btns[b].set_pressed_no_signal(game.brush == b)
	land_bar.queue_redraw(); fill_list(now); fill_story(now)
	if shown and card.visible: fill_colony_live()
	if game.past < 0: graph_note.text = "Who held the world, from its beginning to now  ·  %d changes of ground" % st.changes

func draw_land() -> void:
	if stats.is_empty(): return
	var x := 0.0; var tot := 0.0; for v in stats.land: tot += v
	for i in 7: var w: float = stats.land[i] / tot * land_bar.size.x; land_bar.draw_rect(Rect2(x, 2, w, 10), EcoWords.LAND_RGB[i]); x += w

func fill_list(now: bool) -> void:
	var cs: Array = JSON.parse_string(game.sim.cmd("colonies")); cs = cs.filter(func(c): return (filter == 0 and (int(c.tier) > 1 or c.area > 6 or int(c.kind) == 1)) or int(c.kind) == filter)
	cs.sort_custom(func(a, b): return weight(a) > weight(b)); cs = cs.slice(0, 40); var key := ""; for c in cs: key += "%d.%d.%d " % [c.id, c.tier, c.path]
	if key == list_key and not now:
		for i in cs.size(): if i < list.get_child_count(): list.get_child(i).get_node("n").text = size_of(cs[i])
		return
	list_key = key; clear(list)
	for c in cs:
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.y = 38; b.tooltip_text = "Go there"; var id := int(c.id); b.pressed.connect(func(): var q: Dictionary = JSON.parse_string(game.sim.cmd("colony %d" % id)); game.go(q.x, q.y); show_colony(id)); list.add_child(b)
		var sw := ColorRect.new(); sw.color = Color.hex(int(c.rgb) * 256 + 255); sw.position = Vector2(4, 5); sw.size = Vector2(5, 28); sw.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(sw)
		var n := label(b, c.name, Color("ffffff"), 14); n.position = Vector2(16, 0); n.size.x = 180; n.clip_text = true; var d := label(b, EcoWords.title(c), Color("8a8fc4"), 11); d.position = Vector2(16, 19)
		var s := label(b, size_of(c), Color("c8caf0"), 13); s.name = "n"; s.set_anchors_preset(Control.PRESET_TOP_RIGHT); s.offset_left = -78; s.offset_right = -8; s.offset_top = 1; s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
func weight(c: Dictionary) -> float: return c.area * (14.0 if int(c.kind) == 5 else 2.0 if int(c.kind) == 3 else 1.0) + 150.0 * (int(c.tier) if int(c.kind) == 4 else 0)
func size_of(c: Dictionary) -> String: 
	match int(c.kind):
		5: return "%d rings" % c.area
		3: return "%d coral" % c.area
		4: return "%d killed" % c.kills if c.kills else "awake"
	return "%d tiles" % c.area

func fill_story(now: bool) -> void:
	var ev: Array = JSON.parse_string(game.sim.cmd("events 45")); var key := "%s%s%d" % [ev[0].t, ev[0].text, ev.size()] if ev.size() else ""
	if key == last_top and not now: return
	last_top = key; clear(story)
	for e in ev:
		var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.add_theme_font_size_override("font_size", 12); b.text = "%s  %s" % [EcoWords.span(e.t), e.text]
		var col: Color = EcoWords.KIND_RGB[int(e.who)] if int(e.who) != 4 else Color("9d9ff0"); if int(e.kind) == 2: col = col.lerp(Color("6a6c90"), 0.6)
		b.add_theme_color_override("font_color", col.lerp(Color("e8e6ff"), 0.35)); b.pressed.connect(func(): stop_past(); game.go(e.x, e.y)); story.add_child(b)

func open_card() -> void: clear(card_box); card.visible = true; card.offset_top = -160
func close_row(title: String, col: Color) -> void:
	var h := HBoxContainer.new(); card_box.add_child(h); var l := label(h, title, col, 17); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; button(h, "x", close_cards)
func inspect(t: Vector2i) -> void:
	var i: Dictionary = JSON.parse_string(game.sim.cmd("info %d %d" % [t.x, t.y])); if i.is_empty(): return
	shown = 0; focus_at = t; open_card(); close_row(EcoWords.tile_name(i), Color("ffffff")); if int(i.thing): label(card_box, "on " + EcoWords.LAND[int(i.land)], Color("8a8fc4"), 13);
	var bits: Array[String] = []
	if int(i.mark): bits.append("A letter is cut into it" + (", glowing %s." % EcoWords.HUE[int(i.ink)] if int(i.ink) else ", and it has no light."))
	if int(i.hue): bits.append(EcoWords.HUE_DOES[int(i.hue)])
	if int(i.land) == 0 and i.quiet > 0.1: bits.append("Nothing has stirred here for a long time." if i.quiet < 1 else "It is so still that a sleeper may die dreaming.")
	if i.flood > 0.05: bits.append("Water is rising through it.")
	if i.arid > 0.4 and i.land > 2: bits.append("The soil has forgotten how to hold water.")
	if i.noise > 0.3 and i.land < 2: bits.append("The deep is restless here." if i.noise < 0.75 else "Something below is about to wake.")
	if bits.size(): label(card_box, " ".join(bits), Color("d6d8f5"), 13, true)
	label(card_box, "How it came to be this", Color("8a8fc4"), 12); var now: float = stats.t; var hs: Array = i.hist
	for k in hs.size(): var before: int = int(hs[k + 1].land) if k + 1 < hs.size() else int(i.born) if hs.size() < 4 else int(hs[k].land); label(card_box, "%s ago: %s, %s" % [EcoWords.span(now - hs[k].t), EcoWords.LAND[int(hs[k].land)], EcoWords.cause(before, int(hs[k].land), int(hs[k].kind), hs[k].name)], Color("e8e6ff"), 13, true)
	if hs.size() < 4: label(card_box, "In the beginning: %s" % EcoWords.LAND[int(i.born)], Color("e8e6ff"), 13, true)
	if i.near.size(): 
		label(card_box, "Nearby", Color("8a8fc4"), 12); for e in i.near.slice(0, 4): label(card_box, "%s ago: %s" % [EcoWords.span(now - e.t), e.text], Color("b8baf0"), 12, true)
	if i.has("owner"): var o: Dictionary = i.owner; button(card_box, "%s (%s)" % [o.name, EcoWords.title(o)], func(): show_colony(int(o.id))).add_theme_color_override("font_color", Color.hex(int(o.rgb) * 256 + 255).lerp(Color.WHITE, 0.3))
	flavor(card_box, EcoWords.flavor_tile(i))

func show_colony(id: int) -> void:
	var c: Dictionary = JSON.parse_string(game.sim.cmd("colony %d" % id)); if c.is_empty(): return
	shown = id; focus_at = Vector2i(-1, -1); unit_at = Vector2i(-1, 0); follow = false; open_card(); close_row(c.name, Color.hex(int(c.rgb) * 256 + 255).lerp(Color.WHITE, 0.25)); label(card_box, EcoWords.title(c), Color("8a8fc4"), 13); label(card_box, "\"" + EcoWords.BELIEF[int(c.kind)] + "\"", Color("e8e6ff"), 13, true); var l := label(card_box, "", Color("d6d8f5"), 13, true); l.name = "live"
	if int(c.parent): var p: Dictionary = JSON.parse_string(game.sim.cmd("colony %d" % int(c.parent))); label(card_box, "Came from " + p.name, Color("b8baf0"), 12)
	if c.alive:
		label(card_box, "Temperament (yours to change)", Color("8a8fc4"), 12); var g := GridContainer.new(); g.columns = 2; card_box.add_child(g)
		for j in 6:
			var lb := label(g, EcoWords.POLICY[j], Color("c8caf0"), 12); lb.custom_minimum_size.x = 100; var s := HSlider.new(); s.min_value = 0.3; s.max_value = 2.5; s.step = 0.05; s.value = c.pol[j]; s.custom_minimum_size = Vector2(190, 16); s.focus_mode = Control.FOCUS_NONE; s.value_changed.connect(func(v): game.sim.cmd("policy %d %d %f" % [id, j, v])); g.add_child(s)
	flavor(card_box, EcoWords.flavor_colony(c)); fill_colony_live()
func fill_colony_live() -> void:
	var l: Label = card_box.get_node_or_null("live"); if l == null: return
	var c: Dictionary = JSON.parse_string(game.sim.cmd("colony %d" % shown)); var s := "%s old, %d strong, %s (most ever: %d)." % [EcoWords.span((stats.t if c.alive else c.died) - c.born), c.pop, size_of(c), c.peak]
	if not c.alive: s = "Gone. It " + c.end + ", %s ago." % EcoWords.span(stats.t - c.died)
	else:
		match int(c.kind):
			1: s += " %d logs. %s" % [c.store, "Starving." if c.food <= 0 else "Food for %s." % EcoWords.span(c.food / maxf(1, c.pop))] + writes(c)
			2: s += " Momentum %d." % c.store
			5: s += " Sap %d." % c.store
			3: s += (" Hostile to its kin." if int(c.flag) else "") + (" It holds %s asleep; its fold is %d%% closed." % [c.held, roundi(c.hold * 100)] if c.hold >= 0 else "")
			4: s = "Awake for %s. Killed %d." % [EcoWords.span(stats.t - c.born), c.kills]
	if c.kills and int(c.kind) != 4: s += " Killed %d." % c.kills
	l.text = s

func writes(c: Dictionary) -> String:         # which colour its letters are coming out in
	var w := [float(c.war), float(c.growth), float(c.water)]; var m: float = w.max(); if m < 3: return " Its letters are still dark: it has not lived through enough."
	return " It writes mostly in %s: it remembers %s." % [["red", "green", "blue"][w.find(m)], ["war", "growth", "water"][w.find(m)]]

# The long graph: share of the map held by each people, stacked, over the land beneath.
func draw_graph() -> void:
	var W := graph.size.x; var H := graph.size.y; graph.draw_rect(Rect2(0, 0, W, H), Color("0d0b1a")); if rows.size() < 2: return
	var t1: float = maxf(rows[-1][0], 1); var step := maxi(1, int(rows.size() / W * 1.5)); var order := [4, 3, 5, 1, 2]; var tot := 0.0; for k in 7: tot += rows[0][1 + k]
	var most := 1.0
	for r in rows: most = maxf(most, r[9] + r[10] + r[11] + r[12] + r[13])
	tot = minf(tot, most * 1.08)
	var prev: PackedVector2Array = []; var base := PackedFloat32Array(); var idx: Array[int] = []; for i in range(0, rows.size(), step): idx.append(i)
	base.resize(idx.size()); base.fill(0.0); (prev as PackedVector2Array).clear()
	for k in order:
		var up := PackedVector2Array(); var dn := PackedVector2Array(); var nb := PackedFloat32Array(); nb.resize(idx.size())
		for q in idx.size(): var r: Array = rows[idx[q]]; var x: float = r[0] / t1 * W; nb[q] = base[q] + r[8 + k] / tot; dn.append(Vector2(x, H - base[q] * H)); up.append(Vector2(x, H - nb[q] * H))
		for q in idx.size() - 1:
			var c: Color = EcoWords.KIND_RGB[k]; c = c.darkened(0.25); graph.draw_primitive(PackedVector2Array([dn[q], up[q], up[q + 1], dn[q + 1]]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		base = nb
	if pick >= 0 and pick < rows.size(): var x: float = rows[pick][0] / t1 * W; graph.draw_line(Vector2(x, 0), Vector2(x, H), Color("ffe03a"), 2)
func graph_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		replaying = false; if rows.is_empty(): return
		var t: float = clampf(e.position.x / graph.size.x, 0, 1) * rows[-1][0]; var b := 0; for i in rows.size(): if absf(rows[i][0] - t) < absf(rows[b][0] - t): b = i
		if e.position.x >= graph.size.x - 3: stop_past()
		else: see(b)
func see(i: int) -> void: pick = i; game.show_past(i); graph_note.text = "The world as it was at %s" % EcoWords.span(rows[i][0]); graph.queue_redraw()
func stop_past() -> void: if pick >= 0 or replaying: replaying = false; pick = -1; game.show_past(-1); graph.queue_redraw(); refresh(true)
func replay() -> void: 
	var g = JSON.parse_string(game.sim.cmd("graph")); rows = g if g else []; if rows.size() > 1: replaying = true; replay_t = 0; toast("How did we get here?")

func help() -> void:
	if help_p: help_p.queue_free(); help_p = null; return
	help_p = panel(root, Control.PRESET_CENTER, Rect2(-270, -250, 270, 250)); var v := VBoxContainer.new(); help_p.add_child(v); label(v, "A Thousand Terrains", Color("ffe03a"), 20)
	for s in ["Nothing here is waiting for you. Leave it running, come back, and ask how it got like this.", "Click any creature to see what it is doing and why. Click any ground to read how it came to be. Rest the pointer on anything for a short answer.", "Drag the graph at the bottom to see older maps; \"How did we get here?\" plays them all."]: label(v, s, Color("d6d8f5"), 14, true)
	for r in [["Drag, WASD, arrows", "move"], ["Wheel", "zoom"], ["Space, + and -", "pause, faster, slower"], ["P", "colour by people"], ["C", "wander: the camera follows events"], ["T", "deeds: icons for what everyone is doing"], ["R", "how did we get here?"], ["G", "your hand (the one thing that may break the rules)"], ["H", "hide all of this"], ["F5 / F11", "save now / full screen"]]: var h := HBoxContainer.new(); v.add_child(h); label(h, r[0], Color("00e5ff"), 13).custom_minimum_size.x = 170; label(h, r[1], Color("d6d8f5"), 13)
	label(v, "The world saves itself every two minutes and when you close it.", Color("8a8fc4"), 12); button(v, "Go and look", help)
func ask_new() -> void:
	open_card(); shown = 0; close_row("New world", Color("ffffff")); label(card_box, "This one ends. (Its save is overwritten.)", Color("ff8a1f"), 13, true); seed_box = LineEdit.new(); seed_box.text = str(randi() % 100000); seed_box.placeholder_text = "seed"; card_box.add_child(seed_box); button(card_box, "Begin", func(): var s := int(seed_box.text); close_cards(); stop_past(); game.new_world(s); game.save(); list_key = ""; rows = [])
