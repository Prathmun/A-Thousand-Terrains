// The bridge to Godot. One class, TerrainSim, with two methods:
//   cmd(String) -> String            "god water 20 30 4", "info 20 30" ... answers in JSON
//   buf(String) -> PackedByteArray   "ground", "sprites x0 y0 x1 y1 time", "glow", "snap 12"
// Written straight against Godot's C interface so the build needs nothing but this folder.
#include "gdextension_interface.h"
#include "draw.h"
#include <chrono>
#include <fstream>
#include <filesystem>
#include <sstream>
#include <array>
#define FN(type, name) static GDExtensionInterface##type name
FN(StringNewWithUtf8CharsAndLen, strNew); FN(StringToUtf8Chars, strUtf8); FN(StringNameNewWithLatin1Chars, nameNew); FN(PackedByteArrayOperatorIndex, bytesAt); FN(ObjectSetInstance, setInstance);
FN(ClassdbConstructObject3, construct); FN(ClassdbRegisterExtensionClass6, regClass); FN(ClassdbRegisterExtensionClassMethod, regMethod); FN(ClassdbUnregisterExtensionClass, unregClass);
FN(GetVariantFromTypeConstructor, varFrom); FN(GetVariantToTypeConstructor, varTo); FN(VariantGetPtrConstructor, ptrCtor); FN(VariantGetPtrDestructor, ptrDtor); FN(VariantGetPtrBuiltinMethod, ptrMethod);
static GDExtensionClassLibraryPtr lib; static GDExtensionPtrDestructor dStr, dBytes; static GDExtensionPtrConstructor cBytes; static GDExtensionPtrBuiltInMethod bytesResize; static GDExtensionVariantFromTypeConstructorFunc vStr, vBytes; static GDExtensionTypeFromVariantConstructorFunc strV;
typedef u64 GStr[1]; typedef u64 GName[1]; typedef u64 GBytes[2];

static bool setParam(Params &P, const std::string &n, float v) {
#define X(a, b, c) if (n == #a) { P.a = v; return true; }
	PARAMS(X)
#undef X
	return false;
}
static std::string esc(const std::string &s) { std::string o; for (char c : s) { if (c == '"' || c == '\\') o += '\\'; if ((u8)c >= 32) o += c; } return o; }
struct Sim {
	World w; Draw d; double acc = 0; float frac = 1; bool ready = false; std::vector<std::array<int, L_KINDS + C_KINDS>> tally; std::vector<float> tallyT;
	static std::string num(double v) { char b[40]; snprintf(b, sizeof b, "%.6g", v); return b; }
	std::string colony(int k) {
		const Colony &c = w.cs[k]; std::string s = "{\"id\":" + std::to_string(k) + ",\"kind\":" + std::to_string(c.kind) + ",\"name\":\"" + esc(c.name) + "\",\"rgb\":" + std::to_string(c.rgb) + ",\"alive\":" + (c.alive ? "true" : "false") + ",\"tier\":" + std::to_string(c.tier) + ",\"path\":" + std::to_string(c.path) + ",\"pop\":" + std::to_string(c.pop) + ",\"area\":" + std::to_string(c.area) + ",\"peak\":" + std::to_string(c.ppeak) + ",\"kills\":" + std::to_string(c.kills) + ",\"parent\":" + std::to_string(c.parent) + ",\"x\":" + std::to_string(c.x) + ",\"y\":" + std::to_string(c.y) + ",\"born\":" + num(c.born) + ",\"died\":" + num(c.died) + ",\"store\":" + num(c.store) + ",\"food\":" + num(c.food) + ",\"flag\":" + std::to_string(c.flag) + ",\"war\":" + num(c.stop[0]) + ",\"growth\":" + num(c.stop[1]) + ",\"water\":" + num(c.stop[2]) + ",\"hold\":" + num(c.kind == C_VESSEL && w.captive(k) >= 0 ? c.aux : -1) + ",\"held\":\"" + (c.kind == C_VESSEL && w.captive(k) >= 0 ? esc(w.cs[w.us[w.captive(k)].col].name) : "") + "\"" + ",\"end\":\"" + esc(c.end) + "\",\"pol\":[";
		for (int j = 0; j < P_COUNT; j++) s += (j ? "," : "") + num(c.pol[j]); return s + "]}";
	}
	std::string event(size_t i) { const Event &e = w.events[i]; return "{\"kind\":" + std::to_string(e.kind & 0x7f) + ",\"minor\":" + (e.kind & 0x80 ? "true" : "false") + ",\"who\":" + std::to_string(e.who) + ",\"x\":" + std::to_string(e.x) + ",\"y\":" + std::to_string(e.y) + ",\"col\":" + std::to_string(e.col) + ",\"t\":" + num(e.t) + ",\"text\":\"" + esc(e.text) + "\"}"; }
	std::string unit(int u) {
		const Unit &a = w.us[u]; float x, y; Draw::pos(a, x, y); u8 dn = w.doing(a); int here = w.id(a.x, a.y); std::string goal; if (a.k == U_BANNER && a.tgt >= 0 && a.tgt < w.N) goal = w.targetName(a.tgt); else if (a.k == U_CRAB && a.party && w.cs[a.col].goal > 0) goal = w.cs[w.cs[a.col].goal].name; else if (a.k == U_DREAMER && a.party && a.tun > 0) goal = w.cs[a.tun].name;
		bool fold = a.k == U_CRAB && w.captive(a.col) >= 0; std::string s = "{\"i\":" + std::to_string(u) + ",\"uid\":" + std::to_string(a.uid) + ",\"k\":" + std::to_string(a.k) + ",\"x\":" + num(x) + ",\"y\":" + num(y) + ",\"hp\":" + std::to_string(a.hp) + ",\"mhp\":" + std::to_string(a.mhp) + ",\"age\":" + num(a.age) + ",\"do\":" + std::to_string(dn) + ",\"carry\":" + std::to_string(a.carry) + ",\"food\":" + num(a.food) + ",\"val\":" + num(a.val) + ",\"spd\":" + num(a.spd) + ",\"party\":" + std::to_string(a.party) + ",\"hue\":" + std::to_string(w.hue(here)) + ",\"land\":" + std::to_string(w.landOf(here)) + ",\"goal\":\"" + esc(goal) + "\",\"fold\":" + (fold ? "true" : "false") + ",\"anger\":" + num(a.k == U_DREAMER ? a.val / w.P.dream_anger_max : 0) + ",\"starve\":" + num(a.k == U_FISH ? w.P.fish_starve_s : a.k == U_RABBIT ? w.P.rabbit_starve_s : a.k == U_CRAB ? w.P.crab_starve_s : 0);
		if (a.col) s += ",\"owner\":" + colony(a.col); return s + "}";
	}
	std::string pick(float x, float y) {      // the unit under the pointer, in tiles; big things are easier to hit
		int best = -1; float bd = 0; for (size_t u = 0; u < w.us.size(); u++) { const Unit &a = w.us[u]; if (!a.k) continue; float px, py; Draw::pos(a, px, py); float r = a.k == U_DREAMER ? (w.cs[a.col].tier == 3 ? 3.2f : 2.2f) : a.k == U_HULK ? 1.7f : a.k == U_CAP || a.k == U_BANNER ? 1.3f : 0.95f; float d = hypotf(px / 8 - x, py / 8 - y) - r; if (d < bd) { bd = d; best = (int)u; } }
		return best < 0 ? "{}" : unit(best);
	}
	std::string info(int x, int y) {
		if (!w.in(x, y)) return "{}"; int i = w.id(x, y); std::string s = "{\"x\":" + std::to_string(x) + ",\"y\":" + std::to_string(y) + ",\"land\":" + std::to_string(w.landOf(i)) + ",\"depth\":" + num(w.depth[i]) + ",\"roots\":" + num(w.roots[i]) + ",\"moist\":" + num(w.moist[i]) + ",\"arid\":" + num(w.arid[i]) + ",\"smooth\":" + num(w.smooth[i]) + ",\"flood\":" + num(w.flood[i]) + ",\"mark\":" + std::to_string(w.mark[i]) + ",\"thing\":" + std::to_string(w.thing[i]) + ",\"item\":" + std::to_string(w.item[i]) + ",\"build\":" + std::to_string(w.thing[i] == T_BUILDING ? w.bs[w.tcol[i]].kind + 1 : 0) + ",\"built\":" + (w.thing[i] == T_BUILDING && w.bs[w.tcol[i]].built ? "true" : "false") + ",\"ink\":" + std::to_string(w.mark[i] >> 4) + ",\"hue\":" + std::to_string(w.hue(i)) + ",\"quiet\":" + num(w.quiet[w.ncell(i)] / w.P.dream_fall_s) + ",\"noise\":" + num(w.noise[w.ncell(i)] / w.P.noise_wake) + ",\"born\":" + std::to_string(w.snaps.empty() ? 0 : w.snaps[0].px[i] & 7);
		int o = w.owner[i]; int best = 0; float bd = 2.5f; for (Unit &a : w.us) if (a.k && a.col) { float d = hypotf((float)a.x - x, (float)a.y - y); if (a.k == U_HULK || a.k == U_DREAMER) d -= 1.5f; if (d < bd) { bd = d; best = a.col; } } for (size_t k = 1; k < w.cs.size(); k++) if (w.cs[k].alive && w.cs[k].kind == C_ORB && abs(w.cs[k].x - x) < 3 && abs(w.cs[k].y - y) < 4) best = (int)k; if (best) o = best;
		if (o) s += ",\"owner\":" + colony(o); s += ",\"hist\":["; for (int h = 0; h < 4; h++) { const TileEv &e = w.hist[(size_t)i * 4 + h]; if (e.t <= 0) break; if (h) s += ","; s += "{\"land\":" + std::to_string(e.land) + ",\"kind\":" + std::to_string(e.kind) + ",\"col\":" + std::to_string(e.col) + ",\"name\":\"" + (e.col ? esc(w.cs[e.col].name) : "") + "\",\"t\":" + num(e.t) + "}"; }
		s += "],\"near\":["; int n = 0; for (int k = (int)w.events.size() - 1; k >= 0 && n < 5; k--) { const Event &e = w.events[k]; if ((e.kind & 0x80) || abs(e.x - x) + abs(e.y - y) > 14) continue; if (n++) s += ","; s += event(k); } return s + "]}";
	}
	std::string cmd(const std::string &line) {
		std::istringstream in(line); std::string c; in >> c;
		if (c == "new") { u64 sd = 1; int n = 192; in >> sd >> n; w.reset(sd, n, n); acc = 0; ready = true; tally.clear(); tallyT.clear(); d.prev.clear(); d.remember(w); return "ok"; }
		if (c == "set") { std::string n; float v = 0; in >> n >> v; return setParam(w.P, n, v) ? "ok" : "unknown " + n; }
		if (c == "load") { std::string p; std::getline(in >> std::ws, p); std::ifstream f(std::filesystem::u8path(p), std::ios::binary); if (!f) return "missing"; std::vector<u8> b((std::istreambuf_iterator<char>(f)), {}); World *old = new World(std::move(w)); w = World(); w.P = old->P; Ar a; a.in = b.data(); a.size = b.size(); w.io(a); if (a.bad) { w = std::move(*old); delete old; return "bad"; } delete old; ready = true; tally.clear(); tallyT.clear(); acc = 0; d.prev.clear(); d.remember(w); return "ok"; }
		if (!ready) return "";
		if (c == "run") {                    // run <seconds of world time> <milliseconds allowed>
			double s = 0, ms = 8; in >> s >> ms; acc += s; auto t0 = std::chrono::steady_clock::now(); int n = 0; double due = floor(acc / DT + 1e-6); if (due < 1) { frac = (float)(acc / DT); return "0"; }
			while (n < due) { if (n + 1 >= due || n % 4 == 0) d.remember(w); w.step1(); n++; if ((n & 3) == 0 && std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() > ms) break; }
			if (n < due) acc = 0; else acc -= n * DT; if (acc < 0) acc = 0; frac = (float)std::min(1.0, acc / DT); return std::to_string(n); }
		if (c == "time") return num(w.now);
		if (c == "save") { std::string p; std::getline(in >> std::ws, p); std::vector<u8> b; Ar a; a.out = &b; w.io(a); auto to = std::filesystem::u8path(p), tmp = std::filesystem::u8path(p + ".tmp"); { std::ofstream f(tmp, std::ios::binary); f.write((char *)b.data(), b.size()); if (!f) return "failed"; } std::error_code e; std::filesystem::rename(tmp, to, e); return e ? "failed" : "ok"; }
		if (c == "god") { std::string what; int x = 0, y = 0; float r = 2; in >> what >> x >> y >> r; w.god(what, x, y, r); return "ok"; }
		if (c == "pick") { float x = 0, y = 0; in >> x >> y; return pick(x, y); }
		if (c == "unit") { int u = 0; u32 id = 0; in >> u >> id; return w.same(u, id) && u < (int)w.us.size() ? unit(u) : "{}"; }
		if (c == "look") { in >> d.icons >> d.sel >> d.selUid; if (d.sel < 0) d.selUid = 0; return "ok"; }
		if (c == "version") return "5";
		if (c == "info") { int x = 0, y = 0; in >> x >> y; return info(x, y); }
		if (c == "colony") { int k = 0; in >> k; return k > 0 && k < (int)w.cs.size() ? colony(k) : "{}"; }
		if (c == "colonies") { std::string s = "["; bool f = false; for (size_t k = 1; k < w.cs.size(); k++) if (w.cs[k].alive) { if (f) s += ","; f = true; s += colony((int)k); } return s + "]"; }
		if (c == "policy") { int k = 0, j = 0; float v = 1; in >> k >> j >> v; if (k > 0 && k < (int)w.cs.size() && j >= 0 && j < P_COUNT) { w.cs[k].pol[j] = std::min(3.f, std::max(0.1f, v)); return "ok"; } return "bad"; }
		if (c == "events") { int n = 60, minor = 0; in >> n >> minor; std::string s; int got = 0; for (int k = (int)w.events.size() - 1; k >= 0 && got < n; k--) if (minor || !(w.events[k].kind & 0x80)) { s += (got++ ? "," : "") + event(k); } return "[" + s + "]"; }
		if (c == "stats") { std::string s = "{\"t\":" + num(w.now) + ",\"seed\":" + std::to_string(w.seed) + ",\"land\":["; for (int k = 0; k < L_KINDS; k++) s += (k ? "," : "") + std::to_string(w.landCount[k]); s += "],\"held\":["; for (int k = 0; k < C_KINDS; k++) s += (k ? "," : "") + std::to_string(w.domCount[k]); int al[C_KINDS] = {}; for (Colony &q : w.cs) if (q.alive) al[q.kind]++; s += "],\"peoples\":["; for (int k = 0; k < C_KINDS; k++) s += (k ? "," : "") + std::to_string(al[k]); return s + "],\"units\":" + std::to_string(w.us.size() - w.freeU.size()) + ",\"changes\":" + std::to_string(w.changes) + ",\"snaps\":" + std::to_string(w.snaps.size()) + "}"; }
		if (c == "graph") {                  // counts at every kept snapshot: [t, land..., held...]
			size_t have = tally.size(); if (have > w.snaps.size() || (have && tallyT[have - 1] != w.snaps[have - 1].t)) { tally.clear(); tallyT.clear(); have = 0; }
			for (size_t k = have; k < w.snaps.size(); k++) { std::array<int, L_KINDS + C_KINDS> a{}; for (u8 p : w.snaps[k].px) { a[p & 7]++; a[L_KINDS + (p >> 3)]++; } tally.push_back(a); tallyT.push_back(w.snaps[k].t); }
			std::string s = "["; for (size_t k = 0; k < tally.size(); k++) { s += (k ? ",[" : "[") + num(tallyT[k]); for (int v : tally[k]) s += "," + std::to_string(v); s += "]"; } return s + "]"; }
		return "unknown";
	}
	std::vector<u8> buf(const std::string &line) {
		std::istringstream in(line); std::string c; in >> c; std::vector<u8> o; if (!ready) return o; auto pack = [&](std::vector<Inst> &v) { o.resize(v.size() * sizeof(Inst)); if (!v.empty()) memcpy(o.data(), v.data(), o.size()); };
		if (c == "ground") d.ground(w, o); else if (c == "sprites") { int a = 0, b = 0, e = 0, f = 0; float t = 0; in >> a >> b >> e >> f >> t; d.build(w, a, b, e, f, t, frac); pack(d.v); } else if (c == "glow") pack(d.glow); else if (c == "snap") { size_t k = 0; in >> k; if (k < w.snaps.size()) { o = w.snaps[k].px; } }
		else if (c == "now") { o.resize(w.N); for (int i = 0; i < w.N; i++) { int q = w.owner[i]; o[i] = (u8)(w.landOf(i) | (q ? w.cs[q].kind : w.depth[i] >= 4 ? (u8)C_DREAM : (u8)0) << 3); } }
		return o;
	}
};

static std::string fromG(const void *s) { GDExtensionInt n = strUtf8(s, nullptr, 0); std::string o((size_t)n, 0); if (n) strUtf8(s, &o[0], n); return o; }
static void toBytes(const std::vector<u8> &b, GDExtensionTypePtr dst) { GDExtensionInt n = (GDExtensionInt)b.size(), r = 0; GDExtensionConstTypePtr a[1] = {&n}; bytesResize(dst, a, &r, 1); if (n) memcpy(bytesAt(dst, 0), b.data(), b.size()); }
static void answer(bool bytes, Sim *s, const std::string &q, void *dst) {   // dst: a live String or PackedByteArray
	if (bytes) toBytes(s->buf(q), dst); else { std::string r = s->cmd(q); if (dStr) dStr(dst); strNew(dst, r.data(), (GDExtensionInt)r.size()); } }
static void ptrcall(void *ud, GDExtensionClassInstancePtr p, const GDExtensionConstTypePtr *a, GDExtensionTypePtr r) { answer(ud != nullptr, (Sim *)p, fromG(a[0]), r); }
static void varcall(void *ud, GDExtensionClassInstancePtr p, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	if (n != 1) { e->error = n < 1 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS; e->expected = 1; return; }
	GStr q; strV(q, (GDExtensionVariantPtr)a[0]); std::string s = fromG(q); dStr(q);
	if (ud) { GBytes b; cBytes(b, nullptr); toBytes(((Sim *)p)->buf(s), b); vBytes(r, b); dBytes(b); } else { std::string o = ((Sim *)p)->cmd(s); GStr g; strNew(g, o.data(), (GDExtensionInt)o.size()); vStr(r, g); dStr(g); }
}
static GDExtensionObjectPtr create(void *, GDExtensionBool) { static GName base, cls; static bool once = false; if (!once) { nameNew(base, "RefCounted", 1); nameNew(cls, "TerrainSim", 1); once = true; } GDExtensionObjectPtr o = construct(base); setInstance(o, cls, new Sim()); return o; }
static void destroy(void *, GDExtensionClassInstancePtr p) { delete (Sim *)p; }
static void init(void *, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return; dStr = ptrDtor(GDEXTENSION_VARIANT_TYPE_STRING); dBytes = ptrDtor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY); cBytes = ptrCtor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0); vStr = varFrom(GDEXTENSION_VARIANT_TYPE_STRING); vBytes = varFrom(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY); strV = varTo(GDEXTENSION_VARIANT_TYPE_STRING);
	static GName rs, cls, base, none, arg, m[2]; nameNew(rs, "resize", 1); bytesResize = ptrMethod(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, rs, 848867239); nameNew(cls, "TerrainSim", 1); nameNew(base, "RefCounted", 1); nameNew(none, "", 1); nameNew(arg, "line", 1); nameNew(m[0], "cmd", 1); nameNew(m[1], "buf", 1); static GStr es; strNew(es, "", 0);
	GDExtensionClassCreationInfo6 ci = {}; ci.is_exposed = 1; ci.create_instance_func = create; ci.free_instance_func = destroy; regClass(lib, cls, base, &ci);
	for (int k = 0; k < 2; k++) { GDExtensionPropertyInfo ret = {k ? GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY : GDEXTENSION_VARIANT_TYPE_STRING, none, none, 0, es, 6}, a = {GDEXTENSION_VARIANT_TYPE_STRING, arg, none, 0, es, 6}; GDExtensionClassMethodArgumentMetadata am = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE; GDExtensionClassMethodInfo mi = {}; mi.name = m[k]; mi.method_userdata = k ? (void *)1 : nullptr; mi.call_func = varcall; mi.ptrcall_func = ptrcall; mi.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT; mi.has_return_value = 1; mi.return_value_info = &ret; mi.argument_count = 1; mi.arguments_info = &a; mi.arguments_metadata = &am; regMethod(lib, cls, &mi); }
}
static void term(void *, GDExtensionInitializationLevel l) { if (l == GDEXTENSION_INITIALIZATION_SCENE) { static GName cls; nameNew(cls, "TerrainSim", 1); unregClass(lib, cls); } }
extern "C" __declspec(dllexport) GDExtensionBool terrains_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	lib = l;
#define G(var, name) if (!(*(GDExtensionInterfaceFunctionPtr *)&var = get(name))) return 0
	G(strNew, "string_new_with_utf8_chars_and_len"); G(strUtf8, "string_to_utf8_chars"); G(nameNew, "string_name_new_with_latin1_chars"); G(bytesAt, "packed_byte_array_operator_index"); G(setInstance, "object_set_instance"); G(construct, "classdb_construct_object3"); G(regClass, "classdb_register_extension_class6"); G(regMethod, "classdb_register_extension_class_method"); G(unregClass, "classdb_unregister_extension_class"); G(varFrom, "get_variant_from_type_constructor"); G(varTo, "get_variant_to_type_constructor"); G(ptrCtor, "variant_get_ptr_constructor"); G(ptrDtor, "variant_get_ptr_destructor"); G(ptrMethod, "variant_get_ptr_builtin_method");
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE; r->initialize = init; r->deinitialize = term; return 1;
}
