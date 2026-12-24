// What the eye gets: turns the world into sprite instances and ground textures. Reads the
// world, never changes it. Every mechanic in the simulation should have something here.
#pragma once
#include "world.h"
#include "atlas.h"
struct Inst { float ax, bx, p0, ox, ay, by, p1, oy, r, g, b, a, u, v, w, h; };
struct Draw {
	std::vector<Inst> v, glow; struct Prev { float x, y; u32 uid; }; std::vector<Prev> prev; float t = 0, k = 1;
	static float h1(u32 n) { n = (n ^ 61) ^ (n >> 16); n *= 9; n ^= n >> 4; n *= 0x27d4eb2d; n ^= n >> 15; return (n & 0xffff) / 65536.f; }
	static void pos(const Unit &a, float &x, float &y) { if (a.k == U_HOLDER) { x = a.fx * 8; y = a.fy * 8; return; } float p = std::min(1.f, a.prog); x = (a.ox + (a.x - a.ox) * p) * 8 + 4; y = (a.oy + (a.y - a.oy) * p) * 8 + 4; }
	void remember(const World &w) { prev.resize(w.us.size()); for (size_t i = 0; i < w.us.size(); i++) if (w.us[i].k) { pos(w.us[i], prev[i].x, prev[i].y); prev[i].uid = w.us[i].uid; } else prev[i].uid = 0; }
	// Put sprite s with its top left at x, y. alpha >= 2 flashes white. tint: colour the whole sprite.
	void put(std::vector<Inst> &o, int s, float x, float y, u32 rgb = 0xffffff, float alpha = 1, bool flip = false, bool tint = false, float sc = 1) {
		const Spr &q = SPR[s]; Inst i; float W = q.w * sc, H = q.h * sc; x = floorf(x + 0.5f); y = floorf(y + 0.5f); i.ax = flip ? -W : W; i.bx = 0; i.p0 = 0; i.ox = flip ? x + W : x; i.ay = 0; i.by = H; i.p1 = 0; i.oy = y; i.r = (rgb >> 16 & 255) / 255.f; i.g = (rgb >> 8 & 255) / 255.f; i.b = (rgb & 255) / 255.f; i.a = alpha; i.u = q.x; i.v = q.y; i.w = tint ? -(float)q.w : (float)q.w; i.h = q.h; o.push_back(i);
	}
	void mid(int s, float cx, float by, u32 rgb = 0xffffff, float alpha = 1, bool flip = false, bool tint = false, float sc = 1) { put(v, s, cx - SPR[s].w * sc * 0.5f, by - SPR[s].h * sc, rgb, alpha, flip, tint, sc); }
	void dot(float x, float y, u32 rgb, int n = 1, float a = 1) { put(v, S_dot1 + n - 1, x - n * 0.5f, y - n * 0.5f, rgb, a, false, true); }
	void light(float cx, float cy, float r, u32 rgb, float a) { put(glow, S_glow, cx - r, cy - r, rgb, a, false, true, r / 32); }
	void bar(float cx, float y, float w, float f, u32 rgb = 0xff3b3b) { f = std::min(1.f, std::max(0.f, f)); Inst i; put(v, S_dot1, cx - w / 2 - 1, y - 1, 0x0d0b1a, 0.9f, false, true); v.back().ax = w + 2; v.back().by = 3; put(v, S_dot1, cx - w / 2, y, rgb, 1, false, true); v.back().ax = std::max(1.f, floorf(w * f)); (void)i; }

	void ground(const World &w, std::vector<u8> &o) {      // three RGBA layers, one after another
		o.assign((size_t)w.N * 12, 0); u8 *a = o.data(), *b = a + w.N * 4, *c = b + w.N * 4; auto q = [](float f) { return (u8)std::min(255.f, std::max(0.f, f * 255)); };
		for (int i = 0; i < w.N; i++) {
			a[i * 4] = q(w.depth[i] / 6.375f); a[i * 4 + 1] = q(w.roots[i]); a[i * 4 + 2] = q(w.smooth[i]); a[i * 4 + 3] = q(w.arid[i]);
			b[i * 4] = w.mark[i]; b[i * 4 + 1] = q(w.flood[i]); b[i * 4 + 2] = w.thing[i] == T_CORAL ? (u8)(1 + std::min(250.f, (w.now - w.tage[i]) / 6)) : 0; int c0 = w.owner[i]; bool dead = b[i * 4 + 2] && !w.cs[w.tcol[i]].alive; b[i * 4 + 3] = (u8)((w.tend[i] ? 1 : 0) | (c0 ? w.cs[c0].kind << 1 : 0) | (dead ? 32 : 0) | (w.thing[i] == T_CORAL && w.cs[w.tcol[i]].flag ? 64 : 0));
			if (c0) { u32 r = w.cs[c0].rgb; c[i * 4] = r >> 16; c[i * 4 + 1] = r >> 8 & 255; c[i * 4 + 2] = r & 255; c[i * 4 + 3] = (u8)(1 + c0 % 255); }
		}
	}

	void threads(const World &w, int x0, int y0, int x1, int y1) {
		for (const Edge &e : w.edges) {
			const Node &A = w.nodes[e.a], &B = w.nodes[e.b]; if (std::max(A.x, B.x) < x0 || std::min(A.x, B.x) > x1 || std::max(A.y, B.y) < y0 || std::min(A.y, B.y) > y1) continue; const Colony &C = w.cs[A.col];
			float ax = A.x * 8 + 4, ay = A.y * 8 + 5, dx = B.x * 8 + 4 - ax, dy = B.y * 8 + 5 - ay, l = hypotf(dx, dy); if (l < 1) continue; float nx = -dy / l, ny = dx / l; float grown = std::min(1.f, e.age / 12); u32 s = (u32)(e.a * 7919 + e.b * 104729); float ph = h1(s) * 6.28f, bend = (h1(s + 1) - 0.5f) * 7;
			u32 col = C.path == 2 ? 0xe8be78 : C.path == 3 ? 0xa8e8c0 : 0xffe9a0; bool sick = A.blight > 0 || B.blight > 0;
			for (float d = 0; d < l * grown; d += 1.5f) { float f = d / l, off = sinf(f * 3.1416f) * (bend + sinf(f * 14 + ph) * 1.3f); float x = ax + dx * f + nx * off, y = ay + dy * f + ny * off; u32 c = col; if (sick && ((int)(d / 3) & 1)) c = 0x5b2050; if (e.strain > 0.2f && ((int)(d / 2 + t * 6) & 3) == 0) c = 0xff3b3b; dot(x, y, c, 1, 0.85f); }
			if (!sick) { float f = fmodf(t * 0.13f + h1(s + 2), 1.f); if (f < grown) { float off = sinf(f * 3.1416f) * (bend + sinf(f * 14 + ph) * 1.3f); dot(ax + dx * f + nx * off, ay + dy * f + ny * off, 0xffffff, 2); } }   // sap on the move
		}
	}
	void things(World &w, int i) {
		int x = i % w.W * 8, y = i / w.W * 8; u32 s = (u32)i * 2654435761u;
		switch (w.thing[i]) {
			case T_TREE: { float age = w.now - w.tage[i]; put(v, S_shadow, x, y + 5); if (w.thp[i] < 4 && age < w.P.tree_grow_s) put(v, S_sapling, x, y); else put(v, S_pine0 + (int)(h1(s) * 4), x + (int)(h1(s + 1) * 3) - 1, y - 1, 0xffffff, 1, h1(s + 2) > 0.5f); break; }
			case T_CACTUS: put(v, S_shadow, x, y + 5); put(v, S_cactus, x, y - 1, 0xffffff, 1, h1(s) > 0.5f); break; case T_BERRY: put(v, S_berry, x, y + 1, 0xffffff, 1, h1(s) > 0.5f); break; case T_STUMP: put(v, S_stump, x + 1, y + 2); break;
			case T_WEED: put(v, S_weed, x, y + sinf(t * 1.5f + h1(s) * 6) * 0.8f, 0xffffff, 0.9f, sinf(t * 0.8f + h1(s) * 6) > 0); break;
			case T_LANTERN: { float a = 0.5f + 0.5f * sinf(t * 0.9f + h1(s) * 6.28f), q = std::min(1.f, (w.now - w.tage[i]) / 60); u32 c = h1(s + 3) > 0.35f ? 0x00e5ff : 0x9b5cff; float yy = y + 4 + sinf(t * 0.6f + h1(s + 1) * 6) * 1.5f, xx = x + 2 + h1(s + 2) * 4; for (int k = 0; k < 3; k++) dot(xx + sinf(t + k) * 0.6f, yy + 2 + k * 1.5f, 0x2e2a5c, 1); dot(xx, yy, c, 2, q * (0.5f + 0.5f * a)); light(xx, yy, 9 + 2 * a, c, 0.5f * q * a); break; }
			case T_RING: { const Node &n = w.nodes[w.tcol[i]]; const Colony &C = w.cs[n.col]; int sp = C.tier == 3 ? S_ring3 : C.tier == 2 ? S_ring2 : S_ring1; if (n.age < 25) sp = S_ring1; put(v, S_shadow, x, y + 5); mid(sp, x + 4, y + 8, 0xffffff, n.hit > 0.2f ? 2.f : 1.f); if (n.blight > 0) put(v, S_blight, x + 1, y - 1 + sinf(t * 3)); if (C.tier == 3) light(x + 4, y, 22 + 2 * sinf(t + h1(s) * 6), 0xff8a1f, 0.42f); if (n.hp < 14 && n.age > 60) bar(x + 4, y - 8, 10, n.hp / 20); break; }
			case T_BUILDING: { const Building &b = w.bs[w.tcol[i]]; if (w.id(b.x, b.y + b.h - 1) == i) building(w, b); break; }
			default: break;
		}
		if (w.item[i]) { int sp = -1; bool sea = w.wet(i); float al = 1; int dy = sea ? (int)(sinf(t + h1(s) * 6) * 1.2f) : 0; switch (w.item[i]) { case I_LOG: sp = S_log; break; case I_BOAR: sp = S_dboar; break; case I_RABBIT: sp = S_drabbit; break; case I_FISH: sp = S_fishdead0 + std::min(2, (int)(w.iage[i] / 40)); break; case I_ORC: sp = S_dorc; break; case I_CRAB: sp = S_dcrab; break; case I_HULK: sp = S_dhulk; break; case I_DREAMER: sp = S_ddreamer; break; case I_SPARK: sp = S_spark; al = 0.6f + 0.4f * sinf(t * 5 + h1(s) * 6); break; } if (sp >= 0) mid(sp, x + 4, y + 8 + dy, 0xffffff, al); }
	}
	void building(World &w, const Building &b) {
		const Colony &C = w.cs[b.col]; float x = b.x * 8, y = b.y * 8, W = b.w * 8, H = b.h * 8; u32 c = C.rgb; bool hit = b.hit > 0.3f; bool hurt = C.alarm > 0;
		if (!b.built) { for (int yy = 0; yy < b.h; yy++) for (int xx = 0; xx < b.w; xx++) put(v, S_site, x + xx * 8, y + yy * 8); bar(x + W / 2, y - 3, W - 2, b.prog / w.P.orc_build_s, 0xffe03a); return; }
		put(v, S_shadow, x, y + H - 3); if (b.w > 1) put(v, S_shadow, x + W - 8, y + H - 3);
		int s = 0; switch (b.kind) { case B_MAIN: s = hurt ? S_mainhit : C.tier == 3 ? S_main3 : C.tier == 2 ? S_main2 : S_main1; break; case B_FLAG: s = hurt && b.hit > 0 ? S_flaghit : S_flag; break; case B_HUT: s = S_hut; break; case B_CAMP: s = C.food <= 0 ? S_campcold : (int)(t * 5) & 1 ? S_camp1 : S_camp0; break; case B_SUN: s = b.aux > 0 ? S_sun1 : S_sun0; break; }
		mid(s, x + W / 2, y + H, c, hit ? 2.f : 1.f);
		if (b.kind == B_CAMP && C.food > 0) light(x + 8, y + 4, 20 + 2 * sinf(t * 7), 0xff8a1f, 0.4f);
		if (b.kind == B_SUN && b.aux > 0) { light(x + 8, y + 5, 38 + 3 * sinf(t * 2), 0xffe03a, 0.45f); for (int n = 0; n < 3; n++) { float f = fmodf(t * 0.35f + n * 0.333f, 1.f); dot(x + 4 + n * 4 + sinf(t * 2 + n) * 2, y - f * 14, f < 0.4f ? 0xff8a1f : 0x4a4e8c, 1, 1 - f); } }
		if (b.kind == B_MAIN && C.hungry > 0) { put(v, S_drabbit, x + 5, y - 6 - fabsf(sinf(t * 2)) * 2, 0xffffff, 0.9f); }
		if (b.hp < b.mhp - 1) bar(x + W / 2, y - 3, W - 2, b.hp / b.mhp);
	}
	void orb(World &w, const Colony &C) {
		bool rolling = C.goal >= 0; float cx = rolling ? C.fxx * 8 : C.x * 8 + 4, cy = rolling ? C.fyy * 8 : C.y * 8 + 4; float bob = rolling ? 0 : sinf(t * 1.6f + C.born) * 2.5f; float y = cy - 18 + bob; u32 c = C.rgb; bool aligning = C.aux2 > 0;
		put(v, S_shadow, cx - 12, cy, 0xffffff, 1, false, false, 3); auto mo = [&](bool back) { for (int m = 0; m < C.tier - 1 && m < 2; m++) { float r = 5.f + m * 4, an = m ? C.hungry : C.ang; if (aligning) { an = -1.5708f; r = 2.2f + m * 1.6f + C.aux2 * 0.1f; } float sx = cosf(an), sy = sinf(an); if ((sy < 0) != back) continue; mid(S_moon, cx + sx * r * 8, cy + sy * r * 8 - 6, 0xffffff, C.stop[m] > 4.5f ? 2.f : 1.f); put(v, S_shadow, cx + sx * r * 8 - 4, cy + sy * r * 8 - 1); } };
		mo(true); put(v, S_orbaback, cx - 16, y - 16, c); put(v, S_orbbback, cx - 16, y - 16, c); put(v, S_orbcore, cx - 16, y - 16, c, C.alarm > 9 ? 2.f : 1.f); put(v, S_orbafront, cx - 16, y - 16, c); put(v, S_orbbfront, cx - 16, y - 16, c);
		for (int n = 0; n < 6; n++) { float a = t * (n & 1 ? 1.3f : -1.1f) + n * 2.1f, s = n & 1 ? 0.8f : -0.8f; float ex = cosf(a) * 14, ey = sinf(a) * 5; dot(cx + ex * 0.72f - ey * s, y + ex * s * 0.72f + ey, n & 1 ? 0x00e5ff : 0xffe03a, 2); }
		mo(false); light(cx, y, (aligning ? 60 + (30 - C.aux2) * 5 : 40) + 3 * sinf(t), aligning ? 0xffffff : 0x9b5cff, aligning ? 0.8f : 0.5f);
		if (C.tier >= 3) for (int b = 0; b < 4; b++) { float a = b * 1.5708f + 0.785f; put(v, S_booster, cx + cosf(a) * 56 - 4, cy + sinf(a) * 56 - 4, 0xffffff, 0.75f + 0.25f * sinf(t * 4 + b)); light(cx + cosf(a) * 56, cy + sinf(a) * 56, 12, 0x00e5ff, 0.4f); }
		float mh = w.P.orb_hp * C.tier; if (C.aux < mh - 1) bar(cx, y - 18, 28, C.aux / mh); if (C.debt > 2) bar(cx, y - 14, 28, C.debt / w.P.orb_cost, 0xff8a1f);
	}
	void dreamer(World &w, const Unit &a, float x, float y) {
		const Colony &C = w.cs[a.col]; float mood = a.val / w.P.dream_anger_max; int sc = C.tier == 3 ? 2 : 1; int arms = 5 + C.tier; float L = (C.tier == 1 ? 13.f : C.tier == 2 ? 24.f : 44.f); light(x, y, 40.f * sc + 10, 0x5b34a8, 0.5f);
		float tx = 0, ty = 0; bool reach = a.top > 0;
		for (int n = 0; n < arms; n++) { float base = 6.2832f * n / arms + 0.3f, ph = h1(a.uid * 31 + n) * 6; float px = x + cosf(base) * 7 * sc, py = y + sinf(base) * 5 * sc; float an = base; int S = (int)(L / 2); float w0 = reach ? 7.f : 1.4f; for (int s = 0; s < S; s++) { float f = (float)s / S; an += sinf(t * w0 + ph + f * 5) * 0.16f; px += cosf(an) * 2; py += sinf(an) * 1.7f; int d = f < 0.35f ? 2 + sc : f < 0.75f ? 1 + sc : sc; dot(px, py, f > 0.86f ? 0xe8e6ff : f > 0.7f ? 0x9b5cff : 0x5b34a8, std::min(4, d)); } } (void)tx; (void)ty;
		int e = mood < 0.08f ? S_dream0 : mood < 0.35f ? S_dream1 : S_dream2; mid(e, x, y + SPR[e].h * sc * 0.5f, 0xffffff, a.hit > 0.1f ? 2.f : 1.f, a.face, false, (float)sc); if (mood > 0.6f) { put(v, S_alarm, x - 2, y - 12 * sc - 9); }
		for (int n = 0; n < 4; n++) { float f = fmodf(t * 0.5f + n * 0.25f, 1.f); put(v, n & 1 ? S_bubble : S_bubs, x + sinf(n * 9.f + a.uid) * 12 * sc, y - f * 22 * sc, 0xffffff, 1 - f); } if (a.hp < a.mhp) bar(x, y - 9 * sc - 4, 18 * sc, (float)a.hp / a.mhp);
	}
	void unit(World &w, int u) {
		const Unit &a = w.us[u]; float x, y; pos(a, x, y); if ((size_t)u < prev.size() && prev[u].uid == a.uid) { float dx = x - prev[u].x, dy = y - prev[u].y; if (fabsf(dx) + fabsf(dy) < 24) { x = prev[u].x + dx * k; y = prev[u].y + dy * k; } }
		const Colony &C = w.cs[a.col]; u32 c = C.rgb; float fl = a.hit > 0.1f ? 2.f : 1.f; bool f = a.face; bool mv = a.prog < 1; int st = (int)(t * 8 + u) & 1; float hop = mv && st ? 1.f : 0.f; auto land = [&]() { put(v, S_shadow, x - 4, y + 1); };
		switch (a.k) {
			case U_ORC: { land(); float lx = a.act == A_FIGHT || a.act == A_CHOP ? (a.wait > 0.4f ? (f ? -2.f : 2.f) : 0) : 0; mid(mv && st ? S_orc1 : S_orc0, x + lx, y + 4 - hop, c, fl, f); if (a.carry) mid(a.carry == I_LOG ? S_log : a.carry == I_BOAR ? S_dboar : S_drabbit, x, y - 2 - hop); if (C.tier == 3) dot(x, y - 5 - hop, 0xffe03a, 2); if (a.act == A_GLYPH && a.wait > 0) { dot(x + (f ? -4 : 4), y + 3 - st, 0xe8e6ff, 2); } break; }
			case U_BANNER: land(); mid(S_palanquin, x, y + 4 - (mv ? st : 0), c, fl, f); break;
			case U_BOAR: land(); mid(S_boar, x, y + 4 - hop, 0, fl, !f); if (a.party) put(v, S_alarm, x - 2, y - 11, 0xffffff, 0.8f); break; case U_RABBIT: land(); mid(S_rabbit, x, y + 4 - (mv ? fabsf(sinf(a.prog * 3.14f)) * 3 : 0), 0, fl, f); break;
			case U_FISH: mid(S_fish, x, y + 4 + sinf(t * 2 + u), 0, a.food > w.P.fish_starve_s * 0.7f ? 0.6f : 0.95f, f); break;
			case U_CRAB: mid(S_crab0 + std::min(4, (int)(a.age / 160)), x + (mv ? st : 0), y + 4, 0, fl, f); if (C.flag) { dot(x - 2, y - 2, 0xff3b3b, 1); dot(x + 1, y - 2, 0xff3b3b, 1); } if (a.carry) dot(x, y - 5, 0xff9ac0, 2); break;
			case U_HULK: put(v, S_shadow, x - 14, y + 2, 0xffffff, 1, false, false, 3.5f); mid(S_hulk, x, y + 8 - (mv ? st : 0), 0, fl, f); break;
			case U_DREAMER: dreamer(w, a, x, y); break;
			case U_HOLDER: { float hv = 3 + sinf(t * 3 + u) * 1.2f; put(v, S_shadow, x - 4, y + 2); if (a.act == 1 && a.spd > 5) { float cx = C.x * 8 + 4, cy = C.y * 8 + 4; float rx = x - cx, ry = y - cy, l = std::max(1.f, hypotf(rx, ry)); float bx = ry / l * a.spin, by = -rx / l * a.spin; int n = std::min(12, (int)(a.spd * 0.8f)); for (int j = 2; j < n; j++) dot(x + bx * j * 2.5f, y - hv + by * j * 2.5f, j < n / 3 ? 0xe8e6ff : c, 1, 1 - (float)j / n); }
				mid(st ? S_holder1 : S_holder0, x, y + 4 - hv, c, fl, a.spin < 0); if (a.act == 2 && a.wait > 0) put(v, S_spark, x - 4, y + 1, 0xffffff, 0.8f); if (a.val > 6) dot(x, y - 6 - hv, 0xffe03a, 2); break; }
			case U_TENDER: land(); mid(mv && st ? S_tender1 : S_tender0, x, y + 4 - hop, c, fl, f); if (a.act == A_PLANT) dot(x + (f ? -4 : 4), y - 1, 0xffe9a0, 2); if (a.top > a.age + 11) for (int n = 0; n < 5; n++) put(v, S_smoke, x + cosf(n * 1.3f + t) * 12 - 2, y + sinf(n * 1.3f + t) * 9 - 2, 0xff8a1f, 0.6f, false, true); break;
			case U_CAP: put(v, S_shadow, x - 8, y + 3, 0xffffff, 1, false, false, 2); mid(S_oldcap, x, y + 6 - hop, c, fl, f); break; default: return;
		}
		if (a.sleep) put(v, S_zzz, x + 2, y - 12 - fmodf(t * 3 + u, 4.f)); if (a.k != U_DREAMER && a.hp < a.mhp) bar(x, y - (a.k == U_HULK || a.k == U_CAP ? 14.f : 8.f), a.k == U_HULK ? 20.f : 7.f, (float)a.hp / a.mhp);
	}
	void bubbles(World &w, int x0, int y0, int x1, int y1) {   // noise in the deep, made visible: this is what wakes a Dreamer
		for (int cy = y0 / 8; cy <= y1 / 8; cy++) for (int cx = x0 / 8; cx <= x1 / 8; cx++) { if (cx >= w.NW || cy >= w.NH) continue; float n = w.noise[cy * w.NW + cx]; if (n < 2) continue; int m = std::min(9, (int)(n * 0.45f)); for (int j = 0; j < m; j++) { u32 s = (u32)(cy * 977 + cx * 131 + j * 17); float f = fmodf(t * 0.25f + h1(s), 1.f); u32 ep = (u32)(t * 0.25f + h1(s)); int tx = cx * 8 + (int)(h1(s + ep * 7) * 8), ty = cy * 8 + (int)(h1(s + ep * 13 + 5) * 8); if (!w.in(tx, ty) || w.depth[w.id(tx, ty)] < 1.6f) continue; put(v, f > 0.5f ? S_bubble : S_bubs, tx * 8 + sinf(t * 3 + s) * 2, ty * 8 - f * 10, 0xffffff, 0.9f - f * 0.6f); } }
	}
	void waves(World &w) {                    // the Alignment's shock, an island's rising
		for (int i = (int)w.events.size() - 1; i >= 0 && w.now - w.events[i].t < 5; i--) { const Event &e = w.events[i]; bool al = e.text.find("aligns") != std::string::npos, is = e.text.find("rises as an island") != std::string::npos; if (!al && !is) continue; float f = (w.now - e.t) / 5, R = f * (al ? 200 : 110); u32 c = al ? 0xffffff : 0x9b5cff; for (int n = 0; n < 220; n++) { float a = n * 6.2832f / 220; dot(e.x * 8 + cosf(a) * R, e.y * 8 + sinf(a) * R, c, 3, 1 - f); } light(e.x * 8, e.y * 8, 60 + R, c, 1 - f); }
	}
	void build(World &w, int x0, int y0, int x1, int y1, float time, float frac) {
		t = time; k = frac; v.clear(); glow.clear(); int m = 6; x0 = std::max(0, x0 - m); y0 = std::max(0, y0 - m); x1 = std::min(w.W - 1, x1 + m); y1 = std::min(w.H - 1, y1 + m);
		threads(w, x0, y0, x1, y1); std::vector<int> orbs; for (size_t c = 1; c < w.cs.size(); c++) if (w.cs[c].alive && w.cs[c].kind == C_ORB) orbs.push_back((int)c);
		std::vector<int> big; for (int y = y0; y <= y1; y++) { for (int x = x0; x <= x1; x++) { int i = w.id(x, y); if (w.thing[i] || w.item[i]) things(w, i); } for (int x = x0; x <= x1; x++) for (int u = w.uhead[w.id(x, y)]; u >= 0; u = w.us[u].nxt) if (w.us[u].k == U_DREAMER) big.push_back(u); else unit(w, u); for (int c : orbs) if (w.cs[c].y == y && w.cs[c].x >= x0 && w.cs[c].x <= x1) orb(w, w.cs[c]); }
		for (int u : big) unit(w, u); bubbles(w, x0, y0, x1, y1); waves(w);
	}
};
