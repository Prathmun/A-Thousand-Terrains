// THE KITH, the meadow people. My design (see docs/meadow-people.md).
// Their story: in the beginning everything was alone, until one root touched another. The
// world is not a thing but the knots between things. So their geometry is the web: rings of
// mushrooms joined by threads, always reaching for the third point that closes a triangle.
// Inside a closed triangle the ground remembers how to grow, and roots climb above what the
// moisture could feed. It turns meadow into forest, which is what ends them: rings live on
// open meadow, and forest calls orcs.
//
// They rise from what others leave: rotting stumps and the dead. A web IS a colony. Cut it
// in two and there are two peoples; let two webs touch and they become one.
// Tiers: web -> old web (Old Caps guard it, and it takes a path) -> great web (it fruits,
// and its spores cross water). The bigger the web, the likelier blight starts, and blight
// travels along the threads: connection is both their strength and what kills them.
// Paths, at tier 2: 1 Grove-tenders (wood stands thicker), 2 Thorn-knit (dry ground: cacti
// guard the web and the soil heals fast), 3 Marsh-knit (threads cross shallows and close them).

int addNode(int i, int c) {
	int k = -1; for (size_t j = 1; j < nodes.size(); j++) if (!nodes[j].alive) { k = (int)j; break; } if (k < 0) { k = (int)nodes.size(); nodes.emplace_back(); }
	Node n; n.alive = 1; n.x = (i16)(i % W); n.y = (i16)(i / W); n.col = c; n.hp = 14 + 6.f * cs[c].tier; nodes[k] = n; if (wet(i)) toLand(i, c, 0.3f); thing[i] = T_RING; tcol[i] = (u16)k; item[i] = I_NONE; mark[i] = 0; webDirty = true; cs[c].works++; return k;
}
void addEdge(int a, int b) { if (a == b) return; for (Edge &e : edges) if ((e.a == a && e.b == b) || (e.a == b && e.b == a)) return; Edge e; e.a = a; e.b = b; edges.push_back(e); webDirty = true; }
void killNode(int k, const char *) {
	Node &n = nodes[k]; if (!n.alive) return; n.alive = 0; int i = id(n.x, n.y); if (thing[i] == T_RING) thing[i] = T_NONE;
	for (size_t e = 0; e < edges.size();) if (edges[e].a == k || edges[e].b == k) { edges[e] = edges.back(); edges.pop_back(); } else e++; webDirty = true;
}
int raiseWeb(int i, int parent) { int c = found(C_KITH, i % W, i / W, parent); cs[c].store = P.kith_node_cost * 2.2f; addNode(i, c); for (int k = 0; k < 2; k++) spawn(U_TENDER, i, c, 4); return c; }
void tryRing(int i, bool warren = false) {   // called when a stump, or a rabbit on fallow meadow, finishes rotting
	if (wet(i) || solid(i) || roots[i] < 0.12f) return; int x = i % W, y = i / W; float n = 0; disc(x, y, 5, [&](int j, float) { if (thing[j] == T_STUMP) n++; if (warren && (item[j] == I_RABBIT || thing[j] == T_BERRY)) n += P.kith_warren; if (!wet(j) && (item[j] == I_ORC || item[j] == I_HULK)) n += item[j] == I_HULK ? 6 : 2; }); if (n < P.kith_stumps) return;
	bool taken = countUnits(x, y, 5, U_ORC) > 0; disc(x, y, 9, [&](int j, float) { if (thing[j] == T_RING) taken = true; }); if (taken) return; disc(x, y, 3, [&](int j, float) { if (thing[j] == T_BUILDING) taken = true; }); if (taken) return;
	disc(x, y, 3, [&](int j, float) { if (thing[j] == T_STUMP) thing[j] = T_NONE; }); int c = raiseWeb(i, 0); say(E_BIRTH, c, x, y, (warren ? "In a meadow left to the rabbits, " : "Among the stumps, ") + cs[c].name + " puts out its first thread");
}
bool webGround(const Colony &C, int i) const { if (thing[i] == T_BUILDING || thing[i] == T_RING || smooth[i] > 0.9f) return false; if (wet(i)) return C.path == 3 && depth[i] < 1.4f; return roots[i] > 0.1f || moist[i] > 0.12f || C.path == 2; }
void extendWeb(int c) {
	Colony &C = cs[c]; std::vector<int> mine; for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive && nodes[k].col == c) mine.push_back((int)k); if (mine.empty()) return;
	int ten = -1; for (size_t u = 0; u < us.size(); u++) if (us[u].k == U_TENDER && us[u].col == c && us[u].act != A_PLANT && us[u].wait < 3) { ten = (int)u; if (rng.p(0.4f)) break; } if (ten < 0) return;
	float L = 5.6f + 1.6f * C.pol[P_RANGE]; int best = -1, ba = 0, bb = 0; float bv = -1e9f;
	for (int t = 0; t < 36; t++) {
		int a = mine[rng.i((int)mine.size())], b = 0; float x, y; const Node &A = nodes[a]; std::vector<int> nb; for (Edge &e : edges) { if (e.a == a) nb.push_back(e.b); if (e.b == a) nb.push_back(e.a); } if (nb.size() >= 6) continue;
		if (nb.empty()) { float an = rng.f() * 6.2832f; x = A.x + cosf(an) * L; y = A.y + sinf(an) * L; }
		else { b = nb[rng.i((int)nb.size())]; const Node &B = nodes[b]; float dx = (float)B.x - A.x, dy = (float)B.y - A.y, s = rng.p(0.5f) ? 0.866f : -0.866f; x = A.x + dx * 0.5f - dy * s; y = A.y + dy * 0.5f + dx * s; float l = hypotf(x - A.x, y - A.y); if (l > 1) { x = A.x + (x - A.x) / l * L; y = A.y + (y - A.y) / l * L; } }
		int X = (int)lroundf(x) + rng.i(3) - 1, Y = (int)lroundf(y) + rng.i(3) - 1; if (!in(X, Y)) continue; int i = id(X, Y); if (!webGround(C, i)) continue; bool close = false; float v = 0;
		for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive) { float d = hypotf((float)nodes[k].x - X, (float)nodes[k].y - Y); if (d < L * 0.68f) close = true; else if (d < L * 1.35f) v += nodes[k].col == c ? 0.8f : 3.f; } if (close) continue;
		disc(X, Y, 3, [&](int j, float) { if (isGrass(j)) v += 0.12f; if (mark[j]) v -= 0.10f; if (thing[j] == T_STUMP) v += 0.3f; if (thing[j] == T_BUILDING) v -= 0.5f; if (isSand(j)) v += C.path == 2 ? 0.08f : -0.05f; if (wet(j)) v += C.path == 3 ? 0.08f : -0.08f; }); v += rng.f() * 0.6f; if (v > bv) { bv = v; best = i; ba = a; bb = b; } }
	if (best < 0) { C.debt += 1; return; } C.debt = 0;
	Unit &a = us[ten]; a.act = A_PLANT; a.tgt = best; a.tun = ba; a.tuid = (u32)bb; a.plen = a.ppos = 0; a.val = 0; a.party = 1; C.store -= P.kith_node_cost;
}
void tender(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; a.age += DT; int here = id(a.x, a.y); auto pass = [&](int j) { return (!wet(j) || (C.path == 3 && depth[j] < 1.5f)) && thing[j] != T_BUILDING && thing[j] != T_RING; };
	if (wet(here) && C.path != 3) { hurt(u, 1, 0); if (!a.k) return; }
	if (!walkOn(a, u, 2.2f, pass)) return; here = id(a.x, a.y); if (a.act != A_PLANT && lulled(a)) return;
	if (a.act == A_PLANT) {
		if (here == a.tgt || far(here, a.tgt) <= 1) {
			int t = a.tgt; bool ok = nodes[a.tun].alive && webGround(C, t); a.act = 0; a.party = 0; if (!ok) return; if (thing[t] == T_TREE || thing[t] == T_CACTUS) thing[t] = T_NONE; int k = addNode(t, a.col); nodes[k].age = 0; did(DO_GROW, t); float L = 5.6f + 1.6f * C.pol[P_RANGE]; addEdge(k, a.tun);
			for (size_t j = 1; j < nodes.size(); j++) if (nodes[j].alive && (int)j != k) { float d = hypotf((float)nodes[j].x - nodes[k].x, (float)nodes[j].y - nodes[k].y); if (d < L * 1.35f) addEdge(k, (int)j); } a.wait = 2; return; }
		int goal = a.tgt; flood4(here, 1500, pass, [&](int j, int) { return j == goal; }); if (seen[goal] != stamp) { a.act = 0; a.party = 0; C.store += P.kith_node_cost * 0.5f; return; } route(a, goal, false); return;
	}
	if (a.act == A_SOW) { a.act = 0; if (thing[here] == T_NONE && isGrass(here) && rng.p(0.6f)) { thing[here] = T_BERRY; tage[here] = now; did(DO_TEND, here); } a.wait = 1.5f; return; }
	bool danger = false; unitsNear(a.x, a.y, 3, [&](int o, float) { if (us[o].k == U_ORC && !us[o].sleep) danger = true; });
	if (danger && a.top < a.age) {           // a breath of spores, and run for the web
		a.top = a.age + 14; unitsNear(a.x, a.y, 2.5f, [&](int o, float) { if (us[o].k == U_ORC && rng.p(0.6f)) { us[o].wait = 5; us[o].sleep = 1; } }); }
	int best = -1; int home = id(C.x, C.y); for (int t = 0; t < 8; t++) { int k = rng.i((int)nodes.size()); if (k && nodes[k].alive && nodes[k].col == a.col) { home = id(nodes[k].x, nodes[k].y); break; } }
	flood4(here, 260, pass, [&](int j, int s) { if (s > 3 && tend[j] == a.col && thing[j] == T_NONE && isGrass(j) && rng.p(0.04f)) { best = j; return true; } if (j == home) { best = j; return true; } return false; });
	if (best >= 0) { route(a, best, !pass(best)); a.act = A_SOW; if (a.plen > 12) a.plen = 12; a.wait = rng.r(0.3f, 1.6f); } else stroll(a, u, 0.5f, 2, pass);
}
void oldCap(int u) {                         // a slow guardian: walks to whatever ring is being broken
	Unit &a = us[u]; Colony &C = cs[a.col]; a.age += DT; int here = id(a.x, a.y); auto pass = [&](int j) { return !wet(j) && thing[j] != T_BUILDING && thing[j] != T_RING; }; if (wet(here)) { hurt(u, 1, 0); if (!a.k) return; }
	if (!walkOn(a, u, 1.3f, pass)) return; here = id(a.x, a.y); int foe = -1; unitsNear(a.x, a.y, 1.6f, [&](int o, float) { u8 k = us[o].k; if (k == U_ORC || k == U_HOLDER || k == U_HULK) foe = o; }); if (foe >= 0) { a.wait = 1.1f; a.face = us[foe].x < a.x; hurt(foe, 3, a.col); return; }
	for (int d = 0; d < 4; d++) { int j = step(here, d); if (j >= 0 && thing[j] == T_BUILDING) { a.wait = 1.1f; hitThing(j, 4, u, a.col); return; } }
	if (C.alarm > 0) { int g = -1; flood4(here, 1600, pass, [&](int j, int) { for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (us[o].k == U_ORC || us[o].k == U_HOLDER) { g = j; return true; } return false; }); if (g >= 0) { route(a, g, true); return; } }
	int g = -1; flood4(here, 300, pass, [&](int j, int s) { if (s > 4 && tend[j] == a.col && rng.p(0.03f)) { g = j; return true; } return false; }); if (g >= 0) { route(a, g, false); a.wait = rng.r(2, 5); } else stroll(a, u, 1, 3, pass);
}
void webThink(int c) {
	Colony &C = cs[c]; C.alarm = std::max(0.f, C.alarm - 1); int n = 0, caps = C.elite; float gain = 0; long sx = 0, sy = 0;
	for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive && nodes[k].col == c) { Node &d = nodes[k]; n++; sx += d.x; sy += d.y; float g = 0; disc(d.x, d.y, 3.6f, [&](int i, float) { if (isGrass(i)) g += thing[i] == T_BERRY ? 3.f : 1.f; if (!wet(i) && (item[i] == I_ORC || item[i] == I_BOAR || item[i] == I_RABBIT || item[i] == I_HULK || item[i] == I_CRAB) && rng.p(0.03f)) { gain += item[i] == I_HULK ? 30.f : 3.f; item[i] = I_NONE; } }); d.food = g; gain += g * P.kith_sap; d.age += 1; if (d.hp < 14 + 6 * C.tier) d.hp += 0.05f;
		if (g < 4 && d.age > 240 && rng.p(0.0014f)) killNode((int)k, "was shaded out"); }          // closed-in forest starves a ring
	C.area = n; if (!n) { for (size_t u = 0; u < us.size(); u++) if (us[u].k && us[u].col == c) kill((int)u); finish(c, C.aux > 0 ? "is lost to the blight" : "comes undone"); return; }
	C.x = (i16)(sx / n); C.y = (i16)(sy / n); C.store = std::min(C.store + gain - 0.012f * C.pop, 40.f + 8 * n); C.aux = std::max(0.f, C.aux - 1);
	if (C.store < 0) { C.store = 0; if (C.pop && rng.p(0.03f)) for (size_t u = 0; u < us.size(); u++) if (us[u].k && us[u].col == c) { kill((int)u); break; } }
	if (C.tier == 1 && n >= P.kith_t2) { C.tier = 2; int dry = 0, wt = 0; for (Node &d : nodes) if (d.alive && d.col == c) disc(d.x, d.y, 4, [&](int i, float) { if (wet(i)) wt++; else if (isSand(i) || smooth[i] > 0.8f) dry++; }); C.path = dry > n * 9 ? 2 : wt > n * 8 ? 3 : 1; static const char *nm[] = {"", "Grove-tenders", "Thorn-knit", "Marsh-knit"}; say(E_TIER, c, C.x, C.y, C.name + " grows old enough to be called " + nm[C.path]); }
	else if (C.tier == 2 && n >= P.kith_t3) { C.tier = 3; C.raid = now + P.kith_fruit_s * 0.5f; say(E_TIER, c, C.x, C.y, C.name + " is a great web now; its caps begin to glow"); }
	else if (C.tier == 3 && n < P.kith_t3 * 0.5f) C.tier = 2;
	int want = 2 + (int)(n * 0.45f * C.pol[P_GROW]); if (C.pop - caps < want && C.store > P.kith_cost + 2) { C.store -= P.kith_cost; for (Node &d : nodes) if (d.alive && d.col == c && rng.p(2.f / n)) { spawn(U_TENDER, id(d.x, d.y), c, 4); break; } }
	if (C.tier >= 2 && caps < (int)(n / 9.f * C.pol[P_FIGHT] * (C.path == 1 ? 1.4f : 1.f)) + (C.pol[P_MIX] > 1.2f) && C.store > 24) { C.store -= 22; for (Node &d : nodes) if (d.alive && d.col == c && rng.p(2.f / n)) { spawn(U_CAP, id(d.x, d.y), c, 22); break; } }
	if (C.store >= P.kith_node_cost * 1.3f && rng.p(0.25f * C.pol[P_SACRED])) extendWeb(c);
	if (C.tier == 3 && now >= C.raid && C.store > 30) { C.raid = now + P.kith_fruit_s * rng.r(0.7f, 1.4f); int made = 0; for (int t = 0; t < 400 && made < 2; t++) { int x = C.x + rng.i(161) - 80, y = C.y + rng.i(161) - 80; if (!in(x, y)) continue; int i = id(x, y); if (far(i, id(C.x, C.y)) < 30 || !isGrass(i) || solid(i) || nearClan(x, y, 0)) continue; bool near = false; disc(x, y, 10, [&](int j, float) { if (thing[j] == T_RING) near = true; }); if (near) continue; int k = raiseWeb(i, c); say(E_BIRTH, k, x, y, "Spores of " + C.name + " settle, and " + cs[k].name + " begins"); made++; } if (made) C.store -= 20; }
}
template <class F> void alongEdge(const Edge &e, F f) const { const Node &a = nodes[e.a], &b = nodes[e.b]; int n = std::max(abs(a.x - b.x), abs(a.y - b.y)); for (int k = 1; k < n; k++) f(id(a.x + (int)lroundf((float)(b.x - a.x) * k / n), a.y + (int)lroundf((float)(b.y - a.y) * k / n))); }
void webTick() {                             // once a second: strain, blight, and who belongs with whom
	for (size_t k = 0; k < edges.size();) {
		Edge &e = edges[k]; e.age += 1; const Node &a = nodes[e.a], &b = nodes[e.b]; int n = std::max(1, std::max(abs(a.x - b.x), abs(a.y - b.y))); float t = rng.f(); int i = id((int)lroundf(a.x + (b.x - a.x) * t), (int)lroundf(a.y + (b.y - a.y) * t)); (void)n;
		bool bad = mark[i] || smooth[i] > 0.85f || thing[i] == T_BUILDING || (wet(i) && !(cs[a.col].path == 3 && depth[i] < 1.6f)); e.strain = std::max(0.f, e.strain + (bad ? 0.14f : -0.03f));
		if (mark[i] && rng.p(0.05f)) mark[i] = 0;                                 // threads slowly unwrite the page
		if (e.strain >= 1) { by(i, a.col); edges[k] = edges.back(); edges.pop_back(); webDirty = true; continue; }
		Node &A = nodes[e.a], &B = nodes[e.b]; if (A.blight > 0 && B.blight <= 0 && B.immune <= 0 && rng.p(P.blight_spread)) B.blight = 0.1f; else if (B.blight > 0 && A.blight <= 0 && A.immune <= 0 && rng.p(P.blight_spread)) A.blight = 0.1f; k++;
	}
	for (size_t k = 1; k < nodes.size(); k++) { Node &d = nodes[k]; if (!d.alive) continue; if (d.immune > 0) d.immune -= 1; Colony &C = cs[d.col];
		if (d.blight > 0) { d.blight += 1; C.aux = 60; if (rng.p(0.006f)) { d.blight = 0; d.immune = 900; } else if (d.blight > P.blight_s) { disc(d.x, d.y, 3, [&](int i, float) { cutRoots(i, 0.22f, 0); if (thing[i] == T_TREE && rng.p(0.4f)) { thing[i] = T_STUMP; tage[i] = now; } }); killNode((int)k, "rotted"); } }
		else if (d.immune <= 0 && C.area > 6 && rng.p(P.blight_rate * C.area)) { d.blight = 0.1f; say(E_BLIGHT, d.col, d.x, d.y, "Blight takes hold in " + C.name); } }
	if (!webDirty) return; webDirty = false;
	std::vector<int> root(nodes.size()); for (size_t k = 0; k < root.size(); k++) root[k] = (int)k; auto find = [&](int k) { while (root[k] != k) k = root[k] = root[root[k]]; return k; }; for (Edge &e : edges) root[find(e.a)] = find(e.b);
	std::map<int, std::map<int, int>> tally; std::map<int, int> size; for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive) { int r = find((int)k); tally[r][nodes[k].col]++; size[r]++; }
	std::vector<std::pair<int, int>> order; for (auto &p : size) order.push_back({-p.second, p.first}); std::sort(order.begin(), order.end()); std::map<int, bool> used; std::map<int, int> give;
	for (auto &o : order) { int r = o.second, bc = 0; float bv = -1; for (auto &p : tally[r]) if (!used[p.first]) { float v = (float)p.second; if (v > bv) { bv = v; bc = p.first; } }
		if (!bc && size[r] < 5) { give[r] = tally[r].begin()->first; continue; }   // a loose strand is still kin
		if (!bc) { int from = tally[r].begin()->first; int nx = 0, ny = 0; for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive && find((int)k) == r) { nx = nodes[k].x; ny = nodes[k].y; break; } bc = found(C_KITH, nx, ny, from); float sh = (float)size[r] / std::max(1, size[r] + cs[from].area); cs[bc].store = cs[from].store * sh; cs[from].store *= 1 - sh; cs[bc].path = cs[from].path; cs[bc].tier = size[r] >= P.kith_t2 ? 2 : 1; if (size[r] > 2) say(E_SPLIT, bc, nx, ny, "A cut thread: " + cs[bc].name + " parts from " + cs[from].name); }
		used[bc] = true; give[r] = bc; for (auto &p : tally[r]) if (p.first != bc && !used[p.first] && cs[p.first].alive) { bool all = true; for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive && nodes[k].col == p.first && find((int)k) != r) all = false; if (all) { cs[bc].store += cs[p.first].store; for (Unit &a : us) if (a.k && a.col == p.first) { a.col = bc; cs[p.first].pop--; cs[bc].pop++; } used[p.first] = true; int px = cs[p.first].x, py = cs[p.first].y; std::string was = cs[p.first].name; finish(p.first, "is joined to " + cs[bc].name); events.back().kind = E_JOIN | (events.back().kind & 0x80); (void)px; (void)py; } } }
	for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive) nodes[k].col = give[find((int)k)];
	for (Unit &a : us) if ((a.k == U_TENDER || a.k == U_CAP)) { int bd = 1 << 30, bc = a.col; for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive) { int d = abs(nodes[k].x - a.x) + abs(nodes[k].y - a.y); if (nodes[k].col == a.col) d -= 6; if (d < bd) { bd = d; bc = nodes[k].col; } } if (bc != a.col) { cs[a.col].pop--; a.col = bc; cs[bc].pop++; } }
	std::fill(tend.begin(), tend.end(), (u16)0); std::vector<std::vector<int>> adj(nodes.size()); for (Edge &e : edges) { adj[e.a].push_back(e.b); adj[e.b].push_back(e.a); u16 c = (u16)nodes[e.a].col; alongEdge(e, [&](int i) { tend[i] = c; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0) tend[j] = c; } }); }
	for (size_t k = 1; k < nodes.size(); k++) if (nodes[k].alive) disc(nodes[k].x, nodes[k].y, 2.3f, [&](int i, float) { tend[i] = (u16)nodes[k].col; });
	for (Edge &e : edges) for (int c : adj[e.a]) if (c > e.a && c > e.b && std::find(adj[e.b].begin(), adj[e.b].end(), c) != adj[e.b].end()) { const Node &A = nodes[e.a], &B = nodes[e.b], &D = nodes[c]; int x0 = std::min({A.x, B.x, D.x}), x1 = std::max({A.x, B.x, D.x}), y0 = std::min({A.y, B.y, D.y}), y1 = std::max({A.y, B.y, D.y}); auto s = [](int ax, int ay, int bx, int by, int px, int py) { return (bx - ax) * (py - ay) - (by - ay) * (px - ax); };
		for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) { int a = s(A.x, A.y, B.x, B.y, x, y), b = s(B.x, B.y, D.x, D.y, x, y), d = s(D.x, D.y, A.x, A.y, x, y); if ((a >= 0 && b >= 0 && d >= 0) || (a <= 0 && b <= 0 && d <= 0)) tend[id(x, y)] = (u16)A.col; } }
}
