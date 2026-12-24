// FISH, VESSELS and DREAMERS.
//
// VESSELS: the world is division, so they fold coral along one space-filling curve that
// crosses the whole map (milestone 9's Hilbert line). Built from bones, tended by culling.
// Tiers: reef -> molting reef (great crabs walk inland and dig rivers) -> a reef so large it
// divides in two, sometimes into enemies: "the split between good and evil".
// Paths, at tier 2: 1 River-makers (land around), 2 Deep reef (open deep around),
// 3 Kelp-herds (in between: more seaweed and fish, few great crabs).
//
// Apex: a folded reef that wears a Dreamer down, or is there when one sinks to sleep, folds an
// unbroken ring of coral around it and holds it (tier 4). Its dreams grow coral without bones and
// hush the water, so no other wakes near. But the sleeper cracks the ring, and the ring has to be
// tended: a war elsewhere, dead crabs, or a reef that divides across the ring leaves it gaping,
// and what wakes inside is worse than what was caught.
//
// DREAMERS: the deep should be unbroken and still. Noise wakes one; killing feeds its anger;
// it spends the anger deepening water and drowning shores, then sinks back to sleep.
// Paths: 1 Drowner (woken by a shore), 2 Hollow (woken in the open: hunts first).

static constexpr float LIFE_T = 100.f;
bool coralLine(int i) const { return hilbAt[i] >= 0; }
int ncell(int i) const { return (i / W / 8) * NW + (i % W) / 8; }
void buildLine() {                           // Hilbert curve, two tiles per cell
	int cells = 1; while (cells * 2 < std::max(W, H)) cells *= 2; hilb.clear(); hilbAt.assign(N, -1); int px = 0, py = 0;
	for (int d = 0; d < cells * cells; d++) { int x = 0, y = 0, t = d; for (int s = 1; s < cells; s *= 2) { int rx = 1 & (t / 2), ry = 1 & (t ^ rx); if (!ry) { if (rx) { x = s - 1 - x; y = s - 1 - y; } std::swap(x, y); } x += s * rx; y += s * ry; t /= 4; }
		auto put = [&](int tx, int ty) { int i = in(tx, ty) ? id(tx, ty) : -1; if (i >= 0) hilbAt[i] = (i32)hilb.size(); hilb.push_back(i); };
		if (d) put(px + x, py + y); put(x * 2, y * 2); px = x; py = y; }
}
int lineNext(int i, int dir) const { int k = hilbAt[i] + dir; return k < 0 || k >= (int)hilb.size() ? -1 : hilb[k]; }

void fish(int u) {
	Unit &a = us[u]; a.age += DT; a.food += DT; int here = id(a.x, a.y);
	if (!wet(here)) { kill(u); return; }
	if (a.food >= P.fish_starve_s) { kill(u); callVessels(here); return; }
	bool bold = a.food > P.fish_starve_s * 0.75f || a.party; auto pass = [&](int j) { return wet(j) && (bold || thing[j] != T_CORAL); };
	if (!walkOn(a, u, 2, pass)) return; here = id(a.x, a.y);
	if (a.food > P.fish_hungry_s) {
		if (thing[here] == T_WEED || thing[here] == T_LANTERN) { thing[here] = T_NONE; a.food = 0; a.wait = 0.5f; did(DO_TEND, here); return; }
		int g = -1, look = -1, seenN = 0; flood4(here, 150, pass, [&](int j, int s) { if (s > 8) return true; if (thing[j] == T_WEED || thing[j] == T_LANTERN) { g = j; return true; } if (s >= 5 && pass(j) && rng.i(++seenN) == 0) look = j; return false; });
		if (g >= 0) { route(a, g, false); return; } if (look >= 0) { route(a, look, false); return; }   // nothing in reach: each searches its own way
	} else if (rng.p(0.3f)) a.party = countUnits(a.x, a.y, 2, U_FISH) > 4;
	stroll(a, u, 0, a.food > P.fish_hungry_s ? 0.1f : 1.5f, pass);
}
bool sameWater(int a, int b, int reach) { bool ok = false; flood4(a, reach, [&](int j) { return wet(j); }, [&](int j, int) { if (j == b) { ok = true; return true; } return false; }); return ok; }
void callVessels(int i) {                    // too many dead for the living: stewards rise
	int x = i % W, y = i / W; std::vector<int> bones; disc(x, y, 9, [&](int j, float) { if (wet(j) && item[j] == I_FISH) bones.push_back(j); }); if (bones.size() < P.crab_call) return;
	int c = 0; std::vector<std::pair<int, int>> homes; for (size_t k = 1; k < cs.size(); k++) if (cs[k].alive && cs[k].kind == C_VESSEL && far(id(cs[k].x, cs[k].y), i) < 40) homes.push_back({id(cs[k].x, cs[k].y), (int)k});
	flood4(i, 6000, [&](int j) { return wet(j); }, [&](int j, int s) { if (s > 40) return true; if (thing[j] == T_CORAL && cs[tcol[j]].alive) { c = tcol[j]; return true; } for (auto &h : homes) if (h.first == j) { c = h.second; return true; } return false; });   // only a reef these fish could have swum to
	int home = i; bool found_ = false; if (!c) { flood4(i, 2500, [&](int j) { return wet(j); }, [&](int j, int) { if (!wet(j)) return false; bool shore = false, deep = false; for (int d = 0; d < 4; d++) { int k = step(j, d); if (k < 0) continue; if (!wet(k)) shore = true; else if (depth[k] >= 1.6f) deep = true; } if (shore && !found_) home = j; if (shore && deep) { home = j; found_ = true; return true; } return false; }); }
	if (c && cs[c].pop > 2) return;          // stewards are already here: the bones are theirs to fetch
	for (size_t k = 0; k < (size_t)P.crab_call && k < bones.size(); k++) item[bones[k]] = I_NONE;
	bool fresh = !c; if (fresh) { c = found(C_VESSEL, home % W, home / W); say(E_BIRTH, c, home % W, home / W, "Where the fish starved, " + cs[c].name + " comes to tend"); }
	for (int k = 0; k < 3; k++) spawn(U_CRAB, i, c, 6);
}
void setCoral(int i, int c) { thing[i] = T_CORAL; tcol[i] = (u16)c; thp[i] = 5; tage[i] = now; by(i, c); cs[c].works++; did(DO_BUILD, i); if (depth[i] > 1) depth[i] = std::max(1.f, depth[i] - 1); }
void crab(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; a.age += DT; a.food += DT; a.val = std::max(0.f, a.val - DT); int here = id(a.x, a.y);
	if (a.food > P.crab_starve_s) { kill(u); return; }
	auto pass = [&](int j) { return wet(j); }; if (!wet(here)) { a.sleep = 0; bool ok = false; for (int d = 0; d < 4; d++) { int j = step(here, d); if (j >= 0 && wet(j)) { moveTo(a, u, j); ok = true; break; } } if (!ok) kill(u); return; }
	if (!walkOn(a, u, 2.5f, pass)) return; here = id(a.x, a.y); int home = id(C.x, C.y);
	if (depth[here] >= 1.6f) noise[ncell(here)] += P.noise_crab;
	int foe = -1; unitsNear(a.x, a.y, 2.2f, [&](int o, float) { const Unit &b = us[o]; if ((b.k == U_DREAMER && !b.party) || (b.k == U_CRAB && b.col != a.col && (cs[b.col].flag != C.flag) && (C.flag || cs[b.col].flag))) foe = o; });
	if (foe >= 0 && (us[foe].k == U_CRAB || countUnits(a.x, a.y, 4, U_CRAB) >= 3)) { a.face = us[foe].x < a.x; a.wait = 1; a.act = A_FIGHT; a.tgt = id(us[foe].x, us[foe].y); hurt(foe, 1, a.col); if (us[foe].k == U_DREAMER && us[foe].hp < us[foe].mhp * P.fold_catch && us[foe].food > 60 && C.tier == 3 && captive(a.col) < 0) bindDreamer(foe, a.col); return; }
	int t = a.tgt; switch (a.act) {
		case A_PICK: if (t >= 0 && far(t, here) <= 1 && (item[t] == I_FISH || item[t] == I_CRAB || item[t] == I_DREAMER || item[t] == I_HULK)) { int m = item[t] == I_FISH ? 1 : item[t] == I_CRAB ? 2 : 6; item[t] = I_NONE; did(DO_FETCH, t); a.carry += (u8)(P.coral_per_fish * m); if (a.food > 60) a.food -= 60; a.wait = 1; a.act = 0; return; } break;
		case A_HUNT: if (same(a.tun, a.tuid)) { Unit &f = us[a.tun]; if (far(id(f.x, f.y), here) <= 1) { did(DO_HUNT, id(f.x, f.y)); remove(a.tun); a.food = 0; a.val = P.crab_digest_s; a.carry += (u8)P.coral_per_fish; a.wait = 1; a.act = 0; return; } } break;
		case A_HOME: case A_CORAL: if (t >= 0 && far(t, here) <= 1 && wet(t) && thing[t] != T_CORAL && a.carry) { setCoral(t, a.col); a.carry--; a.wait = 1; a.act = 0; return; } break; default: break; }
	a.act = 0; a.tgt = -1; float reach = 14 + 12 * C.pol[P_RANGE];
	if (a.party) {                           // gone to war: across the water, to break what the others folded
		int foeC = C.goal; if (foeC <= 0 || !cs[foeC].alive || now > C.hungry) a.party = 0;
		else {
			for (int d = 0; d < 4; d++) { int j = step(here, d); if (j >= 0 && thing[j] == T_CORAL && tcol[j] == foeC) { a.act = A_FIGHT; a.tgt = j; a.wait = 0.9f; a.face = j % W < a.x; hitThing(j, 2, u, a.col); return; } }
			int g = -1; flood4(here, 5000, pass, [&](int j, int) { if (thing[j] == T_CORAL && tcol[j] == foeC) { g = j; return true; } return false; }); if (g >= 0) { route(a, g, true); return; } a.party = 0; }
	}
	int cap_ = captive(a.col); if (cap_ >= 0 && a.carry) {   // the fold comes first
		int cx = us[cap_].x, cy = us[cap_].y, g = -1; if (far(here, id(cx, cy)) < 60) flood4(here, 3000, pass, [&](int j, int) { if (onFold(j, cx, cy) && wet(j) && thing[j] != T_CORAL) { g = j; return true; } return false; });
		if (g >= 0) { a.act = A_HOME; a.tgt = g; route(a, g, true); return; } }
	if (far(here, home) > reach + 14) { flood4(here, 3000, pass, [&](int j, int) { return j == home; }); if (seen[home] == stamp) route(a, home, false); else { C.x = a.x; C.y = a.y; } return; }
	if (a.carry && C.pop < 2 + C.area / (int)P.crab_per_coral && a.carry >= 6 && C.area > 8 && rng.p(0.5f * C.pol[P_GROW])) { a.carry -= 6; spawn(U_CRAB, here, a.col, 5 + C.tier); a.wait = 2; return; }
	int site = -1, bones = -1, prey = -1, preyT = -1; float bs_ = 1e9f; int kept = std::max(2, C.area / 3);
	bool surplus = C.parea > kept, starving = a.food > P.crab_starve_s * 0.45f;
	flood4(here, 700, pass, [&](int j, int s) { if (far(j, home) > reach) return false;
		if (wet(j) && thing[j] != T_CORAL && coralLine(j)) { float v = far(j, home) + s * 0.5f; int p = lineNext(j, -1), n = lineNext(j, 1); bool tip = (p >= 0 && thing[p] == T_CORAL) || (n >= 0 && thing[n] == T_CORAL); if (!tip) v += 40; if (depth[j] >= 4) v += C.path == 2 ? 5 : 60; if (v < bs_) { bs_ = v; site = j; } }
		if (bones < 0 && (item[j] == I_FISH || item[j] == I_CRAB || item[j] == I_DREAMER || item[j] == I_HULK)) bones = j;
		if (prey < 0) for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (us[o].k == U_FISH && (surplus || starving || depth[j] >= 1.6f)) { prey = o; preyT = j; } return false; });
	if (a.carry && site >= 0) { a.act = A_CORAL; a.tgt = site; route(a, site, true); return; }
	if (!a.carry && bones >= 0) { a.act = A_PICK; a.tgt = bones; route(a, bones, false); return; }
	if (a.val <= 0 && prey >= 0) { a.act = A_HUNT; a.tun = prey; a.tuid = us[prey].uid; a.tgt = preyT; route(a, preyT, false); if (a.plen > 6) a.plen = 6; return; }
	stroll(a, u, 0.5f, 2, pass);
}
bool onFold(int i, int cx, int cy) const { float d = hypotf((float)(i % W - cx), (float)(i / W - cy)); return d >= 3.5f && d < 4.6f; }
int captive(int c) const { int u = cs[c].banner; return u >= 0 && u < (int)us.size() && us[u].k == U_DREAMER && us[u].party && us[u].tun == c ? u : -1; }
void bindDreamer(int u, int c) {
	Unit &a = us[u]; Colony &C = cs[c]; a.party = 1; a.sleep = 1; a.tun = c; a.val = 0; a.top = 0; a.act = 0; a.plen = a.ppos = 0; C.banner = u; C.aux = 0; C.aux2 = -160;
	say(E_WONDER, c, a.x, a.y, C.name + " begins to fold itself around " + cs[a.col].name);
}
void loose(int u) {                          // it wakes, and it is not the thing that went to sleep
	Unit &a = us[u]; Colony &D = cs[a.col]; int c = a.tun; if (c > 0 && c < (int)cs.size() && cs[c].kind == C_VESSEL && cs[c].banner == u) { cs[c].banner = -1; cs[c].tier = std::min<u8>(cs[c].tier, 3); cs[c].aux = 0; }
	a.party = 0; a.sleep = 0; a.tun = -1; D.tier = std::min(3, D.tier + 1); a.mhp = (int)(P.dream_hp * (0.4f + 0.6f * D.tier)); a.hp = a.mhp; a.val = P.dream_anger_max; a.food = 0; a.age = std::max(a.age, 300.f);
	say(E_WAR, a.col, a.x, a.y, D.name + " wakes inside the fold of " + (c > 0 && c < (int)cs.size() ? cs[c].name : std::string("the reef")));
}
void tendFold(int c) {                       // once a second
	Colony &C = cs[c]; int u = captive(c); if (u < 0) { C.banner = -1; if (C.tier == 4) C.tier = 3; return; } int cx = us[u].x, cy = us[u].y, ring = 0, shut = 0, crack = -1;
	disc(cx, cy, 5, [&](int i, float) { if (!onFold(i, cx, cy) || !wet(i)) return; ring++; if (thing[i] == T_CORAL && tcol[i] == c) { shut++; if (rng.i(shut) == 0) crack = i; } else if (thing[i] == T_CORAL && cs[tcol[i]].flag == C.flag && C.tier == 3) tcol[i] = (u16)c; }); /* kin give up what stands on the ring */ C.aux = ring ? (float)shut / ring : 1;
	if (crack >= 0 && rng.p(P.fold_strain)) { thing[crack] = T_NONE; did(DO_FIGHT, crack); }
	if (C.aux >= 0.8f && C.tier == 3) { C.tier = 4; C.aux2 = 0; say(E_TIER, c, cx, cy, C.name + " closes the last fold, and holds " + cs[us[u].col].name + " dreaming"); }
	if (C.aux < 0.6f) C.aux2 += 1; else if (C.tier == 4) C.aux2 = std::max(0.f, C.aux2 - 1); if (C.aux2 > P.fold_slip_s) { loose(u); return; }
	for (int yy = -5; yy <= 5; yy++) for (int xx = -5; xx <= 5; xx++) { int X = cx / 8 + xx, Y = cy / 8 + yy; if (X >= 0 && Y >= 0 && X < NW && Y < NH) noise[Y * NW + X] = std::min(noise[Y * NW + X], P.noise_wake * 0.5f); }
	if (rng.p(P.fold_dream * (C.tier == 4 ? 1 : 2.5f))) { int n = 0, w = -1; for (size_t k = 0; k < us.size(); k++) if (us[k].k == U_CRAB && us[k].col == c && us[k].carry < 6 && rng.i(++n) == 0) w = (int)k; if (w >= 0) { us[w].carry++; us[w].food = std::max(0.f, us[w].food - 30); } }
}
void muster(int c, int foe, float s) { Colony &C = cs[c]; C.goal = foe; C.hungry = now + s; int want = C.pop / 2; for (Unit &a : us) if (want > 0 && a.k == U_CRAB && a.col == c && !a.party) { a.party = 1; a.plen = a.ppos = 0; a.act = 0; want--; } }
void reefWar(int c) {                        // the split between good and evil, still being argued
	Colony &C = cs[c]; int foe = (int)C.debt; if (C.alarm > 8 && foe > 0 && foe < (int)cs.size() && cs[foe].alive && cs[foe].kind == C_VESSEL && now > C.hungry && C.pop >= 4) { muster(c, foe, 100); return; }
	if (C.tier < 3 || C.pop < 8 || now < C.raid) return; C.raid = now + P.reef_war_s * rng.r(0.7f, 1.4f) / std::max(0.4f, C.pol[P_FIGHT]); int best = 0, bd = 80;
	for (size_t k = 1; k < cs.size(); k++) if (cs[k].alive && cs[k].kind == C_VESSEL && (int)k != c && cs[k].flag != C.flag && cs[k].area > 12) { int d = far(id(cs[k].x, cs[k].y), id(C.x, C.y)); if (d < bd) { bd = d; best = (int)k; } }
	if (best) { muster(c, best, 200); say(E_WAR, c, cs[best].x, cs[best].y, C.name + " sends half its shells against " + cs[best].name); }
}
void reefThink(int c) {
	Colony &C = cs[c]; C.alarm = std::max(0.f, C.alarm - 1); if (!C.pop) { finish(c, C.area > 30 ? "is empty; its reef stands untended" : "fades from the shallows"); return; }
	if (C.banner >= 0 || C.tier == 4) tendFold(c); reefWar(c);
	if (C.tier == 1 && C.area >= P.crab_molt_coral * 0.8f) { C.tier = 2; int l = 0, d = 0; disc(C.x, C.y, 13, [&](int i, float) { if (!wet(i)) l++; else if (depth[i] >= 1.6f) d++; }); C.path = l > 300 ? 1 : d > 130 ? 2 : 3; static const char *nm[] = {"", "River-makers", "keepers of the Deep reef", "Kelp-herds"}; say(E_TIER, c, C.x, C.y, C.name + " are now " + nm[C.path]); }
	if (C.tier == 2 && C.area >= P.reef_divide * 0.7f) { C.tier = 3; say(E_TIER, c, C.x, C.y, C.name + " folds upon itself; its shells turn deep pink"); }
	int hulks = C.elite;
	if (C.tier >= 2 && hulks < std::max(1, (int)(C.area / P.crab_molt_coral)) && C.pop > 4 && rng.p(P.crab_molt_rate * (C.path == 1 ? 1.f : C.path == 2 ? 0.35f : 0.15f) * C.pol[P_FIGHT])) for (size_t u = 0; u < us.size(); u++) if (us[u].k == U_CRAB && us[u].col == c && us[u].age > P.crab_molt_s) { molt((int)u); break; }
	if (C.area >= P.reef_divide && C.pop >= 8 && rng.p(C.tier == 4 ? 0.00025f : 0.002f)) divideReef(c);
}
void divideReef(int c) {
	Colony &C = cs[c]; int best = -1, bd = -1; for (int t = 0; t < 4000; t++) { int i = rng.i(N); if (thing[i] == T_CORAL && tcol[i] == c) { int d = far(i, id(C.x, C.y)); if (d > bd) { bd = d; best = i; } } } if (best < 0 || bd < 12) return;
	int n = found(C_VESSEL, best % W, best / W, c); bool evil = rng.p(0.4f); cs[n].flag = evil ? !C.flag : C.flag; cs[n].tier = 2; cs[n].path = (u8)(1 + rng.i(3)); int home = id(C.x, C.y);
	for (int i = 0; i < N; i++) if (thing[i] == T_CORAL && tcol[i] == c && far(i, best) < far(i, home)) tcol[i] = (u16)n;
	for (Unit &a : us) if (a.k == U_CRAB && a.col == c && (far(id(a.x, a.y), best) < far(id(a.x, a.y), home) || rng.p(0.25f))) { a.col = n; a.act = 0; C.pop--; cs[n].pop++; }
	if (cs[n].pop < 2 && C.pop > 3) for (Unit &a : us) if (a.k == U_CRAB && a.col == c && cs[n].pop < 3) { a.col = n; a.act = 0; C.pop--; cs[n].pop++; }
	say(E_SPLIT, n, best % W, best / W, C.name + " divides; " + cs[n].name + (evil ? " goes its own way in anger" : " takes the outer folds"));
}
void molt(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; a.k = U_HULK; kinds[U_CRAB]--; kinds[U_HULK]++; a.hp = a.mhp = 60; a.act = 0; a.plen = a.ppos = 0; a.val = 26 + 20 * C.pol[P_RANGE]; a.tgt = -1; float bv = -1e9f;
	for (int t = 0; t < 200; t++) { int x = a.x + rng.i(81) - 40, y = a.y + rng.i(81) - 40; if (!in(x, y)) continue; int i = id(x, y); if (wet(i)) continue; float v = arid[i] * 4 + (1 - moist[i]) * 4 - fabsf(far(i, id(a.x, a.y)) - 28.f) * 0.12f + rng.f() + (thing[i] == T_BUILDING ? 3 * C.pol[P_FIGHT] : 0); if (v > bv) { bv = v; a.tgt = i; } }
	say(E_WONDER, a.col, a.x, a.y, "One of " + C.name + " molts into a great crab and turns inland");
}
void hulk(int u) {                           // digs a river as it goes
	Unit &a = us[u]; a.age += DT; int here = id(a.x, a.y); auto pass = [&](int) { return true; }; if (!walkOn(a, u, wet(here) ? 1.8f : 0.75f, pass)) return; here = id(a.x, a.y);
	int foe = -1; unitsNear(a.x, a.y, 1.6f, [&](int o, float) { u8 k = us[o].k; if (k == U_ORC || k == U_HOLDER || k == U_CAP || (k == U_DREAMER && !us[o].party)) foe = o; }); if (foe >= 0) { a.wait = 0.9f; did(DO_FIGHT, id(us[foe].x, us[foe].y)); a.face = us[foe].x < a.x; hurt(foe, 3, a.col); return; }
	if (!wet(here)) { toWater(here, a.col); did(DO_FLOOD, here); a.val -= 1; if (rng.p(0.6f)) { int j = step(here, rng.i(4)); if (j >= 0 && !wet(j) && !solid(j)) { toWater(j, a.col); } } }
	if (a.val <= 0) { a.hp -= 2; if (a.hp <= 0) { kill(u); return; } a.wait = 1; return; }
	if (a.tgt < 0 || here == a.tgt || far(here, a.tgt) <= 1) { if (wet(here) && a.age > 60) { a.val = 0; return; } a.tgt = -1; for (int t = 0; t < 30 && a.tgt < 0; t++) { int x = a.x + rng.i(41) - 20, y = a.y + rng.i(41) - 20; if (in(x, y) && !wet(id(x, y))) a.tgt = id(x, y); } if (a.tgt < 0) { a.wait = 1; a.val -= 1; return; } }
	int dx = a.tgt % W - a.x, dy = a.tgt / W - a.y; int d = abs(dx) > abs(dy) ? (dx > 0 ? 1 : 3) : (dy > 0 ? 2 : 0); if (rng.p(0.28f)) d = rng.p(0.5f) ? (dx > 0 ? 1 : 3) : (dy > 0 ? 2 : 0); int j = step(here, d); if (j < 0) { a.tgt = -1; return; }
	if (solid(j)) { a.wait = 0.9f; hitThing(j, 7, -1, a.col); if (thing[j] == T_STUMP) thing[j] = T_NONE; return; } a.path[0] = (u8)d; a.plen = 1; a.ppos = 0;
}

void breathe() {                             // once every ten seconds: how much deep water there is around each cell
	std::vector<int> d(NW * NH, 0); for (int i = 0; i < N; i++) if (depth[i] >= 2) d[ncell(i)]++;
	for (const Unit &a : us) if (a.k == U_DREAMER && a.party) d[ncell(id(a.x, a.y))] += 400;   // a held sleeper is deep enough for any reef
	for (int y = 0; y < NH; y++) for (int x = 0; x < NW; x++) { int n = 0; for (int yy = -2; yy <= 2; yy++) for (int xx = -2; xx <= 2; xx++) if (x + xx >= 0 && y + yy >= 0 && x + xx < NW && y + yy < NH) n += d[(y + yy) * NW + x + xx]; fresh[y * NW + x] = (u8)std::min(255, n / 4); }
}
void noiseTick() {                           // once a second
	if (tick % 100 == 6) breathe();
	for (Unit &a : us) if (a.k == U_FISH && depth[id(a.x, a.y)] >= 1.6f) noise[ncell(id(a.x, a.y))] += P.noise_fish;
	for (int c = 0; c < NW * NH; c++) {
		int mx = std::min(W - 1, c % NW * 8 + 4), my = std::min(H - 1, c / NW * 8 + 4), ab = 0; for (int yy = -8; yy <= 8; yy += 4) for (int xx = -8; xx <= 8; xx += 4) if (in(mx + xx, my + yy) && depth[id(mx + xx, my + yy)] >= 4) ab++;
			noise[c] *= 1 - (noise[c] < 0 ? P.dream_unhush : P.noise_fade * (1 + P.deep_swallow * ab / 25.f)); stillness(c); if (noise[c] < P.noise_wake) continue;
		int cx = c % NW * 8, cy = c / NW * 8, deep = 0, at = -1; for (int y = cy; y < cy + 8 && y < H; y++) for (int x = cx; x < cx + 8 && x < W; x++) if (depth[id(x, y)] >= 1.6f) { deep++; if (rng.i(deep) == 0) at = id(x, y); }
		if (deep < 14) { noise[c] = std::min(noise[c], P.noise_wake * 1.2f); continue; }
		for (int yy = -2; yy <= 2; yy++) for (int xx = -2; xx <= 2; xx++) { int X = c % NW + xx, Y = c / NW + yy; if (X >= 0 && Y >= 0 && X < NW && Y < NH) noise[Y * NW + X] *= 0.1f; }
		int land_ = countDisc(at % W, at / W, 8, [&](int i) { return !wet(i); }); int big = countDisc(at % W, at / W, 14, [&](int i) { return depth[i] >= 4; }); int tier = big > 330 ? 3 : big > 110 ? 2 : 1;
		int k = found(C_DREAM, at % W, at / W); cs[k].tier = (u8)tier; cs[k].path = land_ > 25 ? 1 : 2; int u = spawn(U_DREAMER, at, k, (int)(P.dream_hp * (0.4f + 0.6f * tier))); us[u].val = P.dream_wrath * (0.6f + 0.4f * tier); us[u].age = tier == 3 ? 900.f : tier == 2 ? 300.f : 0.f;
		say(E_BIRTH, k, at % W, at / W, cs[k].name + (tier == 3 ? " rises, vast, from the abyss" : tier == 2 ? " rises from the old dark" : " is woken by the noise above")); if (tier == 1) events.back().kind |= 0x80;
	}
}
// The unbroken deep is its own undoing: where nothing has stirred for long enough, a
// sleeper dies dreaming, and its body rises as an island in the middle of the stillness.
void stillness(int c) {
	int cx = c % NW, cy = c / NW; int i = id(std::min(W - 1, cx * 8 + 4), std::min(H - 1, cy * 8 + 4)); bool all = true; for (int yy = -1; yy <= 1 && all; yy++) for (int xx = -1; xx <= 1; xx++) { int x = i % W + xx * 8, y = i / W + yy * 8; if (in(x, y) && depth[id(x, y)] < 4) { all = false; break; } }
	if (!all) { quiet[c] = 0; return; } quiet[c] = noise[c] > 18 ? quiet[c] * 0.5f : quiet[c] + 1; if (quiet[c] < P.dream_fall_s || !rng.p(0.0008f)) return;
	int x = i % W + rng.i(7) - 3, y = i / W + rng.i(7) - 3, who = 0, bd = 1 << 30; for (size_t k = 1; k < cs.size(); k++) if (cs[k].kind == C_DREAM && !cs[k].alive) { int d = abs(cs[k].x - x) + abs(cs[k].y - y); if (d < bd) { bd = d; who = (int)k; } }
	float R = rng.r(7, 13); Noise n((u32)rng.next()); disc(x, y, R + 3, [&](int j, float d) { d += n.fbm(j % W / 5.f, j / W / 5.f) * 5; if (d < R * 0.52f) { if (wet(j)) toLand(j, who, 0.35f); arid[j] = 0; } else if (d < R && wet(j)) { raise(j, 6, who, 1.f + std::max(0.f, d - R * 0.6f) * 0.4f); if (thing[j] == T_NONE && rng.p(0.4f)) { thing[j] = T_WEED; tage[j] = now; } } });
	if (in(x, y)) drop(I_DREAMER, id(x, y)); for (int yy = -4; yy <= 4; yy++) for (int xx = -4; xx <= 4; xx++) if (cx + xx >= 0 && cy + yy >= 0 && cx + xx < NW && cy + yy < NH) quiet[(cy + yy) * NW + cx + xx] = 0;
	say(E_WONDER, who, std::min(W - 1, std::max(0, x)), std::min(H - 1, std::max(0, y)), who ? "In the stillness " + cs[who].name + " dies dreaming, and its body rises as an island" : "Something vast dies in the stillness and rises as an island");
}
void rouse(Unit &a, float v) { a.val = std::min(P.dream_anger_max, a.val + v * std::max(0.f, 1 - a.food / P.dream_tire_s)); }   // what it kills keeps it awake, but less and less
void dreamer(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; a.age += DT; if (!a.party) a.food += DT; int here = id(a.x, a.y); float mood = a.val / P.dream_anger_max * C.pol[P_FIGHT]; auto pass = [&](int j) { return depth[j] >= 1.3f; };
	if (a.party) { if (a.tun > 0 && a.tun < (int)cs.size() && cs[a.tun].alive && captive(a.tun) == u) { a.sleep = 1; if (a.prog < 1) a.prog = 1; a.ox = a.x; a.oy = a.y; return; } loose(u); return; }
	if (!wet(here)) { a.val -= 1; }
	// Spending anger: water deepens around it, falling off with the cube of the distance.
	if ((tick + u) % 10 == 0) {
		bool shallow = false; int R = 3 + C.tier; disc(a.x, a.y, (float)R + 1, [&](int i, float) { if (depth[i] < 5.2f) shallow = true; });
		disc(a.x, a.y, (float)R + 1, [&](int i, float) { if (thing[i] == T_LANTERN) { thing[i] = T_NONE; rouse(a, 0.15f); } });   // it puts the lights out
		if (shallow) { a.val -= P.dream_spend / C.pol[P_SACRED]; disc(a.x, a.y, (float)R + 1.5f, [&](int i, float d) { float v = P.dream_deepen * (0.7f + 0.3f * C.tier) / (1 + d * d * d * 0.055f); if (wet(i)) { deepen(i, v * 0.6f, a.col); if (thing[i] == T_CORAL && d < R) { hitThing(i, 2, -1, a.col); if (rng.p(0.04f)) a.hp--; rouse(a, 0.25f); } } else { bool shore = false; for (int k = 0; k < 4; k++) { int j = step(i, k); if (j >= 0 && depth[j] >= 1.2f) shore = true; } if (shore) pushFlood(i, v * P.dream_drown * (C.path == 1 ? 1.6f : 1.f), a.col); } }); C.works++; }
		else a.val -= 0.12f;                 // nothing left to deepen here: it calms
		if (a.hp <= 0) { kill(u); return; }
		if (a.val <= 0) { int near = 0; disc(a.x, a.y, 14, [&](int i, float) { if (thing[i] == T_CORAL && cs[tcol[i]].alive && cs[tcol[i]].tier == 3 && captive(tcol[i]) < 0) near = tcol[i]; }); if (near && cs[near].pop >= 6) { bindDreamer(u, near); return; } int c = a.col; C.x = a.x; C.y = a.y; int R2 = 1 + C.tier; for (int yy = -R2; yy <= R2; yy++) for (int xx = -R2; xx <= R2; xx++) { int X = a.x / 8 + xx, Y = a.y / 8 + yy; if (X >= 0 && Y >= 0 && X < NW && Y < NH) noise[Y * NW + X] = -P.dream_hush * C.tier / (1 + 0.3f * (abs(xx) + abs(yy))); } float B = P.dream_bed + 3.f * C.tier;   // it makes its bed: the deep closes over the place
			disc(a.x, a.y, B, [&](int i, float d) { if (wet(i)) { if (thing[i] == T_CORAL) { if (d > B * 0.7f) return; thing[i] = T_NONE; } deepen(i, 5.5f * std::min(1.f, 1.6f * (1 - d / (B + 1))), c); } else if (d < B * 0.6f) pushFlood(i, 0.7f, c); });
			remove(u); finish(c, "sinks back into sleep"); return; }
	}
	if (a.spd > 0) a.spd -= DT; else {       // the arms: kill what stirs within reach
		int n = 0; std::vector<int> v; unitsNear(a.x, a.y, 1.8f + 0.7f * C.tier, [&](int o, float) { u8 k = us[o].k; if (o != u && k != U_BANNER && n < 1 + C.tier) { if (k == U_FISH && mood < 0.12f) return; v.push_back(o); n++; } });
		for (int o : v) { hurt(o, us[o].k == U_DREAMER ? 7 : 4, a.col); rouse(a, 1.4f); a.top = 0.6f; a.tgt = -1; } a.spd = n ? 1.1f : 0.5f;
	}
	a.top = std::max(0.f, a.top - DT);
	float sp = mood < 0.25f ? 0.5f : mood < 0.6f ? 1.0f : 1.8f; if (!walkOn(a, u, sp, pass)) return; here = id(a.x, a.y);
	int g = -1; for (const Unit &o : us) if (o.k == U_DREAMER && o.col != a.col && kinds[U_DREAMER] > 1) { int d = far(id(o.x, o.y), here); if (d < P.dream_rival) { int G = id(o.x, o.y); flood4(here, 3000, pass, [&](int j, int) { return j == G; }); if (seen[G] == stamp && G != here) { route(a, G, true); if (a.plen > 6) a.plen = 6; a.val = std::min(P.dream_anger_max, std::max(a.val, 12.f)); return; } break; } }   // the deep should be unbroken: two is one too many
	if (mood >= 0.25f) flood4(here, mood > 0.6f ? 1600 : 500, pass, [&](int j, int s) { if (s < 2) return false; if (C.path == 2 || mood > 0.6f) for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (us[o].k == U_CRAB || us[o].k == U_HOLDER || (us[o].k == U_FISH && mood > 0.6f)) { g = j; return true; } if (thing[j] == T_CORAL || (wet(j) && depth[j] < 3.6f && rng.p(0.03f)) || (!wet(j) && C.path == 1 && rng.p(0.05f))) { g = j; return true; } return false; });
	if (g >= 0) { route(a, g, true); if (a.plen > 8) a.plen = 8; } else stroll(a, u, 0.5f, 2.5f, pass);
}
void dreamerDies(int u) {                    // a fall of the great: the sea floor rises and feeds
	Unit &a = us[u]; int c = a.col; int x = a.x, y = a.y; int R = 3 + cs[c].tier; drop(I_DREAMER, id(x, y));
	disc(x, y, (float)R, [&](int i, float d) { if (wet(i)) { raise(i, (1.6f + 1.3f * cs[c].tier) * (1 - d / (R + 1)), c, 1); if (thing[i] == T_NONE && rng.p(0.3f)) { thing[i] = T_WEED; tage[i] = now; } } }); cs[c].x = (i16)x; cs[c].y = (i16)y; finish(c, "is torn apart; the deep is shallower for it");
}
