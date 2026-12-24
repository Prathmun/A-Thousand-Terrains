// ORCS. The world was written, so they write on it: rows of glyphs, read outward from the
// flag, each one cutting the roots beneath it. Rules from milestones 3 and 6, plus the
// design doc's food, hunger, war banners, flag tiers and sun symbols.
//
// Tiers (dominance brings complexity): banner -> second banner (raids, a path of its own)
// -> golden banner (tougher orcs, sun symbols, and an appetite that can break it in two).
// Paths, taken at tier 2 from what surrounds the clan:
//   1 Reavers     rivals or hunger in sight: raid twice as often
//   2 Sun-scribes water on their land: raise sun symbols and dry it
//   3 Hunt-lords  enough boar: keep their trees standing, call wildlife to their idol

static constexpr float ORC_SPEED = 3.6f;

int addBuilding(u8 kind, int c, int x, int y, int w, int h, float hp, bool built) {
	int k = -1; for (size_t j = 1; j < bs.size(); j++) if (!bs[j].alive) { k = (int)j; break; }
	if (k < 0) { k = (int)bs.size(); bs.emplace_back(); }
	Building b; b.kind = kind; b.alive = 1; b.built = built; b.x = (i16)x; b.y = (i16)y; b.w = (u8)w; b.h = (u8)h; b.col = c; b.hp = b.mhp = hp; bs[k] = b;
	for (int yy = y; yy < y + h; yy++) for (int xx = x; xx < x + w; xx++) { int i = id(xx, yy); thing[i] = T_BUILDING; tcol[i] = (u16)k; item[i] = I_NONE; mark[i] = 0; }
	cs[c].blds.push_back(k); return k;
}
void hitBuilding(int k, float dmg, int byCol) {
	Building &b = bs[k]; if (!b.alive) return; b.hp -= dmg; b.hit = 0.6f; if (b.col) cs[b.col].alarm = 15; if (b.hp > 0) return;
	int c = b.col; b.alive = 0; for (int y = b.y; y < b.y + b.h; y++) for (int x = b.x; x < b.x + b.w; x++) if (in(x, y)) thing[id(x, y)] = T_NONE;
	Colony &C = cs[c]; for (size_t j = 0; j < C.blds.size(); j++) if (C.blds[j] == k) { C.blds.erase(C.blds.begin() + j); break; }
	if (b.kind == B_MAIN) {
		int spoil = std::min(12, (int)(C.store / 4) + 3); for (int j = 0; j < spoil; j++) drop(I_LOG, id(b.x, b.y));
		C.mainb = -1; endClan(c, byCol && byCol != c ? "fell to " + cs[byCol].name : "was lost with its flag");
	} else if (b.kind == B_FLAG || b.kind == B_SUN) rezone(c);
}
void endClan(int c, const std::string &how) {
	for (size_t u = 0; u < us.size(); u++) if (us[u].k && us[u].col == c) kill((int)u);
	auto l = cs[c].blds; finish(c, how); for (int k : l) if (bs[k].alive) { bs[k].col = c; hitBuilding(k, 1e9f, 0); }
}
static float edgeDist(const Building &b, float x, float y) { float cx = std::min(std::max(x, (float)b.x), (float)(b.x + b.w)), cy = std::min(std::max(y, (float)b.y), (float)(b.y + b.h)); return hypotf(x - cx, y - cy); }
bool zoned(const Colony &c, int i) const { return !c.zone.empty() && (c.zone[i >> 6] >> (i & 63) & 1); }
void rezone(int c) {
	Colony &C = cs[c]; if (!C.alive) return; C.zone.assign((N + 63) / 64, 0); C.area = 0;
	for (int k : C.blds) { Building &b = bs[k]; if (!b.built || (b.kind != B_MAIN && b.kind != B_FLAG)) continue; float r = b.kind == B_MAIN ? 6.f + (C.tier - 1) * 0.7f : 4.5f; int R = (int)r + 1;
		for (int y = b.y - R; y < b.y + b.h + R; y++) for (int x = b.x - R; x < b.x + b.w + R; x++) if (in(x, y) && edgeDist(b, x + 0.5f, y + 0.5f) <= r) { int i = id(x, y); if (!zoned(C, i)) C.area++; C.zone[i >> 6] |= 1ull << (i & 63); } }
}
bool nearClan(int x, int y, float gap, int except = 0) { for (Building &b : bs) if (b.alive && b.col != except && (b.kind == B_MAIN || b.kind == B_FLAG)) if (edgeDist(b, (float)x, (float)y) < gap + (b.kind == B_MAIN ? 6 : 4.5f)) return true; return false; }
bool canBuild(int c, int x, int y, int w, int h) {
	for (int yy = y; yy < y + h; yy++) for (int xx = x; xx < x + w; xx++) { if (!in(xx, yy)) return false; int i = id(xx, yy); if (wet(i) || thing[i] == T_BUILDING || thing[i] == T_RING || thing[i] == T_TREE || thing[i] == T_CACTUS) return false; if (c && !zoned(cs[c], i)) return false; }
	if (c && cs[c].mainb >= 0 && edgeDist(bs[cs[c].mainb], x + w * 0.5f, y + h * 0.5f) < 2.3f) return false; return true;
}
int raiseClan(int x, int y, int parent, float logs) {
	int c = found(C_ORC, x, y, parent); Colony &C = cs[c]; C.store = logs; C.food = P.boar_meals * 4; C.raid = now + P.raid_every_s * rng.r(0.6f, 1.6f);
	C.mainb = addBuilding(B_MAIN, c, x, y, 2, 3, P.orc_flag_hp, true); rezone(c);
	for (int t = 0; t < 60; t++) { int cx = x + rng.i(9) - 3, cy = y + rng.i(9) - 3; if (canBuild(c, cx, cy, 2, 1)) { addBuilding(B_CAMP, c, cx, cy, 2, 1, 80, true); break; } }
	return c;
}
bool birthOrc(int c) {
	Colony &C = cs[c]; if (C.mainb < 0) return false; Building &b = bs[C.mainb];
	for (int t = 0; t < 12; t++) { int x = b.x - 1 + rng.i(4), y = b.y - 1 + rng.i(5); if (in(x, y) && walk(id(x, y))) { spawn(U_ORC, id(x, y), c, (int)P.orc_hp + (C.tier - 1) + (C.pol[P_MIX] > 1.3f ? 3 : 0)); return true; } } return false;
}
void tryClan(int i) {                       // a forest left alone long enough raises a raiding people
	int x = i % W, y = i / W; if (!isForest(i) || !canBuild(0, x, y, 2, 3)) return;
	if (countDisc(x, y, 8, [&](int j) { return thing[j] == T_TREE; }) < P.orc_trees || nearClan(x, y, P.orc_gap) || !rng.p(P.orc_spawn)) return;
	int c = raiseClan(x, y, 0, 50); for (int k = 0; k < 3; k++) birthOrc(c);
	say(E_BIRTH, c, x, y, cs[c].name + " plants its flag where the forest was left alone");
}

bool orcFoeUnit(const Unit &a, const Unit &o) const {
	if (!o.k || o.col == a.col) return false;
	switch (o.k) { case U_ORC: case U_HOLDER: case U_TENDER: case U_CAP: case U_HULK: return true; case U_CRAB: return cs[o.col].tier > 1; default: return false; }
}
bool orcFoeThing(int c, int i) const { if (thing[i] == T_RING) return true; return thing[i] == T_BUILDING && bs[tcol[i]].col != c; }
bool strike(Unit &a, int u) {               // hit whatever enemy is within reach
	int bu = -1; for (int o = uhead[id(a.x, a.y)]; o >= 0; o = us[o].nxt) if (orcFoeUnit(a, us[o])) bu = o;
	for (int d = 0; d < 4 && bu < 0; d++) { int j = step(id(a.x, a.y), d); if (j < 0) continue; for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (orcFoeUnit(a, us[o])) bu = o; }
	int dmg = 2 + (cs[a.col].tier == 3 ? 1 : 0) + (hue(id(a.x, a.y)) == 1 ? 1 : 0);
	if (bu >= 0) { a.wait = 0.65f; a.act = A_FIGHT; a.tgt = id(us[bu].x, us[bu].y); a.face = us[bu].x < a.x; hurt(bu, dmg, a.col); return true; }
	for (int d = 0; d < 4; d++) { int j = step(id(a.x, a.y), d); if (j >= 0 && orcFoeThing(a.col, j)) { a.wait = 0.65f; a.act = A_FIGHT; a.tgt = j; a.face = j % W < a.x; hitThing(j, dmg, u, a.col); return true; } }
	return false;
}

void orc(int u) {
	Unit &a = us[u]; Colony &C = cs[a.col]; int here = id(a.x, a.y); a.age += DT;
	if (C.food <= 0 && C.hungry > P.orc_starve_s) { a.food += DT; if (a.food > 24) { a.food = 0; hurt(u, 1, 0); if (!a.k) return; } } else a.food = 0;
	const Unit *ban = a.party && C.banner >= 0 ? &us[C.banner] : nullptr; if (!ban) a.party = 0;
	auto allowed = [&](int j) { return ban ? abs(j % W - ban->x) + abs(j / W - ban->y) <= 6 : zoned(C, j); };
	auto pass = [&](int j) { return walk(j) && allowed(j); };
	auto passAny = [&](int j) { return walk(j); };
	bool inside = allowed(here);
	if (a.act != A_FIGHT && a.act != A_BUILD && a.wait <= 0 && a.prog >= 1 && strike(a, u)) { a.plen = a.ppos = 0; return; }
	if (!walkOn(a, u, ORC_SPEED, passAny)) return;
	if (!a.k) return; here = id(a.x, a.y);
	if (wet(here)) { hurt(u, 1, 0); if (!a.k) return; a.wait = 0.5f; for (int d = 0; d < 4; d++) { int j = step(here, d); if (j >= 0 && walk(j)) { a.path[0] = (u8)d; a.plen = 1; a.ppos = 0; break; } } return; }
	int t = a.tgt; bool adj = t >= 0 && far(t, here) <= 1;
	switch (a.act) {                         // arrived: do the job
		case A_CHOP: if (adj && (thing[t] == T_TREE || thing[t] == T_CACTUS)) { a.face = t % W < a.x; hitThing(t, 2, u, a.col); if (a.k) { a.wait = 0.65f; if (thing[t] != T_TREE && thing[t] != T_CACTUS) a.act = A_NONE; } return; } break;
		case A_PICK: if (adj && !a.carry && item[t] >= I_LOG && item[t] <= I_FISH) { a.carry = item[t]; item[t] = I_NONE; a.wait = 0.3f; a.act = A_NONE; return; } break;
		case A_DELIVER: if (adj && a.carry) { did(DO_HOME, t); if (a.carry == I_LOG) C.store += 1; else { C.stop[1] += a.carry == I_BOAR ? 1.2f : 0.5f; float m = a.carry == I_BOAR ? P.boar_meals : P.rabbit_meals; C.food = std::min(C.food + m * (C.path == 3 ? 1.5f : 1.f), P.boar_meals * 14); } a.carry = 0; a.wait = 0.3f; a.act = A_NONE; return; } break;
		case A_BUILD: if (adj && thing[t] == T_BUILDING) { Building &b = bs[tcol[t]]; if (b.col == a.col && (!b.built || b.hp < b.mhp)) { if (!b.built) { b.prog += 0.5f; if (b.prog >= P.orc_build_s) { b.built = 1; rezone(a.col); did(DO_BUILD, t); } } else b.hp = std::min(b.mhp, b.hp + 2); a.wait = 0.5f; return; } } break;
		case A_GLYPH: if (here == t && mark[t] < 16 && !solid(t) && C.store >= 1) {
			if (!mark[t]) C.works++; C.store -= 0.6f; mark[t] = (u8)((1 + rng.i(15)) | inkOf(C) << 4); C.aux += 1; did(DO_WRITE, t); if (thing[t] == T_BERRY || thing[t] == T_STUMP) thing[t] = T_NONE; smooth[t] = std::min(smooth[t], 0.5f);
			cutRoots(t, P.glyph_cut * 1.6f, a.col); if (mark[t] >> 4 != 2) for (int d = 0; d < 4; d++) { int j = step(t, d); if (j >= 0) { if (roots[j] > 0.3f) cutRoots(j, P.glyph_cut, a.col); if (smooth[j] > 0.5f) smooth[j] = 0.5f; } } a.wait = 1.4f; } break;
		case A_HUNT: if (same(a.tun, a.tuid)) { Unit &m = us[a.tun]; int mt = id(m.x, m.y); if (far(mt, here) <= 1) { a.face = m.x < a.x; bool fights = m.k == U_BOAR; int before = m.hp; hurt(a.tun, 2, 0); if (before <= 2) did(DO_HUNT, mt); if (fights && before > 2 && rng.p(0.4f)) { hurt(u, 1, 0); if (!a.k) return; } a.wait = 0.6f; return; } } break;
		default: break;
	}
	a.act = A_NONE; a.tgt = -1;
	if (lulled(a)) return;
	if (!inside) {                           // land shrank, or the banner moved on
		int g = -1; flood4(here, 2500, passAny, [&](int j, int) { if (allowed(j) && walk(j)) { g = j; return true; } return false; });
		if (g >= 0) { route(a, g, false); if (ban && a.plen > 10) a.plen = 10; } else { a.wait = 1; for (int d = 0; d < 4; d++) { int j = step(here, d); if (j >= 0 && (thing[j] == T_TREE || thing[j] == T_CACTUS)) { a.act = A_CHOP; a.tgt = j; break; } } } return;
	}
	// One look around: the nearest of each thing worth doing.
	enum { FOE, SITE, HOME, FIRE, LOGS, MEAT, GAME, TREE, PAGE, HURT, KINDS }; int near[KINDS]; for (int &n : near) n = -1; int gameU = -1; bool hungry = C.food < C.pop * 60.f; float bestPage = 1e9f; bool lived = std::max({C.stop[0], C.stop[1], C.stop[2]}) > P.rune_ink;
	const Building *M = C.mainb >= 0 ? &bs[C.mainb] : nullptr;
	flood4(here, 900, pass, [&](int j, int) {
		if (!allowed(j)) { if (near[FOE] < 0 && orcFoeThing(a.col, j)) near[FOE] = j; return false; }
		for (int o = uhead[j]; o >= 0; o = us[o].nxt) { if (near[FOE] < 0 && orcFoeUnit(a, us[o])) near[FOE] = j; if (gameU < 0 && (us[o].k == U_BOAR || us[o].k == U_RABBIT)) { gameU = o; near[GAME] = j; } }
		u8 th = thing[j];
		if (th == T_BUILDING) { const Building &b = bs[tcol[j]]; if (b.col != a.col) { if (near[FOE] < 0) near[FOE] = j; } else { if (!b.built && near[SITE] < 0) near[SITE] = j; if (b.built && b.hp < b.mhp && near[HURT] < 0) near[HURT] = j; if (b.kind == B_MAIN && near[HOME] < 0) near[HOME] = j; if (b.kind == B_CAMP && near[FIRE] < 0) near[FIRE] = j; } }
		else if (th == T_RING) { if (near[FOE] < 0) near[FOE] = j; }
		else if (th == T_TREE || th == T_CACTUS) { if (near[TREE] < 0) near[TREE] = j; }
		if (item[j] == I_LOG && near[LOGS] < 0) near[LOGS] = j; if ((item[j] == I_BOAR || item[j] == I_RABBIT) && near[MEAT] < 0) near[MEAT] = j;
		if (M && (!mark[j] || (lived && mark[j] < 16)) && !solid(j) && !wet(j)) {      // the next letter on the page: rows two apart, a gap between words
			int gx = j % W - M->x + 400, gy = j / W - M->y + 400; if ((gy & 1) == 0 && gx % 6 != 5) { int row = abs(gy - 400) / 2; float s = row * 20.f + ((row & 1) ? gx - 380 : 420 - gx) + rng.f() * 3 + (mark[j] ? 30 : 0); if (s < bestPage) { bestPage = s; near[PAGE] = j; } } }
		return false;
	});
	auto go = [&](int k, u8 act) { if (near[k] < 0) return false; a.act = act; a.tgt = near[k]; route(a, near[k], !pass(near[k])); return true; };
	if (ban) {                               // on a raid: fight first, then loot
		if (go(FOE, A_FIGHT)) { a.act = A_NONE; return; } if (!a.carry && go(MEAT, A_PICK)) return; if (!a.carry && gameU >= 0) { a.tun = gameU; a.tuid = us[gameU].uid; go(GAME, A_HUNT); return; }
		stroll(a, u, 0.2f, 0.8f, pass); return;
	}
	if (C.alarm > 0 && near[FOE] >= 0) { go(FOE, A_NONE); return; }
	if (a.carry) { if (a.carry == I_LOG ? go(HOME, A_DELIVER) : (go(FIRE, A_DELIVER) || go(HOME, A_DELIVER))) return; if (near[TREE] >= 0) { go(TREE, A_CHOP); return; } }
	else {
		if (near[SITE] >= 0 && rng.p(0.8f)) { go(SITE, A_BUILD); return; }
		if (go(MEAT, A_PICK)) return;
		if (hungry && gameU >= 0) { a.tun = gameU; a.tuid = us[gameU].uid; go(GAME, A_HUNT); return; }
		if (go(LOGS, A_PICK)) return;
		if (near[HURT] >= 0 && C.alarm <= 0 && rng.p(0.3f)) { go(HURT, A_BUILD); return; }
		bool spare = C.path == 3 && C.flag;   // hunt-lords keep a wood standing
		float sacred = C.pol[P_SACRED], gather = C.pol[P_GATHER];
		if (near[PAGE] >= 0 && C.store > 8 && rng.p(0.42f * sacred / (0.42f * sacred + 0.58f * gather))) { go(PAGE, A_GLYPH); return; }
		if (near[TREE] >= 0 && !(spare && C.store > 30)) { go(TREE, A_CHOP); return; }
		if (gameU >= 0 && C.food < P.boar_meals * 10) { a.tun = gameU; a.tuid = us[gameU].uid; go(GAME, A_HUNT); return; }
		if (near[PAGE] >= 0 && C.store > 2) { go(PAGE, A_GLYPH); return; }
	}
	if (near[FOE] >= 0) { go(FOE, A_NONE); return; }
	stroll(a, u, 0.4f, 1.6f, pass);
}

void clanThink(int c) {
	Colony &C = cs[c]; if (C.mainb < 0) return; const Building &M = bs[C.mainb]; int mx = M.x, my = M.y;
	C.alarm = std::max(0.f, C.alarm - 1); C.hungry = C.food <= 0 ? C.hungry + 1 : std::max(0.f, C.hungry - 3);
	float eat = C.pop * (C.tier == 3 ? 1.35f : 1.f); C.food = std::max(0.f, C.food - eat);
	int huts = 0, flags = 0, sites = 0, suns = 0, camps = 0; bool soaked = false;
	for (int k : C.blds) { Building &b = bs[k]; if (!b.built) sites++; if (b.kind == B_HUT) huts++; if (b.kind == B_FLAG) flags++; if (b.kind == B_SUN) suns++; if (b.kind == B_CAMP) camps++; }
	for (size_t j = 0; j < C.blds.size(); j++) { int k = C.blds[j]; Building &b = bs[k]; float w = 0; for (int y = b.y; y < b.y + b.h; y++) for (int x = b.x; x < b.x + b.w; x++) w = std::max(w, flood[id(x, y)]); if (w > 0.35f) { soaked = true; hitBuilding(k, 1.5f, 0); if (!C.alive) return; } }
	for (int k : C.blds) if (bs[k].kind == B_SUN && bs[k].built) { sunBurns(k); if (bs[k].aux > 0) C.stop[2] += 0.03f; }
	for (float &x : C.stop) x *= 1 - P.rune_forget; if (soaked) C.stop[2] += 0.12f; C.stop[2] += std::min(1.f, C.fxx / 160) * P.rune_shore; if ((int)now % 30 == c % 30) C.fxx = (float)countDisc(mx, my, 13, [&](int i) { return wet(i); });
	if (C.pop == 0 && C.store < P.orc_cost) return;                       // an empty camp stands until something takes it
	int cap = 5 + huts * 2 + (C.tier == 3 ? 3 : 0);
	// Growing up, and the path the surroundings pick.
	if (C.tier == 1 && C.works >= P.orc_t2 && flags >= 1) {
		C.tier = 2; int wt = 0, foes = 0, game = 0; disc(mx, my, 13, [&](int i, float) { if (wet(i)) wt++; for (int o = uhead[i]; o >= 0; o = us[o].nxt) { if (us[o].k == U_BOAR || us[o].k == U_RABBIT) game++; else if (us[o].col && us[o].col != c && us[o].k != U_FISH) foes++; } });
		float s1 = foes * 0.5f + (C.hungry > 0 ? 3 : 0) + C.pol[P_FIGHT] * 2, s2 = wt / 45.f + C.pol[P_SACRED] * 1.5f, s3 = game * 0.5f + C.food / (P.boar_meals * 5) + C.pol[P_GATHER];
		C.path = s1 >= s2 && s1 >= s3 ? 1 : s2 >= s3 ? 2 : 3; static const char *nm[] = {"", "Reavers", "Sun-scribes", "Hunt-lords"}; rezone(c);
		say(E_TIER, c, mx, my, C.name + " raises a second banner and becomes " + nm[C.path]);
	} else if (C.tier == 2 && C.works >= P.orc_t3 && flags >= 3) { C.tier = 3; rezone(c); say(E_TIER, c, mx, my, C.name + " raises the golden banner"); }
	if (C.tier == 3 && flags >= 2 && C.pop >= 8 && ((C.hungry > 15 && rng.p(P.schism * 4)) || (flags >= 4 && rng.p(P.schism * 0.12f)))) { schismClan(c); return; }
	if (C.path == 3) C.flag = countDisc(mx, my, 8, [&](int i) { return thing[i] == T_TREE; }) < 14;
	if (C.pop < cap && C.store >= P.orc_cost && (C.food > C.pop * 25 || C.pop < 3)) { if (birthOrc(c)) { C.store -= P.orc_cost * (hue(id(mx, my + 2)) == 3 ? 0.4f : 1.f); C.stop[1] += 0.4f; } return; }
	if (now >= C.raid && C.banner < 0 && C.pop >= 5 && C.store >= 8) { C.raid = now + P.raid_every_s * rng.r(0.7f, 1.4f) * (C.path == 1 ? 0.5f : 1.f) / std::max(0.3f, C.pol[P_FIGHT]) * (C.hungry > 0 ? 0.6f : 1.f); if (C.tier >= 2 || C.hungry > 0 || C.pol[P_FIGHT] > 1.1f) startRaid(c); }
	if (sites) return;
	if (!camps && C.store >= 5) for (int t = 0; t < 20; t++) { int x = mx - 4 + rng.i(10), y = my - 4 + rng.i(11); if (canBuild(c, x, y, 2, 1)) { C.store -= 5; addBuilding(B_CAMP, c, x, y, 2, 1, 80, false); return; } }
	bool barren = countDisc(mx, my, 7, [&](int i) { return thing[i] == T_TREE || thing[i] == T_CACTUS; }) == 0;
	if (C.store >= 10 && ((soaked && suns < 6) || (C.path == 2 && suns < C.tier * 2) || (C.tier == 3 && barren && suns < 3))) { // sun symbols go where the wet is
		int bx = -1, by_ = -1; float best = -1; for (int t = 0; t < 40; t++) { int i = rng.i(N); if (t < 38) { int R = 13; i = -1; int x = mx + rng.i(2 * R) - R, y = my + rng.i(2 * R) - R; if (in(x, y)) i = id(x, y); } if (i < 0 || !canBuild(c, i % W, i / W, 2, 2)) continue; float s = rng.f(); disc(i % W, i / W, 4, [&](int j, float) { s += flood[j] * 3 + (wet(j) ? 0.4f : 0) + (thing[j] == T_CORAL ? 2 : 0) - (thing[j] == T_BUILDING && bs[tcol[j]].kind == B_SUN ? 4 : 0); }); if (s > best) { best = s; bx = i % W; by_ = i / W; } }
		if (bx >= 0) { C.store -= 10; addBuilding(B_SUN, c, bx, by_, 2, 2, 90, false); if (suns == 0) say(E_WONDER, c, bx, by_, C.name + " raises the word of the Radiant Father"); return; }
	}
	if (huts < 1 + flags && C.store >= P.orc_cost && C.pop >= cap - 1) for (int t = 0; t < 25; t++) { const Building &f = bs[C.blds[rng.i((int)C.blds.size())]]; int x = f.x - 3 + rng.i(7), y = f.y - 3 + rng.i(7); if (canBuild(c, x, y, 2, 2)) { C.store -= P.orc_cost; addBuilding(B_HUT, c, x, y, 2, 2, 150, false); return; } }
	if (C.store >= P.orc_expand_cost / std::max(0.5f, C.pol[P_GROW]) && C.pop >= std::min(cap, 5)) {
		float reach = 11 + 9 * C.pol[P_RANGE] + C.tier * 4; int bx = -1, by_ = 0; float best = 0.5f;
		for (int t = 0; t < 50; t++) { int R = (int)reach; int x = mx + rng.i(2 * R + 1) - R, y = my + rng.i(2 * R + 1) - R; if (!in(x, y) || !canBuild(c, x, y, 2, 2)) continue; float s = 0;
			disc(x, y, 5, [&](int j, float) { if (zoned(C, j)) return; s += 0.05f; if (thing[j] == T_TREE) s += 1; if (wet(j)) s -= 0.06f; if (orcFoeThing(c, j)) s += 0.6f * C.pol[P_FIGHT]; for (int o = uhead[j]; o >= 0; o = us[o].nxt) if (us[o].k == U_BOAR) s += hungerPull(C); });
			if (s > best) { best = s; bx = x; by_ = y; } }
		if (bx >= 0) { C.store -= P.orc_expand_cost / std::max(0.5f, C.pol[P_GROW]); addBuilding(B_FLAG, c, bx, by_, 2, 2, 200, false); }
	}
}
float hungerPull(const Colony &C) const { return C.food < C.pop * 120.f ? 4.f : 1.f; }
void sunBurns(int k) {                      // the only thing that dries land: it drains shallows and parches the ground
	Building &b = bs[k]; b.aux = 0; int c = b.col; disc(b.x + 1, b.y + 1, 4.6f, [&](int i, float) {
		if (thing[i] == T_BUILDING) { flood[i] = std::max(0.f, flood[i] - P.coral_wet * 3); return; }
		if (wet(i)) { if (depth[i] < 1.6f && thing[i] != T_CORAL) { bool shore = false; for (int d = 0; d < 4; d++) { int j = step(i, d); if (j >= 0 && !wet(j)) shore = true; } if (shore && rng.p(P.sun_dry * 1.5f)) { toLand(i, c, 0); arid[i] = std::max(arid[i], 0.4f); } b.aux = 1; } else if (thing[i] == T_CORAL && rng.p(P.sun_dry)) hitThing(i, 1, -1, c); }
		else if (flood[i] > 0) { flood[i] = std::max(0.f, flood[i] - P.coral_wet * 1.2f); b.aux = 1; by(i, c); }
		else if (arid[i] < 0.95f) { arid[i] = std::min(1.f, arid[i] + P.sun_dry * 0.25f); by(i, c); b.aux = 1; } });
}
void schismClan(int c) {                     // too big to feed: an heir takes the farthest flag
	Colony &C = cs[c]; int far_ = -1; float bd = -1; for (int k : C.blds) if (bs[k].kind == B_FLAG && bs[k].built) { float d = hypotf((float)bs[k].x - C.x, (float)bs[k].y - C.y); if (d > bd) { bd = d; far_ = k; } } if (far_ < 0) return;
	int fx = bs[far_].x, fy = bs[far_].y; hitBuilding(far_, 1e9f, 0); if (!canBuild(0, fx, fy, 2, 3)) { fy -= 1; if (!canBuild(0, fx, fy, 2, 3)) return; }
	int n = raiseClan(fx, fy, c, C.store * 0.5f); cs[c].store *= 0.5f; cs[n].tier = 2; cs[n].path = (u8)(1 + rng.i(3)); cs[n].works = 40; cs[c].tier = 2; cs[c].works = (int)P.orc_t2; rezone(n); rezone(c);
	int take = cs[c].pop / 2; for (size_t u = 0; u < us.size() && take > 0; u++) if (us[u].k == U_ORC && us[u].col == c && far(id(us[u].x, us[u].y), id(fx, fy)) < 40) { us[u].col = n; us[u].act = 0; us[u].plen = us[u].ppos = 0; cs[c].pop--; cs[n].pop++; take--; }
	for (int k = 0; k < 2; k++) birthOrc(n);
	say(E_SPLIT, n, fx, fy, cs[c].name + " breaks in two: " + cs[n].name + " claims the flag as its own");
}
void startRaid(int c) {
	Colony &C = cs[c]; const Building &M = bs[C.mainb]; int from = id(M.x, M.y); int best = -1; float bs_ = 0; bool foe = false; bool hungry = C.food < C.pop * 80.f;
	for (int t = 0; t < 260; t++) { int R = (int)(26 + 14 * C.pol[P_RANGE]); int x = M.x + rng.i(2 * R + 1) - R, y = M.y + rng.i(2 * R + 1) - R; if (!in(x, y)) continue; int i = id(x, y); if (zoned(C, i) || wet(i)) continue; float s = 0; bool f = false;
		if (thing[i] == T_BUILDING && bs[tcol[i]].col != c) { s = 5 * C.pol[P_FIGHT]; f = true; } else if (thing[i] == T_RING) { s = 6; f = true; }
		for (int o = uhead[i]; o >= 0; o = us[o].nxt) { if (us[o].k == U_BOAR || us[o].k == U_RABBIT) s += hungry ? 8 : 1.5f; else if (us[o].k == U_HOLDER) { s += 3; f = true; } }
		s -= far(i, from) * 0.06f; if (s > bs_) { bs_ = s; best = i; foe = f; } }
	if (best < 0) return; int st = -1; for (int t = 0; t < 12; t++) { int x = M.x - 1 + rng.i(4), y = M.y - 1 + rng.i(5); if (in(x, y) && walk(id(x, y))) { st = id(x, y); break; } } if (st < 0) return;
	int u = spawn(U_BANNER, st, c, 20); cs[c].pop--; us[u].food = P.raid_s * (0.7f + 0.3f * C.tier); us[u].tgt = best; C.banner = u; C.store -= 8; C.stop[0] += 5;
	int want = std::max(3, (int)(C.pop * (C.path == 1 ? 0.75f : 0.5f))); for (size_t k = 0; k < us.size() && want > 0; k++) if (us[k].k == U_ORC && us[k].col == c && !us[k].carry) { us[k].party = 1; us[k].plen = us[k].ppos = 0; us[k].act = 0; want--; }
	if (foe) say(E_WAR, c, best % W, best / W, C.name + (hungry ? " marches hungry" : " marches") + " on " + targetName(best));
}
std::string targetName(int i) const { if (thing[i] == T_BUILDING) return cs[bs[tcol[i]].col].name; if (thing[i] == T_RING) return cs[nodes[tcol[i]].col].name; for (int o = uhead[i]; o >= 0; o = us[o].nxt) if (us[o].col) return cs[us[o].col].name; return "the wild"; }
void banner(int u) {                        // a flag on a palanquin: a moving piece of territory
	Unit &a = us[u]; Colony &C = cs[a.col]; int here = id(a.x, a.y); auto pass = [&](int j) { return walk(j) || (!wet(j) && thing[j] != T_BUILDING); };
	if (!C.alive || C.mainb < 0) { kill(u); return; }
	a.food -= DT; bool fight = false; if ((tick + u) % 5 == 0) { unitsNear(a.x, a.y, 5, [&](int o, float) { if (us[o].col && us[o].col != a.col && (us[o].k == U_ORC || us[o].k == U_HOLDER || us[o].k == U_CAP || us[o].k == U_TENDER)) fight = true; }); if (!fight) disc(a.x, a.y, 4, [&](int i, float) { if (orcFoeThing(a.col, i)) fight = true; }); a.val = fight; if (!C.pop) { kill(u); return; } }
	if (a.val && a.food > 0 && a.prog >= 1) { a.plen = a.ppos = 0; return; }
	if (!walkOn(a, u, ORC_SPEED * 0.62f, pass)) return;
	int home = mainTile(C); if (a.food <= 0 && a.tgt != home) a.tgt = home;
	if (far(here, a.tgt) <= 3) { if (a.tgt == home) { cs[a.col].banner = -1; cs[a.col].pop++; remove(u); return; } a.food = std::min(a.food, 25.f); a.wait = 2; if (a.food <= 0) a.tgt = home; return; }
	bool ok = false; int close = here, cd = far(here, a.tgt); flood4(here, 5000, pass, [&](int j, int) { int d = far(j, a.tgt); if (d < cd && pass(j)) { cd = d; close = j; } if (j == a.tgt) { ok = true; return true; } return false; });
	if (ok) route(a, a.tgt, !pass(a.tgt)); else if (close != here) { route(a, close, false); a.tgt = a.tgt == home ? home : close; } else if (a.tgt != home) a.tgt = home; else { a.wait = 1; a.age += 1; if (a.age > 60) { cs[a.col].banner = -1; cs[a.col].pop++; remove(u); } }
}
