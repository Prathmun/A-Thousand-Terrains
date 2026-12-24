// RUNE LIGHT. A clan's letters glow in the colour of what it has lived through: red for war,
// green for growth, blue for water. Light adds, so where colours fall on the same ground they
// make another one, and the light does not care which clan wrote it.
//   red      orcs strike harder                     green    the cut ground grows back
//   blue     water is held off and pushed back      yellow   orcs mend, and are born cheaply
//   magenta  burns everything that is not an orc    cyan     a spring: roots climb past their moisture
//   white    the whole Word. A golden clan with enough of it writes the land again, once, and
//            the page burns out: the orcs' apex, and its fall.
// A letter is mark & 15; its colour is mark >> 4 (1 red, 2 green, 4 blue, 0 still dark).
// A clan's memory of war, growth and water is stop[0..2], and fades.

u8 hue(int i) const { const u8 *l = &light[(size_t)i * 3]; float t = P.rune_lit; return (u8)((l[0] >= t) | (l[1] >= t) << 1 | (l[2] >= t) << 2); }
u8 inkOf(const Colony &C) {                  // what this clan has to write about just now
	float w[3], s = 0; for (int k = 0; k < 3; k++) { w[k] = C.stop[k] > P.rune_ink ? C.stop[k] : 0; s += w[k]; } if (s <= 0) return 0;
	auto pick = [&]() { float r = rng.f() * s; for (int k = 0; k < 3; k++) { r -= w[k]; if (r <= 0 && w[k] > 0) return 1 << k; } return w[2] > 0 ? 4 : w[1] > 0 ? 2 : 1; };
	int c = pick(); if (C.tier == 3 && rng.p(0.5f)) c |= pick(); return (u8)c;   // under a golden banner one letter can hold two meanings
}
void shine() {
	std::fill(light.begin(), light.end(), (u8)0); static const int K[3][3] = {{90, 60, 25}, {60, 45, 14}, {25, 14, 0}};
	for (int i = 0; i < N; i++) { int c = mark[i] >> 4; if (!c) continue; int x = i % W, y = i / W;
		for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) { int k = K[abs(dy)][abs(dx)]; if (!k || !in(x + dx, y + dy)) continue; u8 *l = &light[(size_t)id(x + dx, y + dy) * 3]; for (int b = 0; b < 3; b++) if (c >> b & 1) l[b] = (u8)std::min(255, l[b] + k); } }
}
void runeTick() {                            // once a second
	if (tick % 20 == 8) shine();
	white.assign(cs.size(), 0);
	for (int i = 0; i < N; i++) {
		if (mark[i] >> 4 && rng.p(owner[i] && cs[owner[i]].kind == C_ORC ? P.rune_fade * 0.4f : P.rune_fade)) mark[i] &= 15;   // the glow goes out before the letter does
		const u8 *l = &light[(size_t)i * 3]; if (!(l[0] | l[1] | l[2])) continue; u8 h = hue(i); int o = owner[i];
		if (h == 7) { if (o && cs[o].kind == C_ORC) white[o]++; continue; }
		if (wet(i)) { if (h == 4 && depth[i] > 1.1f) raise(i, P.rune_water, o, 1); continue; }
		if (h == 4) { if (flood[i] > 0) { flood[i] = std::max(0.f, flood[i] - P.rune_water); by(i, o); } }
		else if (h == 2) { if (roots[i] < 0.72f && smooth[i] < 0.8f) { roots[i] = std::min(0.72f, roots[i] + P.rune_grow); by(i, o); } }
		else if (h == 6) { roots[i] = std::min(1.f, roots[i] + P.rune_grow * 2); arid[i] = std::max(0.f, arid[i] - 0.004f); if (smooth[i] > 0.5f) smooth[i] -= 0.004f; by(i, o); if (thing[i] == T_NONE && !item[i] && isGrass(i) && rng.p(0.002f)) { thing[i] = T_BERRY; tage[i] = now; } }
		else if (h == 5 && thing[i] == T_RING && rng.p(0.3f)) hitThing(i, 1, -1, o);
	}
	size_t n = us.size(); for (size_t u = 0; u < n; u++) { Unit &a = us[u]; if (!a.k) continue; u8 h = hue(id(a.x, a.y)); if (h == 3 || h == 7) { if (a.k == U_ORC && a.hp < a.mhp && rng.p(0.25f)) a.hp++; } else if (h == 5 && a.k != U_ORC && a.k != U_BANNER && rng.p(P.rune_burn)) hurt((int)u, a.k == U_DREAMER ? 4 : 1, owner[id(a.x, a.y)]); }
	for (size_t c = 1; c < white.size(); c++) if (cs[c].alive && cs[c].tier == 3 && white[c] >= P.rune_word && rng.p(0.02f)) theWord((int)c);
}
void theWord(int c) {                        // the world was written, and can be rewritten
	Colony &C = cs[c]; int n = 0, at = -1; for (int i = 0; i < N; i++) if (owner[i] == c && hue(i) == 7 && rng.i(++n) == 0) at = i; if (at < 0) return; int x = at % W, y = at / W; float R = P.rune_reach;
	say(E_WONDER, c, x, y, C.name + " speaks the whole Word, and the land is written again");
	std::vector<int> v; unitsNear(x, y, R, [&](int u, float) { if (us[u].col != c && us[u].k != U_FISH) v.push_back(u); }); for (int u : v) hurt(u, us[u].k == U_DREAMER ? 60 : 8, c);
	disc(x, y, R, [&](int i, float d) {
		if (thing[i] == T_BUILDING) { if (bs[tcol[i]].col != c) hitThing(i, 60, -1, c); mark[i] = 0; return; } if (thing[i] == T_RING) killNode(tcol[i], "was unwritten");
		if (d > R - 2 && rng.p(0.4f)) return; if (wet(i)) { if (depth[i] >= 4) { raise(i, 3, c, 1.2f); return; } toLand(i, c, 0.5f); } else if (thing[i] == T_CACTUS || thing[i] == T_STUMP) thing[i] = T_NONE;
		mark[i] = 0; flood[i] = 0; arid[i] = 0; smooth[i] = 0.4f; roots[i] = std::max(roots[i], rng.r(0.55f, 0.9f)); by(i, c); });
	for (int i = 0; i < N; i++) if (owner[i] == c) mark[i] = mark[i] ? (rng.p(0.7f) ? 0 : mark[i] & 15) : 0;   // the page burns out
	if (!C.alive) return; C.stop[0] = C.stop[1] = C.stop[2] = 0; C.tier = 2; C.works = 0; C.flag = 0; C.store *= 0.3f; rezone(c); std::fill(light.begin(), light.end(), (u8)0); shine();
}
