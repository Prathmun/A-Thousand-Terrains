// The world: every rule of the simulation. No engine code here, so the same file runs in
// the game (godot_ext.cpp) and in the headless lab (lab.cpp).
//
// Only living things change the land. Nothing in here has a map-wide cap or a map-wide
// spawn rate: every birth is decided by the tiles around it.
#pragma once
#include "params.h"
#include "gen.h"

static const float DT = 0.1f;               // seconds per tick
static const int DX4[4] = {0, 1, 0, -1}, DY4[4] = {-1, 0, 1, 0};

enum ColonyKind : u8 { C_NONE, C_ORC, C_ORB, C_VESSEL, C_DREAM, C_KITH, C_KINDS };
enum UnitKind : u8 { U_NONE, U_ORC, U_BANNER, U_BOAR, U_RABBIT, U_FISH, U_CRAB, U_HULK, U_DREAMER, U_HOLDER, U_TENDER, U_CAP, U_KINDS };
enum ThingKind : u8 { T_NONE, T_TREE, T_CACTUS, T_BERRY, T_STUMP, T_WEED, T_CORAL, T_RING, T_BUILDING, T_LANTERN };
enum ItemKind : u8 { I_NONE, I_LOG, I_BOAR, I_RABBIT, I_FISH, I_ORC, I_CRAB, I_HULK, I_DREAMER, I_SPARK };
enum BuildKind : u8 { B_MAIN, B_FLAG, B_HUT, B_CAMP, B_SUN };
enum Land : u8 { L_ABYSS, L_DEEP, L_SHALLOW, L_SAND, L_SMOOTH, L_MEADOW, L_FOREST, L_KINDS };
enum Policy { P_GATHER, P_GROW, P_FIGHT, P_SACRED, P_RANGE, P_MIX, P_COUNT };
enum Act : u8 { A_NONE, A_CHOP, A_PICK, A_DELIVER, A_BUILD, A_GLYPH, A_HUNT, A_FIGHT, A_EAT, A_CORAL, A_SETTLE, A_PLANT, A_SOW, A_HOME };
// What a unit is doing, as the eye should read it. Every people shares this one vocabulary: an
// icon, a motion and a flash when it is done, all in the action's own colour (draw.h, words.gd).
enum Do : u8 { DO_IDLE, DO_FIGHT, DO_CHOP, DO_FETCH, DO_HOME, DO_BUILD, DO_WRITE, DO_HUNT, DO_GROW, DO_SMOOTH, DO_DANCE, DO_FLOOD, DO_DEEPEN, DO_SLEEP, DO_MARCH, DO_SEARCH, DO_TEND, DO_DIE, DO_COUNT };
struct Fx { i16 x = 0, y = 0; u8 k = 0; };
enum EventKind : u8 { E_BIRTH, E_TIER, E_END, E_WAR, E_SPLIT, E_JOIN, E_WONDER, E_BLIGHT, E_GOD };

struct Unit {
	u8 k = 0, act = 0, plen = 0, ppos = 0, face = 0, party = 0, carry = 0, sleep = 0;
	i16 x = 0, y = 0, ox = 0, oy = 0;
	float prog = 1, wait = 0, age = 0, food = 0, fx = 0, fy = 0, spd = 0, top = 0, val = 0, spin = 1, hit = 0;
	i32 col = 0, tgt = -1, tun = -1, hp = 1, mhp = 1, nxt = -1, prv = -1;
	u32 uid = 0, tuid = 0;
	u8 path[48] = {};
};
struct Building { u8 kind = 0, alive = 0, built = 0, w = 1, h = 1; i16 x = 0, y = 0; i32 col = 0; float hp = 0, mhp = 1, prog = 0, hit = 0, aux = 0; };
struct Node { u8 alive = 0; i16 x = 0, y = 0; i32 col = 0; float hp = 0, age = 0, blight = 0, immune = 0, food = 0, hit = 0; };
struct Edge { i32 a = 0, b = 0; float strain = 0, age = 0; };
struct TileEv { u8 land = 0, kind = 0; u16 col = 0; float t = 0; };
struct Event { u8 kind = 0, who = 0; i16 x = 0, y = 0; i32 col = 0; float t = 0; std::string text; };
struct Snap { float t = 0; std::vector<u8> px; };
struct Colony {
	u8 kind = 0, alive = 0, tier = 1, path = 0, player = 0, flag = 0;
	i16 x = 0, y = 0; u32 rgb = 0; std::string name, end;
	float born = 0, died = 0, store = 0, food = 0, debt = 0, alarm = 0, raid = 0, aux = 0, aux2 = 0, hungry = 0, ang = 0, fxx = 0, fyy = 0;
	float stop[3] = {0, 0, 0}, pol[P_COUNT] = {1, 1, 1, 1, 1, 1};
	i32 pop = 0, peak = 0, area = 0, parea = 0, works = 0, kills = 0, parent = 0, mainb = -1, banner = -1, elite = 0, toptier = 1, ppeak = 0, goal = -1;
	std::vector<i32> blds; std::vector<u64> zone;
};

struct Ar {                                 // save and load through one list of fields
	std::vector<u8> *out = nullptr; const u8 *in = nullptr; size_t pos = 0, size = 0; bool bad = false;
	void raw(void *p, size_t n) { if (out) { size_t o = out->size(); out->resize(o + n); if (n) memcpy(out->data() + o, p, n); } else if (pos + n > size) bad = true; else { if (n) memcpy(p, in + pos, n); pos += n; } }
	template <class T> void pod(T &v) { raw(&v, sizeof(T)); }
	template <class T> void vec(std::vector<T> &v) { u32 n = (u32)v.size(); pod(n); if (!out) { if ((size_t)n * sizeof(T) > size - pos) { bad = true; return; } v.resize(n); } raw(v.data(), n * sizeof(T)); }
	void str(std::string &s) { std::vector<char> v(s.begin(), s.end()); vec(v); s.assign(v.begin(), v.end()); }
};

struct World {
	Params P; Rng rng; u64 seed = 0; int W = 0, H = 0, N = 0; u64 tick = 0; float now = 0;
	// The land. depth: 0 land, 1 shallow, up to 6 abyss. arid: how much moisture the ground can't hold.
	std::vector<float> depth, arid, roots, smooth, moist, flood;
	std::vector<u8> thing, mark, item, ptype, land; std::vector<i16> thp; std::vector<float> tage, iage, ival;
	std::vector<u16> tcol, tend, owner, actor; std::vector<i32> uhead; std::vector<TileEv> hist;
	std::vector<Unit> us; std::vector<i32> freeU; std::vector<Building> bs; std::vector<Node> nodes; std::vector<Edge> edges;
	std::vector<Colony> cs; std::vector<Event> events; std::vector<Snap> snaps; float snapEvery = 60;
	std::vector<float> noise, quiet; int NW = 0, NH = 0; u32 nextUid = 1; bool webDirty = true;
	i32 landCount[L_KINDS] = {}, domCount[C_KINDS] = {}, abyss = 0; u32 changes = 0, spill = 0, births[C_KINDS] = {}, deaths[C_KINDS] = {}, kinds[U_KINDS] = {};
	std::vector<u8> light;                      // the light of the letters, three bytes a tile: red war, green growth, blue water
	std::vector<u8> fresh;                      // deep water near each 8x8 cell, in 24ths: coral cannot live long without it
	// scratch, not saved
	Fx fxq[256]; u32 fxn = 0; std::vector<i32> white;
	Edt edt; std::vector<float> dist, sand; std::vector<u32> seen; std::vector<u8> par; std::vector<i32> q; u32 stamp = 0; std::vector<i32> hilb, hilbAt;

	// --- small helpers ------------------------------------------------------------------
	int id(int x, int y) const { return y * W + x; }
	bool in(int x, int y) const { return x >= 0 && y >= 0 && x < W && y < H; }
	bool wet(int i) const { return depth[i] >= 0.5f; }
	bool wetxy(int x, int y) const { return in(x, y) && wet(id(x, y)); }
	int step(int i, int d) const { int x = i % W + DX4[d], y = i / W + DY4[d]; return in(x, y) ? id(x, y) : -1; }
	int far(int a, int b) const { return abs(a % W - b % W) + abs(a / W - b / W); }
	Colony &col(int c) { return cs[c]; }
	u8 landOf(int i) const {
		float d = depth[i]; if (d >= 4) return L_ABYSS; if (d >= 1.6f) return L_DEEP; if (d >= 0.5f) return L_SHALLOW;
		if (smooth[i] > 0.8f) return L_SMOOTH; if (roots[i] < 0.2f) return L_SAND; return roots[i] < 0.6f ? L_MEADOW : L_FOREST;
	}
	bool isForest(int i) const { return !wet(i) && roots[i] >= 0.6f; }
	bool isGrass(int i) const { return !wet(i) && roots[i] >= 0.2f && roots[i] < 0.6f; }
	bool isSand(int i) const { return !wet(i) && roots[i] < 0.2f; }
	bool solid(int i) const { u8 t = thing[i]; return t == T_TREE || t == T_CACTUS || t == T_BUILDING || t == T_RING; }
	bool walk(int i) const { return !wet(i) && !solid(i); }
	bool freeLand(int i) const { return !wet(i) && thing[i] == T_NONE && item[i] == I_NONE; }
	void did(u8 k, int i) { Fx &f = fxq[fxn++ & 255]; f.k = k; f.x = (i16)(i % W); f.y = (i16)(i / W); }   // for the eye only
	template <class F> void disc(int x, int y, float r, F f) { int R = (int)ceilf(r); for (int dy = -R; dy <= R; dy++) for (int dx = -R; dx <= R; dx++) if (dx * dx + dy * dy <= r * r && in(x + dx, y + dy)) f(id(x + dx, y + dy), sqrtf((float)(dx * dx + dy * dy))); }
	template <class F> int countDisc(int x, int y, float r, F f) { int n = 0; disc(x, y, r, [&](int i, float) { if (f(i)) n++; }); return n; }
	template <class F> void unitsNear(int x, int y, float r, F f) { disc(x, y, r, [&](int i, float d) { for (int u = uhead[i]; u >= 0;) { int nx = us[u].nxt; f(u, d); u = nx; } }); }
	int countUnits(int x, int y, float r, u8 kind) { int n = 0; unitsNear(x, y, r, [&](int u, float) { if (us[u].k == kind) n++; }); return n; }
	void say(u8 kind, int c, int x, int y, std::string t) { Event e; e.kind = kind; e.col = c; e.who = c ? cs[c].kind : 0; e.x = (i16)x; e.y = (i16)y; e.t = now; e.text = t; events.push_back(e); if (events.size() > 6000) events.erase(events.begin(), events.begin() + 1000); }

	// --- names --------------------------------------------------------------------------
	std::string name(u8 kind) {
		static const char *oa[] = {"Gra","Uz","Kro","Mog","Skar","Bol","Dru","Vag","Orz","Hruk","Zug","Thok"}, *ob[] = {"ckow","gash","nak","dush","rim","bar","zol","thar","mok","gul","rend","vash"};
		static const char *va[] = {"First","Second","Clear","Pale","Folded","Inner","Seventh","Last","Bright","Narrow"}, *vb[] = {"Division","Vessel","Fold","Chamber","Partition","Mirror","Channel","Lattice"};
		static const char *da[] = {"Oom","Uul","Nnem","Voah","Suun","Luum","Mnao","Hhul"}, *db[] = {"the Unbroken","the Still","under All","the Patient","the Heavy","who was Woken","the Quiet","of the Floor"};
		static const char *ka[] = {"Ember","Alder","Moss","Bramble","Fen","Hollow","Thistle","Amber","Loam","Sorrel","Wren","Dew"}, *kb[] = {"kith","knot","tangle","braid","tether","hearth","weave","bond"};
		static const char *ra[] = {"Aelo","Ior","Ouro","Selo","Eoa","Halo","Umo","Olio"}, *rb[] = {"n","ra","lune","oa","mir","sil","ve","os"};
		auto g = [&](auto &a) { return std::string(a[rng.i((int)(sizeof(a) / sizeof(a[0])))]); };
		switch (kind) { case C_ORC: return g(oa) + g(ob); case C_ORB: return g(ra) + g(rb); case C_VESSEL: return "the " + g(va) + " " + g(vb); case C_DREAM: return g(da) + " " + g(db); default: return g(ka) + g(kb); }
	}
	static u32 hsv(float h, float s, float v) { h -= floorf(h); float r = 0, g = 0, b = 0; int i = (int)(h * 6); float f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s); switch (i % 6) { case 0: r = v; g = t; b = p; break; case 1: r = q; g = v; b = p; break; case 2: r = p; g = v; b = t; break; case 3: r = p; g = q; b = v; break; case 4: r = t; g = p; b = v; break; default: r = v; g = p; b = q; } return ((u32)(r * 255) << 16) | ((u32)(g * 255) << 8) | (u32)(b * 255); }
	int found(u8 kind, int x, int y, int parent = 0) {
		Colony c; c.kind = kind; c.alive = 1; c.x = (i16)x; c.y = (i16)y; for (int t = 0; t < 12; t++) { c.name = name(kind); bool taken = false; for (Colony &o : cs) if (o.alive && o.name == c.name) taken = true; if (!taken) break; } c.born = now; c.parent = parent;
		int k = (int)cs.size(); float g = k * 0.381966f;
		switch (kind) {                      // each people keeps to its own part of the palette
			case C_ORC: c.rgb = hsv(0.52f + g, 0.7f, 1); break;
			case C_ORB: c.rgb = hsv(0.72f + 0.06f * sinf(g * 6), 0.55f, 1); break;
			case C_VESSEL: c.rgb = hsv(0.93f + 0.045f * sinf(g * 7), 0.8f, 1); break;
			case C_DREAM: c.rgb = hsv(0.69f, 0.75f, 0.85f); break;
			default: c.rgb = hsv(0.07f + 0.04f * sinf(g * 5), 0.75f, 1);
		}
		for (float &p : c.pol) p = rng.r(0.7f, 1.35f);       // temperament
		if (parent) for (int j = 0; j < P_COUNT; j++) c.pol[j] = cs[parent].pol[j] * rng.r(0.85f, 1.18f);
		if (k >= 55000) { k = recycle(); cs[k] = c; } else cs.push_back(c); births[kind]++; return k;
	}
	int recycle() {                          // after some two hundred hours: the longest-dead people is forgotten
		int k = 1; float o = 1e30f; for (size_t j = 1; j < cs.size(); j++) if (!cs[j].alive && cs[j].died < o) { o = cs[j].died; k = (int)j; }
		for (int i = 0; i < N; i++) { if (thing[i] == T_CORAL && tcol[i] == k) thing[i] = T_NONE; if (actor[i] == k) actor[i] = 0; for (int h = 0; h < 4; h++) if (hist[(size_t)i * 4 + h].col == k) hist[(size_t)i * 4 + h].col = 0; }
		for (Event &e : events) if (e.col == k) e.col = 0; for (Colony &c : cs) if (c.parent == k) c.parent = 0; return k;
	}
	void finish(int c, const std::string &how) {
		Colony &k = cs[c]; if (!k.alive) return; k.alive = 0; k.died = now; k.end = how; deaths[k.kind]++; k.zone.clear(); k.zone.shrink_to_fit();
		say(E_END, c, k.x, k.y, k.name + " " + how); bool known = now - k.born > 300 && (k.toptier > 1 || k.tier > 1 || k.kind == C_ORC); if (!known) events.back().kind |= 0x80;   // small lives go unrecorded unless you ask
	}

	// --- units --------------------------------------------------------------------------
	void link(int u) { int i = id(us[u].x, us[u].y); us[u].prv = -1; us[u].nxt = uhead[i]; if (uhead[i] >= 0) us[uhead[i]].prv = u; uhead[i] = u; }
	void unlink(int u) { Unit &a = us[u]; if (a.prv >= 0) us[a.prv].nxt = a.nxt; else uhead[id(a.x, a.y)] = a.nxt; if (a.nxt >= 0) us[a.nxt].prv = a.prv; }
	int spawn(u8 k, int i, int c, int hp) {
		int u; if (freeU.empty()) { u = (int)us.size(); us.emplace_back(); } else { u = freeU.back(); freeU.pop_back(); }
		Unit a; a.k = k; a.x = a.ox = (i16)(i % W); a.y = a.oy = (i16)(i / W); a.fx = a.x + 0.5f; a.fy = a.y + 0.5f; a.col = c; a.hp = a.mhp = hp; a.uid = nextUid++; a.spin = rng.p(0.5f) ? 1.f : -1.f; a.wait = rng.f();
		us[u] = a; link(u); kinds[k]++; if (c) { Colony &C = cs[c]; C.pop++; C.peak = std::max(C.peak, C.pop); } return u;
	}
	void remove(int u) { Unit &a = us[u]; if (!a.k) return; unlink(u); kinds[a.k]--; if (a.col) cs[a.col].pop--; a.k = U_NONE; freeU.push_back(u); }
	bool same(int u, u32 uid) const { return u >= 0 && us[u].k && us[u].uid == uid; }
	void moveTo(Unit &a, int u, int i) { unlink(u); a.ox = a.x; a.oy = a.y; a.x = (i16)(i % W); a.y = (i16)(i / W); link(u); a.prog = 0; if (a.x != a.ox) a.face = a.x < a.ox; }
	void place(Unit &a, int u, float fx, float fy) { fx = std::min(W - 0.01f, std::max(0.f, fx)); fy = std::min(H - 0.01f, std::max(0.f, fy)); int x = (int)fx, y = (int)fy; a.fx = fx; a.fy = fy; if (x != a.x || y != a.y) { unlink(u); if (x != a.x) a.face = x < a.x; a.x = (i16)x; a.y = (i16)y; link(u); } }
	void drop(u8 kind, int i, float v = 0) {
		int best = -1; for (int r = 0; r <= 3 && best < 0; r++) for (int dy = -r; dy <= r && best < 0; dy++) for (int dx = -r; dx <= r; dx++) { if (std::max(abs(dx), abs(dy)) != r) continue; int x = i % W + dx, y = i / W + dy; if (!in(x, y)) continue; int j = id(x, y); if (item[j] == I_NONE && wet(j) == wet(i) && thing[j] != T_BUILDING && thing[j] != T_TREE && thing[j] != T_CACTUS && thing[j] != T_RING) { best = j; break; } }
		if (best >= 0) { item[best] = kind; iage[best] = 0; ival[best] = v; }
	}
	void kill(int u, int byCol = 0) {
		Unit &a = us[u]; if (!a.k) return; int i = id(a.x, a.y);
		switch (a.k) {
			case U_ORC: if (a.carry == I_LOG) drop(I_LOG, i); drop(I_ORC, i); break;
			case U_BOAR: drop(I_BOAR, i); break; case U_RABBIT: drop(I_RABBIT, i); break; case U_FISH: drop(I_FISH, i); break;
			case U_CRAB: drop(I_CRAB, i); break; case U_HULK: drop(I_HULK, i); if (!wet(i)) say(E_WONDER, a.col, a.x, a.y, "A great crab of " + cs[a.col].name + " lies down and dies"); break;
			case U_HOLDER: if (a.val > 0) drop(I_SPARK, i, a.val); break;
			case U_DREAMER: if (a.party && a.tun > 0 && cs[a.tun].banner == u) cs[a.tun].banner = -1; dreamerDies(u); break;
			case U_BANNER: if (a.col) cs[a.col].banner = -1; break; default: break;
		}
		if (byCol) { cs[byCol].kills++; if (cs[byCol].kind == C_ORC) cs[byCol].stop[0] += 3; } did(DO_DIE, i);
		remove(u);
	}
	void hurt(int u, int dmg, int byCol) {
		Unit &a = us[u]; if (!a.k || dmg <= 0) return; a.hp -= dmg; a.hit = 0.25f; if (a.k == U_DREAMER) rouse(a, 2);
		if (a.col) { Colony &C = cs[a.col]; C.alarm = 12; if (C.kind == C_ORC && byCol) C.stop[0] += 0.4f; if (C.kind == C_VESSEL && byCol && cs[byCol].kind == C_VESSEL) C.debt = (float)byCol; } if (a.hp <= 0) kill(u, byCol);
	}

	// --- paths --------------------------------------------------------------------------
	// Flood outward from a tile through `pass` tiles, calling visit(tile, steps) on every
	// tile reached, blocked rims included. visit returns true to stop.
	template <class A, class B> void flood4(int from, int maxN, A pass, B visit) {
		if (++stamp == 0) { std::fill(seen.begin(), seen.end(), 0); stamp = 1; }
		q.clear(); q.push_back(from); seen[from] = stamp; par[from] = 4; if (visit(from, 0)) return; size_t head = 0, ringEnd = 1; int steps = 0; int turn = rng.i(4);
		while (head < q.size() && (int)head < maxN) {
			if (head == ringEnd) { ringEnd = q.size(); steps++; }
			int i = q[head++];
			for (int k = 0; k < 4; k++) { int d = (k + turn) & 3; int j = step(i, d); if (j < 0 || seen[j] == stamp) continue; seen[j] = stamp; par[j] = (u8)d; if (visit(j, steps + 1)) return; if (pass(j)) q.push_back(j); }
		}
	}
	// Give `a` the path found by the last flood4 to `goal`; stops beside it if it is blocked.
	void route(Unit &a, int goal, bool stopShort) {
		static thread_local std::vector<u8> r; r.clear(); int i = goal;
		while (par[i] != 4) { u8 d = par[i]; r.push_back(d); i = id(i % W - DX4[d], i / W - DY4[d]); }
		if (stopShort && !r.empty()) r.erase(r.begin());
		int n = std::min<int>(48, (int)r.size()); for (int k = 0; k < n; k++) a.path[k] = r[r.size() - 1 - k]; a.plen = (u8)n; a.ppos = 0;
	}
	// Walk along the path. True when the unit is standing still and should think.
	template <class A> bool walkOn(Unit &a, int u, float speed, A pass) {
		if (a.wait > 0) { a.wait -= DT; if (a.wait > 0) return false; a.sleep = 0; }
		if (a.prog < 1) { a.prog += DT * speed; if (a.prog < 1) return false; a.prog = 1; a.ox = a.x; a.oy = a.y; }
		if (a.ppos < a.plen) {
			int j = step(id(a.x, a.y), a.path[a.ppos]); if (j < 0 || !pass(j)) { a.plen = a.ppos = 0; return true; }
			for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (us[o].k == a.k && us[o].plen == 0 && a.ppos + 1 < a.plen && rng.p(0.3f)) { a.wait = 0.15f; return false; }
			a.ppos++; moveTo(a, u, j); if (a.ppos >= a.plen) a.plen = a.ppos = 0; return false;
		}
		return true;
	}
	template <class A> void stroll(Unit &a, int u, float lo, float hi, A pass) { a.wait = rng.r(lo, hi); int i = id(a.x, a.y), d = rng.i(4); for (int k = 0; k < 4; k++) { int j = step(i, (d + k) & 3); if (j >= 0 && pass(j)) { a.path[0] = (u8)((d + k) & 3); a.plen = 1; a.ppos = 0; return; } } }
	bool lulled(Unit &a) {                   // the great stillness puts the shore to sleep
		if (abyss < P.dream_lull || !rng.p(0.25f)) return false;
		if (!countDisc(a.x, a.y, 3, [&](int i) { return depth[i] >= 4; })) return false; a.wait = rng.r(5, 11); a.sleep = 1; return true;
	}

	// --- changing the land ----------------------------------------------------------------
	void by(int i, int c) { actor[i] = (u16)c; }
	void cutRoots(int i, float v, int c) { if (wet(i)) return; roots[i] = std::max(0.f, roots[i] - v); by(i, c); }
	void toWater(int i, int c) {
		if (wet(i)) return; depth[i] = 1; flood[i] = 0; roots[i] = 0; smooth[i] = 0.5f; mark[i] = 0; arid[i] *= 0.5f; by(i, c);
		if (thing[i] == T_BUILDING) hitBuilding(tcol[i], 99999, c); else if (thing[i] == T_RING) killNode(tcol[i], "was drowned"); else { if (thing[i] == T_TREE) drop(I_LOG, i); thing[i] = T_NONE; }
		if (item[i] == I_LOG) item[i] = I_NONE;
	}
	void toLand(int i, int c, float r) { if (!wet(i)) return; depth[i] = 0; flood[i] = 0; roots[i] = r; if (thing[i] == T_WEED || thing[i] == T_CORAL || thing[i] == T_LANTERN) thing[i] = T_NONE; by(i, c); }
	void pushFlood(int i, float v, int c) { if (wet(i)) return; flood[i] += v; roots[i] = std::max(0.15f * (roots[i] > 0.15f), roots[i] - v * 0.45f); by(i, c); if (flood[i] >= 1) toWater(i, c); }
	void deepen(int i, float v, int c) { if (!wet(i)) return; float d = std::min(6.f, depth[i] + v); if (d >= 4 && depth[i] < 4 && thing[i] == T_WEED) thing[i] = T_NONE; depth[i] = d; by(i, c); }
	void raise(int i, float v, int c, float floor = 1) { if (depth[i] > floor) { depth[i] = std::max(floor, depth[i] - v); by(i, c); } }
	void smoothAt(float fx, float fy, float r, float v, float dry, int c) { disc((int)fx, (int)fy, r, [&](int i, float) { if (wet(i)) return; smooth[i] = std::min(1.f, smooth[i] + v); arid[i] = std::min(1.f, arid[i] + dry); roots[i] = std::max(0.f, roots[i] - v * 0.4f); mark[i] = 0; if (thing[i] == T_STUMP || thing[i] == T_BERRY) thing[i] = T_NONE; by(i, c); }); }

	void hitThing(int i, int dmg, int byU, int byCol) {
		switch (thing[i]) {
			case T_TREE: { int before = (thp[i] + 2) / 3; thp[i] -= (i16)std::max(1, dmg - 1); int after = std::max(0, (thp[i] + 2) / 3); for (int k = after; k < before; k++) drop(I_LOG, i); if (thp[i] <= 0) { thing[i] = T_STUMP; tage[i] = now; by(i, byCol); did(DO_CHOP, i); } break; }
			case T_CACTUS: thp[i] -= (i16)dmg; if (byU >= 0) hurt(byU, 1, 0); if (thp[i] <= 0) { thing[i] = T_NONE; if (byCol && cs[byCol].kind == C_ORC) drop(I_LOG, i); by(i, byCol); } break;
			case T_BUILDING: hitBuilding(tcol[i], (float)std::max(0, dmg - 1), byCol); break;
			case T_RING: { Node &n = nodes[tcol[i]]; n.hp -= dmg; n.hit = 0.4f; cs[n.col].alarm = 15; if (byU >= 0 && us[byU].k == U_ORC && rng.p(0.12f)) { us[byU].wait = 4; us[byU].sleep = 1; } if (n.hp <= 0) { if (byCol) cs[byCol].kills++; killNode(tcol[i], "was broken"); } break; }
			case T_CORAL: thp[i] -= (i16)dmg; if (byCol && byCol != tcol[i] && cs[byCol].kind == C_VESSEL) { cs[tcol[i]].alarm = 12; cs[tcol[i]].debt = (float)byCol; } if (byU >= 0 && rng.p(0.35f)) hurt(byU, 1, 0); if (thp[i] <= 0) { thing[i] = T_NONE; } break;
			case T_BERRY: case T_WEED: case T_LANTERN: thing[i] = T_NONE; break;
			default: break;
		}
	}
	int mainTile(const Colony &c) const { const Building &b = bs[c.mainb]; return id(b.x, b.y); }

#include "runes.inl"
#include "orcs.inl"
#include "orbs.inl"
#include "waters.inl"
#include "kith.inl"
#include "ground.inl"
#include "doing.inl"
};
