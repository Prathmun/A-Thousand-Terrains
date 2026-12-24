// THE GROUND, wild things, the clock, god mode, saving.

void boar(int u) {
	Unit &a = us[u]; a.age += DT; int here = id(a.x, a.y); if (wet(here)) { hurt(u, 1, 0); if (!a.k) return; } auto pass = [&](int j) { return walk(j) && roots[j] > 0.35f; }; auto any = [&](int j) { return walk(j); };
	if (a.age > 900) { kill(u); return; } if (!walkOn(a, u, 1.5f, any)) return; here = id(a.x, a.y);
	int foe = -1; unitsNear(a.x, a.y, 1.2f, [&](int o, float) { if (o != u && (us[o].k == U_ORC || (us[o].k == U_BOAR && a.party))) foe = o; });
	if (foe >= 0 && (a.hp < a.mhp || a.party)) { a.wait = 1; a.face = us[foe].x < a.x; hurt(foe, 1, 0); return; }
	if (rng.p(0.15f)) a.party = countUnits(a.x, a.y, 4, U_BOAR) > 3;           // crowded boars turn on each other
	if (roots[here] < 0.45f) { int g = -1; flood4(here, 200, any, [&](int j, int) { if (isForest(j)) { g = j; return true; } return false; }); if (g >= 0) { route(a, g, !any(g)); return; } a.food += 3; if (a.food > 60) { kill(u); return; } }
	stroll(a, u, 0.8f, 3.5f, pass);
}
void rabbit(int u) {
	Unit &a = us[u]; a.age += DT; a.food += DT; int here = id(a.x, a.y); auto pass = [&](int j) { return walk(j); }; if (a.food > P.rabbit_starve_s || wet(here) || a.age > 1100) { kill(u); return; }
	if (!walkOn(a, u, 2.6f, pass)) return; here = id(a.x, a.y);
	if (a.food > P.rabbit_hungry_s) {
		if (thing[here] == T_BERRY) { thing[here] = T_NONE; a.food = 0; a.wait = 1.5f; if (rng.p(0.45f) && countUnits(a.x, a.y, 5, U_RABBIT) < 7) spawn(U_RABBIT, here, 0, 2); return; }
		int g = -1; flood4(here, 160, pass, [&](int j, int) { if (thing[j] == T_BERRY) { g = j; return true; } return false; }); if (g >= 0) { route(a, g, false); return; }
		if (a.food > P.rabbit_starve_s * 0.55f && roots[here] > 0.05f && !tend[here]) { cutRoots(here, 0.045f, 0); a.food -= 7; a.wait = 2.5f; return; }  // too many rabbits gnaw a meadow to sand
	}
	stroll(a, u, 0.4f, 2.6f, pass);
}

void spring(int at, u16 w) {                  // old roots, with no deep water left near them, break through to it
	int x = at % W, y = at / W, trees = countDisc(x, y, 4, [&](int j) { return thing[j] == T_TREE; }); if (trees < 9) return;
	float R = rng.r(4.5f, 7.5f); Noise n((u32)rng.next()); disc(x, y, R + 3, [&](int j, float d) { d += n.fbm(j % W / 4.f, j / W / 4.f) * 4; if (d > R || thing[j] == T_RING || thing[j] == T_BUILDING || thing[j] == T_CORAL) return; if (!wet(j)) toWater(j, w); if (wet(j)) deepen(j, std::min(3.2f, (R - d) * 0.8f), w); });
	breathe(); say(E_WONDER, w, x, y, w ? "The roots of " + cs[w].name + " find deep water, and a spring opens" : "Old roots find deep water, and a spring opens in the forest");
}
void updateTile(int i) {                     // once a second for every tile
	int x = i % W, y = i / W; u8 t = thing[i]; float r = rng.f();
	if (item[i]) { iage[i] += 1; float life = item[i] == I_HULK || item[i] == I_DREAMER ? P.corpse_s * 4 : item[i] == I_LOG ? 240 : item[i] == I_BOAR ? 90 : P.corpse_s; if (iage[i] > life) { if (wet(i) && item[i] == I_FISH && depth[i] > 1.4f) { raise(i, P.silt, 0, 1); for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && wet(j) && depth[j] > 1.4f) raise(j, P.silt * 0.4f, 0, 1); } } if (item[i] == I_RABBIT) tryRing(i, true); item[i] = I_NONE; } }
	if (wet(i)) {
		if (t == T_CORAL) { reefTile(i); return; }
		if (t == T_WEED && depth[i] < 3.9f) { int j = step(i, rng.i(4)); if (j >= 0 && depth[j] >= 3.5f && rng.p(P.kelp_wall * 10)) raise(j, 0.35f, 0, 2.6f); }   // kelp holds what sinks
		if (t == T_LANTERN) { if (depth[i] < 3.8f) thing[i] = T_NONE; else { noise[ncell(i)] += P.noise_lantern; if (rng.p(P.fish_rate * 14)) spawn(U_FISH, i, 0, 1); } return; }   // light, where there should be none
		if (t == T_NONE && depth[i] >= 4.5f && quiet[ncell(i)] > P.lantern_s && r < P.lantern_rate) { thing[i] = T_LANTERN; tage[i] = now; return; }
		if (t == T_NONE && depth[i] < 4 && rng.p(P.weed_rate * (depth[i] < 1.6f ? 3 : 1))) { thing[i] = T_WEED; tage[i] = now; }
		if (depth[i] < 4 && r < P.fish_rate && wetxy(x + 1, y) && wetxy(x, y + 1) && wetxy(x + 1, y + 1)) spawn(U_FISH, i, 0, 1);
		else if (depth[i] >= 1.3f) { int d = rng.i(4), j = step(i, d); if (j >= 0 && !wet(j) && roots[j] >= 0.42f) raise(i, P.leaf_fall * 4, 0, 1.2f); }   // leaf-fall builds a shelf under a living bank
		if (depth[i] < 1.6f) { int banks = 0; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && !wet(j) && roots[j] >= 0.42f) banks++; } float c = banks >= 2 ? P.reed_rate * (banks - 1) * (t == T_WEED ? 2.5f : 1) : 0; if (banks && fresh[ncell(i)] < P.coral_fresh) c += P.stale_fill * banks; if (tend[i]) c += P.reed_rate * 22 * (banks > 0); if (c > 0 && rng.p(c)) { bool reef = false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && thing[j] == T_CORAL) reef = true; } if (!reef) toLand(i, tend[i], 0.32f); } }
		return;
	}
	float sm = std::max(0.f, (smooth[i] - 0.5f) * 2), m = moist[i], R = roots[i]; u16 w = tend[i];
	if (flood[i] > 0) flood[i] = std::max(0.f, flood[i] - 0.0004f);
	if (w) {                                 // inside the web
		by(i, w); const Colony &C = cs[w]; float top = std::min(1.f, m + P.kith_above); if (R < top) roots[i] = std::min(top, R + P.kith_tend * C.pol[P_SACRED] * (C.tier == 3 ? 1.4f : 1)); if (smooth[i] > 0.5f) smooth[i] -= 0.0012f; arid[i] = std::max(0.f, arid[i] - (C.path == 2 ? 0.0022f : 0.0007f)); if (mark[i] && rng.p(0.003f)) mark[i] = 0;
	} else {
		float target = m * (1 - sm); if (R > target) { roots[i] = std::max(target, R - P.root_decay * (0.25f + R - target)); }
		else if (R < std::min(target, 0.55f)) { bool near = false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && (wet(j) || roots[j] > 0.12f)) near = true; } if (near && !mark[i]) roots[i] = R + P.grass_grow * (std::min(target, 0.55f) - R + 0.02f); }
	}
	if (R > 0.25f && arid[i] > 0) arid[i] = std::max(0.f, arid[i] - P.arid_heal * R * (sm > 0 ? 0.3f : 1));
	else if (arid[i] > 0) { int j = step(i, rng.i(4)); if (j >= 0 && !wet(j) && roots[j] > 0.35f) arid[i] = std::max(0.f, arid[i] - P.arid_heal * 1.6f * (sm > 0 ? 0.3f : 1)); }   // a green edge creeps into the dry
	if (R > 0.62f && mark[i] && rng.p(0.002f)) mark[i] = 0;                    // moss takes the letters back
	if (sm > 0 && R > 0.3f) smooth[i] = std::max(0.5f, smooth[i] - 0.001f);
	bool open = t == T_NONE && item[i] == I_NONE;
	switch (t) {
		case T_TREE: { float age = now - tage[i]; if (age > P.tree_grow_s && rng.p(P.spring_rate) && fresh[ncell(i)] < P.spring_fresh) { spring(i, w); break; } if (thp[i] < 9 && age > P.tree_grow_s && !(thp[i] % 3)) { thp[i] = 9; } if (R < 0.3f && rng.p(0.004f)) { thing[i] = T_STUMP; tage[i] = now; } else if (age > P.tree_grow_s && rng.p(P.tree_creep)) { int j = step(i, rng.i(4)); if (j >= 0 && !wet(j) && !mark[j] && smooth[j] < 0.7f && roots[j] < std::min(0.95f, moist[j])) { roots[j] = std::min(0.95f, roots[j] + 0.06f); if (!wet(j) && thing[j] == T_BUILDING) hitBuilding(tcol[j], 6, 0); } }
			if (rng.p(P.boar_rate) && isForest(i)) { int d = rng.i(4), j = step(i, d); u16 o = owner[i]; float room = P.boar_room * (o && cs[o].path == 3 && cs[o].kind == C_ORC ? 0.55f : w ? 0.7f : 1.f); if (j >= 0 && walk(j) && !countUnits(x, y, room, U_BOAR)) spawn(U_BOAR, j, 0, 4); } break; }
		case T_CACTUS: if (R > 0.35f && rng.p(0.004f)) thing[i] = T_NONE; else if (rng.p(P.cactus_crack * 25)) { int j = step(i, rng.i(4)); if (j >= 0 && !wet(j) && smooth[j] > 0.3f) smooth[j] = std::max(0.2f, smooth[j] - 0.12f); } break;
		case T_BERRY: if (R < 0.2f || R > 0.68f) { if (rng.p(0.01f)) thing[i] = T_NONE; } else if (rng.p(P.rabbit_rate) && countUnits(x, y, 5, U_RABBIT) < 1) spawn(U_RABBIT, i, 0, 2); break;
		case T_STUMP: if (now - tage[i] > P.stump_s) { tryRing(i); if (thing[i] == T_STUMP) thing[i] = T_NONE; } break;
		case T_BUILDING: { Building &b = bs[tcol[i]]; if (cs[b.col].alive && cs[b.col].pop == 0 && (R > 0.5f || w)) hitBuilding(tcol[i], w ? 1.2f : 0.25f, w); break; }   // the wild takes back an empty camp
		default: break;
	}
	if (!open) return;
	if (R >= 0.6f) { if (r < P.tree_rate) { int n = 0; for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) if (in(x + dx, y + dy) && thing[id(x + dx, y + dy)] == T_TREE) n++; bool own = owner[i] && cs[owner[i]].kind == C_ORC; if (n < P.tree_crowd + (w && cs[w].path == 1 ? 2 : 0) && !(own && mark[i])) { thing[i] = T_TREE; thp[i] = 3; tage[i] = now; } } }
	else if (R >= 0.2f) { if (r < P.berry_rate * (w ? 2.5f : 1) * (0.4f + R) && !mark[i]) { int n = countDisc(x, y, 2, [&](int j) { return thing[j] == T_BERRY; }); if (n < 3) { thing[i] = T_BERRY; tage[i] = now; } } }
	else if (smooth[i] < 0.5f || (w && cs[w].path == 2)) { if (r < P.cactus_rate * (w ? 5 : 1)) { int n = countDisc(x, y, 2, [&](int j) { return thing[j] == T_CACTUS; }); if (n < 3) { thing[i] = T_CACTUS; thp[i] = 4; tage[i] = now; } } }
	else if (smooth[i] > 0.5f && !(owner[i] && cs[owner[i]].kind == C_ORB) && r < P.cactus_crack) smooth[i] = 0.35f;
	if (R < 0.05f && smooth[i] > 0.42f && smooth[i] <= 0.55f) smooth[i] = std::max(0.2f, smooth[i] - 0.0006f);    // bare rough ground blows back into dunes only where cacti and sand already are
}
void reefTile(int i) {
	int c = tcol[i]; bool kept = cs[c].alive; if (!kept && cs[c].kind == C_VESSEL) { if (rng.p(P.coral_crumble)) { thing[i] = T_NONE; if (rng.p(0.25f) && depth[i] < 1.5f) { bool bank = false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && !wet(j)) bank = true; } if (bank) toLand(i, c, 0.05f); } return; } }
	if (!wet(i)) { thing[i] = T_NONE; return; } if (!kept) return; if (thp[i] < 5) thp[i]++;
	const Colony &C = cs[c]; bool old = now - tage[i] > 240;
	float stale = std::max(0.f, 1 - fresh[ncell(i)] / P.coral_fresh);   // too far from any deep water, coral bleaches and dies: Vessels need the thing that drowns them
	if (stale > 0 && now - tage[i] > P.coral_old_s && rng.p(P.coral_bleach * stale)) { thing[i] = T_NONE; bool bank = false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && !wet(j)) bank = true; } if (bank && depth[i] < 1.6f) toLand(i, c, 0.12f); return; }
	if (now - tage[i] > P.coral_old_s && depth[i] < 1.4f && rng.p(P.coral_islet)) {   // a fold with no water left to divide fills with its own sand: every great reef ends as land
		int shut = 0; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j < 0 || !wet(j) || thing[j] == T_CORAL) shut++; } int cap = captive(c); if (shut >= 3 && (cap < 0 || !onFold(i, us[cap].x, us[cap].y))) { toLand(i, c, 0.12f); arid[i] = 0; return; } } if (depth[i] >= 1.6f) raise(i, P.coral_rise, c, 1);
	for (int d = 0; d < 4; d++) { int j = step(i, d); if (j < 0) continue; if (wet(j)) { if (depth[j] >= 1.6f && depth[j] < 4) { noise[ncell(j)] += P.noise_coral; if (rng.p(0.3f)) raise(j, P.coral_rise, c, 1.4f); } } else if (old) { arid[j] = std::max(0.f, arid[j] - P.coral_wet); pushFlood(j, P.coral_wet * C.pol[P_SACRED] * (C.path == 1 ? 1.4f : 1.f) * (0.4f + moist[j]), c); } }
	int j = id(std::min(W - 1, std::max(0, i % W + rng.i(5) - 2)), std::min(H - 1, std::max(0, i / W + rng.i(5) - 2))); if (wet(j) && thing[j] == T_NONE) { if (rng.p(P.reef_weed * (C.path == 3 ? 1.7f : 1))) { thing[j] = T_WEED; tage[j] = now; } if (rng.p(P.reef_fish * (C.path == 3 ? 1.6f : 1)) && depth[j] < 4) spawn(U_FISH, j, 0, 1); }
}
void remoisten() {
	for (int i = 0; i < N; i++) dist[i] = wet(i) ? 0 : 1e9f; edt.run(dist, W, H); float f = 1 / (P.moist_falloff * P.moist_falloff);
	for (int i = 0; i < N; i++) moist[i] = 1 / (1 + dist[i] * f) * (1 - P.arid_factor * arid[i]);
}
void survey() {                              // who holds what, and what changed hands
	static thread_local std::vector<u16> was; was = owner; std::fill(owner.begin(), owner.end(), (u16)0); for (Colony &c : cs) if (c.alive && c.kind != C_KITH && c.kind != C_ORC) { c.parea = 0; c.area = 0; } abyss = 0;
	std::vector<int> orbs; for (size_t k = 1; k < cs.size(); k++) { Colony &c = cs[k]; if (!c.alive) continue; if (c.kind == C_ORB) orbs.push_back((int)k);
		if (c.kind == C_ORC) for (int b : c.blds) { const Building &B = bs[b]; if (!B.built || B.kind > B_FLAG) continue; for (int y = B.y - 9; y < B.y + 12; y++) for (int x = B.x - 9; x < B.x + 12; x++) if (in(x, y) && zoned(c, id(x, y)) && !owner[id(x, y)]) owner[id(x, y)] = (u16)k; } }
	for (int &v : landCount) v = 0; for (int &v : domCount) v = 0;
	for (int i = 0; i < N; i++) {
		if (thing[i] == T_CORAL && cs[tcol[i]].alive) { int c = tcol[i]; cs[c].area++; for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) if (in(i % W + dx, i / W + dy)) { int j = id(i % W + dx, i / W + dy); if (wet(j)) owner[j] = (u16)c; } }
		if (depth[i] >= 4) abyss++; else if (!wet(i) && smooth[i] > 0.8f && !owner[i]) { int b = -1, bd = 60; for (int k : orbs) { int d = far(i, id(cs[k].x, cs[k].y)); if (d < bd) { bd = d; b = k; } } if (b >= 0) { owner[i] = (u16)b; cs[b].area++; } }
		if (!owner[i] && tend[i]) owner[i] = tend[i];
	}
	for (Unit &a : us) if (a.k == U_FISH) { int o = owner[id(a.x, a.y)]; if (o && cs[o].kind == C_VESSEL) cs[o].parea++; } else if (a.k == U_DREAMER && !a.party) disc(a.x, a.y, 4, [&](int i, float) { if (depth[i] >= 2 && !owner[i]) owner[i] = (u16)a.col; });
	for (int i = 0; i < N; i++) { u8 l = landOf(i); landCount[l]++; int o = owner[i]; u8 k = o ? cs[o].kind : depth[i] >= 4 ? (u8)C_DREAM : (u8)C_NONE; domCount[k]++;
		if (l != ptype[i]) { TileEv *h = &hist[(size_t)i * 4]; h[3] = h[2]; h[2] = h[1]; h[1] = h[0]; h[0].land = l; h[0].col = actor[i]; h[0].kind = cs[actor[i]].kind; h[0].t = now; ptype[i] = l; changes++; if (actor[i]) { Colony &c = cs[actor[i]]; if (abs(c.x - i % W) + abs(c.y - i / W) > 24) spill++; } } }
}
void snap() { Snap s; s.t = now; s.px.resize(N); for (int i = 0; i < N; i++) { int o = owner[i]; u8 k = o ? cs[o].kind : depth[i] >= 4 ? (u8)C_DREAM : (u8)0; s.px[i] = (u8)(landOf(i) | k << 3); } snaps.push_back(std::move(s)); if (snaps.size() > 480) { std::vector<Snap> v; for (size_t k = 0; k < snaps.size(); k += 2) v.push_back(std::move(snaps[k])); snaps = std::move(v); snapEvery *= 2; } }

void reset(u64 sd, int w, int h) {
	Params keep = P; *this = World(); P = keep; seed = sd; W = w; H = h; N = w * h; rng.seed(sd ^ 0xABCDEF); GenOut g = generate(sd, w, h); alloc();
	depth.assign(N, 0); arid.assign(N, 0); roots.assign(N, 0); smooth.assign(N, 0.5f); flood.assign(N, 0); mark.assign(N, 0); item.assign(N, 0); thing.assign(N, 0); ptype.assign(N, 0); thp.assign(N, 0); tage.assign(N, 0); iage.assign(N, 0); ival.assign(N, 0); tcol.assign(N, 0); tend.assign(N, 0); owner.assign(N, 0); actor.assign(N, 0); uhead.assign(N, -1); hist.assign((size_t)N * 4, TileEv()); moist.assign(N, 0); noise.assign(NW * NH, 0); quiet.assign(NW * NH, 0); light.assign((size_t)N * 3, 0); fresh.assign(NW * NH, 255);
	cs.emplace_back(); bs.emplace_back(); nodes.emplace_back();
	for (int i = 0; i < N; i++) dist[i] = g.water[i] ? 1e9f : 0; edt.run(dist, W, H); for (int i = 0; i < N; i++) if (g.water[i]) depth[i] = std::min(3.4f, std::max(1.f, sqrtf(dist[i])));
	for (int i = 0; i < N; i++) if (g.desert[i] && !g.water[i]) { arid[i] = 1; smooth[i] = 0.2f; } remoisten();
	for (int i = 0; i < N; i++) if (!g.water[i]) roots[i] = arid[i] > 0.5f ? (moist[i] > 0.14f ? 0.12f : 0) : moist[i]; for (int i = 0; i < N; i++) ptype[i] = landOf(i); survey(); changes = spill = 0; snap();
}
void alloc() { us.reserve(65000); cs.reserve(60000); nodes.reserve(60000); bs.reserve(60000); NW = (W + 7) / 8; NH = (H + 7) / 8; dist.assign(N, 0); seen.assign(N, 0); par.assign(N, 0); buildLine(); stamp = 0; }

void step1() {
	tick++; now = (float)(tick * 0.1); if (us.size() > 64000) return;
	int part = (int)(tick % 10); for (int i = part; i < N; i += 10) updateTile(i);
	for (int k = 0; k < N / 900; k++) tryClan(rng.i(N));
	size_t n = us.size(); for (size_t u = 0; u < n; u++) { Unit &a = us[u]; if (a.hit > 0) a.hit -= DT; switch (a.k) { case U_ORC: orc((int)u); break; case U_BANNER: banner((int)u); break; case U_BOAR: boar((int)u); break; case U_RABBIT: rabbit((int)u); break; case U_FISH: fish((int)u); break; case U_CRAB: crab((int)u); break; case U_HULK: hulk((int)u); break; case U_DREAMER: dreamer((int)u); break; case U_HOLDER: holder((int)u); break; case U_TENDER: tender((int)u); break; case U_CAP: oldCap((int)u); break; default: break; } }
	if (tick % 10 == 0) { for (Colony &c : cs) if (c.alive) { c.elite = 0; c.toptier = std::max<i32>(c.toptier, c.tier); c.ppeak = std::max(c.ppeak, c.area); } for (Unit &a : us) if (a.k == U_HULK || a.k == U_CAP) cs[a.col].elite++; }
	for (size_t c = 1; c < cs.size(); c++) { Colony &C = cs[c]; if (!C.alive) continue; if (C.kind == C_ORB) { if (C.goal >= 0) rollOrb((int)c); else if (C.tier > 1) moons((int)c); } if ((tick + c) % 10) continue; switch (C.kind) { case C_ORC: clanThink((int)c); break; case C_ORB: orbThink((int)c); break; case C_VESSEL: reefThink((int)c); break; case C_KITH: webThink((int)c); break; default: break; } }
	for (Building &b : bs) if (b.hit > 0) b.hit -= DT; for (Node &d : nodes) if (d.hit > 0) d.hit -= DT;
	if (tick % 10 == 3) webTick(); if (tick % 10 == 6) noiseTick(); if (tick % 10 == 8) runeTick(); if (tick % 40 == 7) remoisten(); if (tick % 50 == 9) survey(); if (tick % 200 == 11) tryOrb();
	if (now - snaps.back().t >= snapEvery) snap();
}

// --- god mode: the one thing that may break the rules -------------------------------------
void god(const std::string &what, int x, int y, float r) {
	if (!in(x, y)) return; int c = id(x, y); say(E_GOD, 0, x, y, "A god's hand: " + what);
	auto each = [&](auto f) { disc(x, y, r, [&](int i, float) { f(i); actor[i] = 0; }); };
	if (what == "water") each([&](int i) { if (!wet(i)) toWater(i, 0); else deepen(i, 0.6f, 0); }); else if (what == "land") each([&](int i) { if (depth[i] > 1.2f) raise(i, 1.5f, 0); else toLand(i, 0, 0.3f); });
	else if (what == "grow") each([&](int i) { if (!wet(i)) { arid[i] = 0; smooth[i] = 0.5f; roots[i] = std::min(1.f, roots[i] + 0.25f); } }); else if (what == "dry") each([&](int i) { if (!wet(i)) { arid[i] = std::min(1.f, arid[i] + 0.5f); roots[i] = std::max(0.f, roots[i] - 0.25f); } });
	else if (what == "smooth") each([&](int i) { if (!wet(i)) { smooth[i] = 1; roots[i] *= 0.3f; } });
	else if (what == "strike") { std::vector<int> v; unitsNear(x, y, r, [&](int u, float) { v.push_back(u); }); for (int u : v) hurt(u, 8, 0); each([&](int i) { if (solid(i)) hitThing(i, 40, -1, 0); }); for (Colony &o : cs) if (o.alive && o.kind == C_ORB && abs(o.x - x) + abs(o.y - y) < r + 2) o.aux -= 40; }
	else if (what == "wake") { if (depth[c] >= 1.3f) noise[ncell(c)] += P.noise_wake * 1.5f; } else if (what == "fish") { for (int k = 0; k < 12; k++) { int xx = x + rng.i(5) - 2, yy = y + rng.i(5) - 2; if (wetxy(xx, yy)) spawn(U_FISH, id(xx, yy), 0, 1); } }
	else if (what == "clan") { if (canBuild(0, x, y, 2, 3)) { int k = raiseClan(x, y, 0, 50); for (int j = 0; j < 3; j++) birthOrc(k); } } else if (what == "orb") { if (!wet(c)) raiseOrb(c, 0, 20); } else if (what == "web") { if (!wet(c) && !solid(c)) raiseWeb(c, 0); } else if (what == "reef") { if (wet(c)) { int k = found(C_VESSEL, x, y); for (int j = 0; j < 3; j++) spawn(U_CRAB, c, k, 6); } }
	remoisten();
}

// --- save and load ------------------------------------------------------------------------
void io(Ar &A) {
	u32 ver = 5; A.pod(ver); if (ver != 5 && ver != 4) { A.bad = true; return; } A.pod(rng); A.pod(seed); A.pod(W); A.pod(H); A.pod(tick); A.pod(now); N = W * H; if (N <= 0 || N > 1 << 22) { A.bad = true; return; }
	A.vec(depth); A.vec(arid); A.vec(roots); A.vec(smooth); A.vec(moist); A.vec(flood); A.vec(thing); A.vec(mark); A.vec(item); A.vec(ptype); A.vec(thp); A.vec(tage); A.vec(iage); A.vec(ival); A.vec(tcol); A.vec(tend); A.vec(owner); A.vec(actor); A.vec(uhead); A.vec(hist); A.vec(us); A.vec(freeU); A.vec(bs); A.vec(nodes); A.vec(edges); A.vec(noise); A.vec(quiet);
	u32 n = (u32)cs.size(); A.pod(n); if (!A.out) { if (n > 60000) { A.bad = true; return; } cs.clear(); cs.resize(n); } for (Colony &c : cs) { if (A.bad) return; A.str(c.name); A.str(c.end); A.vec(c.blds); A.vec(c.zone); A.pod(c.kind); A.pod(c.alive); A.pod(c.tier); A.pod(c.path); A.pod(c.player); A.pod(c.flag); A.pod(c.x); A.pod(c.y); A.pod(c.rgb); A.raw(&c.born, (size_t)((char *)&c.blds - (char *)&c.born)); }
	n = (u32)events.size(); A.pod(n); if (!A.out) { if (n > 10000) { A.bad = true; return; } events.assign(n, Event()); } for (Event &e : events) { if (A.bad) return; A.pod(e.kind); A.pod(e.who); A.pod(e.x); A.pod(e.y); A.pod(e.col); A.pod(e.t); A.str(e.text); }
	n = (u32)snaps.size(); A.pod(n); if (!A.out) { if (n > 2000) { A.bad = true; return; } snaps.assign(n, Snap()); } for (Snap &s : snaps) { if (A.bad) return; A.pod(s.t); A.vec(s.px); }
	A.pod(snapEvery); A.pod(nextUid); A.pod(webDirty); A.pod(landCount); A.pod(domCount); A.pod(abyss); A.pod(changes); A.pod(spill); A.pod(births); A.pod(deaths); A.pod(kinds); if (ver >= 5) { A.vec(light); A.vec(fresh); } else { light.assign((size_t)N * 3, 0); fresh.assign(((W + 7) / 8) * ((H + 7) / 8), 255); } if (!A.out && !A.bad) { if (light.size() != (size_t)N * 3 || fresh.size() != (size_t)((W + 7) / 8) * ((H + 7) / 8)) { A.bad = true; return; } alloc(); }
}
