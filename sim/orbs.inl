// ORBHOLDERS. The world is three aligned orbs, so they run it smooth: one unbroken spiral
// from the orb outward. Runs, momentum, upkeep and debt are milestone 7b's.
//
// Tiers: one moon -> two moons and boosters -> the Alignment, a wave of smoothing that also
// shatters the orb and throws its shards across the world.
// Paths, at tier 2: 1 Close dance (tight turns, rich), 2 Wide dance (long arcs, reaches the
// rough), 3 Still-riders (an abyss nearby: unbroken deep water is the smoothest road of all).

float smoothRoad(int i) const { if (wet(i)) return depth[i] >= 4 ? 1.f : -1.f; return smooth[i]; }
float spiralGap(const Colony &C) const { return (C.path == 1 ? 1.9f : C.path == 2 ? 4.6f : 3.f) * (0.6f + 0.4f * C.pol[P_RANGE]); }
int raiseOrb(int i, int parent, float store) {
	int x = i % W, y = i / W; int c = found(C_ORB, x, y, parent); Colony &C = cs[c]; C.store = store; C.aux = P.orb_hp; C.debt = 0;
	disc(x, y, 8, [&](int j, float) { if (!wet(j) && thing[j] != T_BUILDING) { smooth[j] = 1; if (roots[j] < 0.35f) roots[j] = 0; if (thing[j] == T_CACTUS && far(j, i) < 5) thing[j] = T_NONE; mark[j] = 0; by(j, c); } });
	for (int k = 0; k < 3; k++) { int u = spawn(U_HOLDER, i, c, (int)P.orb_holder_hp); us[u].act = 0; us[u].wait = rng.f() * 3; } return c;
}
void tryOrb() {                              // emptiness is their cue
	if (++stamp == 0) { std::fill(seen.begin(), seen.end(), 0); stamp = 1; }
	std::vector<int> patch; auto empty = [&](int i) { if (!isSand(i) || thing[i] == T_CACTUS || thing[i] == T_TREE || thing[i] == T_BUILDING || thing[i] == T_RING) return false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && wet(j)) return false; } return true; };
	for (int s = 0; s < N; s++) { if (seen[s] == stamp || !isSand(s)) continue; patch.clear(); patch.push_back(s); seen[s] = stamp; int clear = 0; int orbHere = 0;
		for (size_t k = 0; k < patch.size(); k++) { int i = patch[k]; if (empty(i)) clear++; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && !wet(j) && seen[j] != stamp && (isSand(j) || smooth[j] > 0.8f)) { seen[j] = stamp; patch.push_back(j); } } }
		if (clear < P.orb_patch || !rng.p(P.orb_spawn)) continue; float md = 1e9f; int mx = patch[patch.size() / 2]; (void)md;
		for (Colony &c : cs) if (c.alive && c.kind == C_ORB) { int o = id(c.x, c.y); if (seen[o] == stamp && far(o, mx) < 999) { for (int i : patch) if (i == o) orbHere = 1; } }
		if (orbHere) continue; int best = -1, bn = 0;
		for (int t = 0; t < 60; t++) { int i = patch[rng.i((int)patch.size())]; int n = countDisc(i % W, i / W, 9, [&](int j) { return empty(j); }); if (n > bn) { bn = n; best = i; } }
		if (best >= 0 && bn > 185) { int c = raiseOrb(best, 0, 0); say(E_BIRTH, c, best % W, best / W, "Over empty sand, " + cs[c].name + " comes into alignment"); }
	}
}
bool holderHates(int i, bool &hated) const {
	u8 t = thing[i]; hated = false; if (t == T_CACTUS || t == T_BUILDING || t == T_RING) { hated = true; return true; } if (t == T_TREE) return true;
	for (int o = uhead[i]; o >= 0; o = us[o].nxt) if (us[o].k == U_ORC || us[o].k == U_CAP || us[o].k == U_TENDER || us[o].k == U_HULK) { hated = true; return true; } return false;
}
void slam(int u, int i, int dmg) { Unit &a = us[u]; if (solid(i)) { hitThing(i, dmg + (thing[i] == T_BUILDING ? 3 : 0), u, a.col); return; } for (int o = uhead[i]; o >= 0; o = us[o].nxt) if (us[o].k == U_ORC || us[o].k == U_CAP || us[o].k == U_TENDER || us[o].k == U_HULK) { hurt(o, dmg, a.col); return; } }
void holder(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; a.age += DT; float cx = C.x + 0.5f, cy = C.y + 0.5f;
	if (a.wait > 0) { a.wait -= DT; if (a.wait > 0) return; }
	if (a.act == 0) {                        // at the orb: mend, then launch
		if (a.hp < a.mhp && C.store > 2 && a.top < 6) { a.hp++; C.store -= 0.25f; a.wait = 0.5f; a.top += 1; return; }
		float an = rng.f() * 6.2832f; place(a, u, cx + cosf(an) * 0.6f, cy + sinf(an) * 0.6f); a.spd = 3; a.top = 3; a.act = 1; a.food = 0; return;
	}
	if (a.act == 1) {                        // the dance
		float dx = a.fx - cx, dy = a.fy - cy, r = hypotf(dx, dy); if (r < 0.01f) { dx = 1; r = 1; dy = 0; } float ux = dx / r, uy = dy / r, hx = -uy * a.spin * r + ux * spiralGap(C) / 6.2832f, hy = ux * a.spin * r + uy * spiralGap(C) / 6.2832f; float l = hypotf(hx, hy); hx /= l; hy /= l;
		if ((tick + u) % 4 == 0) { a.tgt = -1; float bd = 1e9f; int R = 4 + (int)(2 * C.pol[P_FIGHT]); for (int yy = -R; yy <= R; yy++) for (int xx = -R; xx <= R; xx++) { int x = a.x + xx, y = a.y + yy; if (!in(x, y)) continue; int i = id(x, y); if (!thing[i] && uhead[i] < 0) continue; bool h; if (holderHates(i, h)) { float d = (float)(xx * xx + yy * yy); if (d < bd && (h || d <= 4)) { bd = d; a.tgt = i; } } } }
		if (a.tgt >= 0) { float tx = a.tgt % W + 0.5f - a.fx, ty = a.tgt / W + 0.5f - a.fy, tl = std::max(0.01f, hypotf(tx, ty)); hx += tx / tl * 1.5f; hy += ty / tl * 1.5f; l = std::max(0.01f, hypotf(hx, hy)); hx /= l; hy /= l; }
		float s = smoothRoad(id(a.x, a.y)); if (s >= 0.97f) a.spd += P.orb_accel * DT; else a.spd -= P.orb_drag * (1 - std::max(0.f, s)) * DT;
		if (C.tier >= 3) for (int b = 0; b < 4; b++) { float ba = b * 1.5708f + 0.785f, bx = cx + cosf(ba) * 7, by_ = cy + sinf(ba) * 7; if (hypotf(a.fx - bx, a.fy - by_) < 1.2f && a.age - a.food > 0.8f) { a.spd += 0.9f; a.food = a.age; } }
		if (wet(id(a.x, a.y))) { int nc = (a.y / 8) * NW + a.x / 8; noise[nc] += P.noise_orb * DT; }
		if (a.spd <= 0) { stopRun(a); return; } a.top = std::max(a.top, a.spd); float left = a.spd * DT;
		while (left > 0) { float st = std::min(left, 0.25f); left -= st; float nx = a.fx + hx * st, ny = a.fy + hy * st; if (nx < 0 || ny < 0 || nx >= W || ny >= H) { stopRun(a); return; } int j = id((int)nx, (int)ny);
			if (j != id(a.x, a.y)) { if (smoothRoad(j) < 0) { stopRun(a); return; } bool h, hit = solid(j); if (!hit) hit = holderHates(j, h); if (hit) { slam(u, j, 1 + (int)(a.spd / 5)); if (a.k) stopRun(a); return; } } place(a, u, nx, ny); }
		return;
	}
	if (a.act == 2) {                        // tasks: slam what stands beside it, or smooth
		int t = -1; for (int yy = -1; yy <= 1; yy++) for (int xx = -1; xx <= 1; xx++) if (in(a.x + xx, a.y + yy)) { int i = id(a.x + xx, a.y + yy); bool h; if ((t < 0 || thing[t] == T_TREE) && holderHates(i, h)) t = i; }
		if (t >= 0) { slam(u, t, 2); if (!a.k) return; } else if (a.val >= 1) { a.val -= 1; smoothAt(a.fx, a.fy, 1.6f, P.orb_smooth * C.pol[P_SACRED], P.orb_dry, a.col); cs[a.col].works++; did(DO_SMOOTH, id(a.x, a.y)); }
		if (--a.carry > 0) { a.wait = 0.6f; return; } a.act = 3; a.food = 0; return;
	}
	// home, floating straight back; water that isn't still is gone around by drifting
	float dx = cx - a.fx, dy = cy - a.fy, d = hypotf(dx, dy), st = (2.2f + 1.2f * (smooth[id(a.x, a.y)] > 0.8f)) * DT; a.food += DT;
	if (d < 0.8f) { C.store = std::min(cap(C), C.store + a.val); a.val = 0; a.act = 0; a.top = 0; a.wait = 1; return; }
	place(a, u, a.fx + dx / d * st, a.fy + dy / d * st);
}
float cap(const Colony &C) const { return 60.f + 60.f * C.tier; }
void stopRun(Unit &a) { a.val += std::max(0.f, a.top - 3) * P.orb_earn; a.spd = 0; a.act = 2; a.carry = (u8)(1 + rng.i(3)); a.wait = 0.6f; }
void orbThink(int c) {
	Colony &C = cs[c]; C.alarm = std::max(0.f, C.alarm - 1);
	if (C.aux <= 0) { shatter(c, false); return; }
	// orcs and old caps beside the orb strike it; it is hit by whoever stands under it
	int hits = 0, who = 0; unitsNear(C.x, C.y, 2.6f, [&](int u, float) { Unit &a = us[u]; if ((a.k == U_ORC || a.k == U_CAP || a.k == U_HULK) && a.col != c) { hits += a.k == U_HULK ? 4 : 2; who = a.col; } }); if (hits) { C.aux -= hits; C.alarm = 10; if (C.aux <= 0) { cs[who].kills++; shatter(c, false); C.end = "was brought down by " + cs[who].name; return; } } else C.aux = std::min(P.orb_hp * C.tier, C.aux + 0.05f);
	if (wet(id(C.x, C.y)) && depth[id(C.x, C.y)] < 4) { }                 // it floats: water below it changes nothing
	C.store = std::min(cap(C), C.store + P.orb_trickle); float owe = P.orb_upkeep * C.pop; float pay = std::min(C.debt, C.store); C.debt -= pay; C.store -= pay; pay = std::min(owe, C.store); C.store -= pay; C.debt += owe - pay;
	if (C.debt >= P.orb_cost && C.pop) { C.debt -= P.orb_cost; for (size_t u = 0; u < us.size(); u++) if (us[u].k == U_HOLDER && us[u].col == c) { kill((int)u); break; } } if (!C.pop) C.debt = 0;
	if (C.store >= P.orb_cost + (C.pop > 8 ? 12 : 0) && C.pop < 3 + C.area / P.orb_room) {   // more floor, more dancers
		 C.store -= P.orb_cost; int u = spawn(U_HOLDER, id(C.x, C.y), c, (int)(P.orb_holder_hp * (C.pol[P_MIX] > 1.25f ? 1.5f : 1.f))); us[u].act = 0; }
	if (C.tier == 1 && C.area >= P.orb_t2) { C.tier = 2; int ab = countDisc(C.x, C.y, 26, [&](int i) { return depth[i] >= 4; }), rough = countDisc(C.x, C.y, 16, [&](int i) { return thing[i] == T_CACTUS || thing[i] == T_TREE; });
		C.path = ab > 60 ? 3 : rough > 22 ? 2 : 1; static const char *nm[] = {"", "takes up the Close dance", "takes up the Wide dance", "learns to ride the still water"}; say(E_TIER, c, C.x, C.y, C.name + " catches a moon and " + nm[C.path]); }
	else if (C.tier == 2 && C.area >= P.orb_t3) { C.tier = 3; say(E_TIER, c, C.x, C.y, C.name + " catches a second moon; the ring roads light up"); }
	else if (C.tier == 3 && C.area < P.orb_t3 * 0.6f) C.tier = 2; else if (C.tier == 2 && C.area < P.orb_t2 * 0.5f) C.tier = 1;
	// A full orb on a floor that will not grow does not sit still: it rolls away.
	if (C.goal < 0 && C.aux2 <= 0) { bool stuck = C.store > cap(C) * 0.55f && C.pop + 1 >= 3 + C.area / P.orb_room && C.area < P.orb_align; C.raid = stuck ? C.raid + 1 : std::max(0.f, C.raid - 0.5f); if (C.raid > P.orb_roll_s) { C.raid = 0; int best = -1; float bv = -1e9f; for (int t = 0; t < 160; t++) { int x = C.x + rng.i(141) - 70, y = C.y + rng.i(141) - 70; if (!in(x, y)) continue; int i = id(x, y); if (wet(i) || far(i, id(C.x, C.y)) < 30) continue; float v = -0.01f * far(i, id(C.x, C.y)); disc(x, y, 8, [&](int j, float) { if (wet(j)) v -= 0.03f; else if (thing[j] == T_NONE) v += 0.006f + (isSand(j) ? 0.014f : 0) - (isForest(j) ? 0.004f : 0); if (smooth[j] > 0.8f) v -= 0.02f; }); if (v > bv) { bv = v; best = i; } } if (best >= 0) { C.goal = best; C.debt = 0; C.fxx = C.x + 0.5f; C.fyy = C.y + 0.5f; say(E_WONDER, c, C.x, C.y, C.name + " has worn its floor perfect, and rolls away to find another"); } } }
	if (C.tier == 3 && C.area >= P.orb_align && C.store > 40 && C.aux2 <= 0) { C.aux2 = 30; say(E_WONDER, c, C.x, C.y, "The three orbs of " + C.name + " begin to align"); }
	if (C.aux2 > 0) { C.aux2 -= 1; if (C.aux2 <= 0) shatter(c, true); }
}
void rollOrb(int c) {                         // the orb itself on the move, smoothing a road beneath it
	Colony &C = cs[c]; float tx = C.goal % W + 0.5f - C.fxx, ty = C.goal / W + 0.5f - C.fyy, l = hypotf(tx, ty); if (l < 1) { C.goal = -1; say(E_WONDER, c, C.x, C.y, C.name + " comes to rest"); smoothAt(C.x, C.y, 7, 0.8f, 0.3f, c); C.store *= 0.6f; return; }
	float s = 1.6f * DT; C.fxx += (tx / l + 0.55f * -ty / l * sinf(now * 0.12f)) * s; C.fyy += (ty / l + 0.55f * tx / l * sinf(now * 0.12f)) * s; C.fxx = std::min(W - 1.f, std::max(0.f, C.fxx)); C.fyy = std::min(H - 1.f, std::max(0.f, C.fyy)); int x = (int)C.fxx, y = (int)C.fyy; if (x == C.x && y == C.y) return; C.x = (i16)x; C.y = (i16)y;
	disc(x, y, 2.2f, [&](int i, float) { if (solid(i)) hitThing(i, 5, -1, c); }); smoothAt((float)x, (float)y, 2, 0.3f, 0.12f, c);
}
void moons(int c) {
	Colony &C = cs[c]; for (int m = 0; m < C.tier - 1 && m < 2; m++) { if (C.stop[m] > 0) { C.stop[m] -= DT; continue; } float r = 5.f + m * 4, w = (m ? -0.55f : 0.8f); float &an = m ? C.hungry : C.ang; an += w * DT; float x = C.x + 0.5f + cosf(an) * r, y = C.y + 0.5f + sinf(an) * r; if (x < 0 || y < 0 || x >= W || y >= H) continue; int i = id((int)x, (int)y); bool h; if (thing[i] == T_BUILDING || holderHates(i, h)) { int hitU = -1; for (int o = uhead[i]; o >= 0; o = us[o].nxt) if (us[o].col != c && us[o].k != U_HOLDER) hitU = o; if (solid(i)) hitThing(i, 3, -1, c); else if (hitU >= 0) hurt(hitU, 2, c); C.stop[m] = 5; } }
}
void shatter(int c, bool aligned) {
	Colony &C = cs[c]; if (!C.alive) return; int x = C.x, y = C.y; std::string nm = C.name;
	if (aligned) {
		// the wave leaves rings: smooth bands with broken dunes between them
		disc(x, y, 24, [&](int i, float d) { if (wet(i)) { if (depth[i] < 1.6f && thing[i] == T_NONE && rng.p(0.12f)) toLand(i, c, 0); return; } float v = 0.75f * (1 - d / 24); bool crack = ((int)(d * 0.5f) & 1) || rng.p(0.25f); smooth[i] = crack ? 0.2f : std::min(1.f, smooth[i] + v); arid[i] = std::min(1.f, arid[i] + v * 0.35f); roots[i] = std::max(0.f, roots[i] - v * 0.5f); mark[i] = 0; by(i, c); if (rng.p(v)) { if (thing[i] == T_TREE || thing[i] == T_CACTUS || thing[i] == T_RING || thing[i] == T_BUILDING) hitThing(i, 12, -1, c); else if (thing[i] == T_STUMP || thing[i] == T_BERRY) thing[i] = T_NONE; } });
		std::vector<int> v; unitsNear(x, y, 20, [&](int u, float) { if (us[u].col != c && us[u].k != U_FISH) v.push_back(u); }); for (int u : v) hurt(u, 3, c);
	}
	for (size_t u = 0; u < us.size(); u++) if (us[u].k == U_HOLDER && us[u].col == c) kill((int)u);
	finish(c, aligned ? "aligns, and shatters across the world" : "is brought down"); drop(I_SPARK, id(x, y), 20);
	if (!aligned) return; int made = 0;
	for (int t = 0; t < 900 && made < 3; t++) { int i = rng.i(N); int dd = far(i, id(x, y)); if (dd < 45 || !isSand(i)) continue; if (countDisc(i % W, i / W, 6, [&](int j) { return isSand(j) && smooth[j] < 0.5f; }) < 88) continue; bool near = false; for (Colony &o : cs) if (o.alive && o.kind == C_ORB && far(id(o.x, o.y), i) < 34) near = true; if (near) continue; int n = raiseOrb(i, c, 30); say(E_BIRTH, n, i % W, i / W, "A shard of " + nm + " comes to rest and calls itself " + cs[n].name); made++; }
}
