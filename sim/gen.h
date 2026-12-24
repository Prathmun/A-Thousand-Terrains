// Map generation: deserts and seas are placed as noise-bent blobs, then water is laid by
// the milestone 5 wave function collapse (same pieces, same hand-tuned weights), then
// moisture and roots as in milestone 4.
#pragma once
#include <cstdint>
#include <cmath>
#include <vector>
#include <string>
#include <map>
#include <algorithm>
#include <cstring>
#include <array>
#include <intrin.h>
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64; typedef int16_t i16; typedef int32_t i32;

struct Rng {
	u64 s = 1;
	void seed(u64 v) { s = v * 0x9E3779B97F4A7C15ull + 0xD1B54A32D192ED03ull; if (!s) s = 1; for (int i = 0; i < 4; i++) next(); }
	u64 next() { s ^= s >> 12; s ^= s << 25; s ^= s >> 27; return s * 2685821657736338717ull; }
	float f() { return (next() >> 40) * (1.0f / 16777216.0f); }
	int i(int n) { return n <= 0 ? 0 : (int)((next() >> 33) % (u64)n); }
	float r(float a, float b) { return a + (b - a) * f(); }
	bool p(float c) { return f() < c; }
};

// Smooth value noise in [-1, 1].
struct Noise {
	u32 sd;
	explicit Noise(u32 s) : sd(s) {}
	float h(int x, int y) const { u32 n = (u32)x * 374761393u + (u32)y * 668265263u + sd * 2246822519u; n = (n ^ (n >> 13)) * 1274126177u; n ^= n >> 16; return (n & 0xFFFFFF) / 8388607.5f - 1.0f; }
	float at(float x, float y) const {
		int xi = (int)floorf(x), yi = (int)floorf(y); float fx = x - xi, fy = y - yi;
		fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
		float a = h(xi, yi), b = h(xi + 1, yi), c = h(xi, yi + 1), d = h(xi + 1, yi + 1);
		return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy;
	}
	float fbm(float x, float y) const { return at(x, y) * 0.6f + at(x * 2.3f + 17, y * 2.3f + 5) * 0.28f + at(x * 5.1f + 3, y * 5.1f + 41) * 0.12f; }
};

// Exact squared distance transform (Felzenszwalb & Huttenlocher), as in terrain_generator.gd.
struct Edt {
	std::vector<float> f, d, z; std::vector<int> v;
	void line(int n) {
		int k = 0; v[0] = 0; z[0] = -1e20f; z[1] = 1e20f;
		for (int q = 1; q < n; q++) {
			float s;
			for (;;) { int p = v[k]; s = ((f[q] + (float)q * q) - (f[p] + (float)p * p)) / (2.0f * (q - p)); if (s <= z[k] && k > 0) k--; else break; }
			k++; v[k] = q; z[k] = s; z[k + 1] = 1e20f;
		}
		k = 0;
		for (int q = 0; q < n; q++) { while (z[k + 1] < q) k++; d[q] = (float)(q - v[k]) * (q - v[k]) + f[v[k]]; }
	}
	// in: 0 at sources, 1e9 elsewhere. out: squared distance.
	void run(std::vector<float> &g, int W, int H) {
		int m = std::max(W, H) + 2; f.resize(m); d.resize(m); z.resize(m + 1); v.resize(m);
		for (int x = 0; x < W; x++) { for (int y = 0; y < H; y++) f[y] = g[y * W + x]; line(H); for (int y = 0; y < H; y++) g[y * W + x] = d[y]; }
		for (int y = 0; y < H; y++) { for (int x = 0; x < W; x++) f[x] = g[y * W + x]; line(W); for (int x = 0; x < W; x++) g[y * W + x] = d[x]; }
	}
};

struct Pieces {
	struct Shape { const char *name; bool water; float w; std::vector<std::pair<int,int>> t; std::vector<std::array<int,3>> open; };
	std::vector<int> water; std::vector<float> weight; std::vector<std::array<int,4>> edge; int count = 0, landCell = -1, openCell = -1;
	std::vector<u64> compat[4]; u64 full = 0;
	Pieces() {
		enum { N, E, S, W };
		std::vector<Shape> sh = {
			{"land", false, 400, {{0,0}}, {}},
			{"open water", true, 1, {{0,0}}, {{0,0,N},{0,0,E},{0,0,S},{0,0,W}}},
			{"river 1 straight", true, 1, {{0,0}}, {{0,0,N},{0,0,S}}},
			{"river 1 bend", true, 0.5f, {{0,0}}, {{0,0,N},{0,0,E}}},
			{"river 1 fork", true, 0.2f, {{0,0}}, {{0,0,N},{0,0,E},{0,0,S}}},
			{"river 1 end", true, 0.3f, {{0,0}}, {{0,0,N}}},
			{"river 2 straight", true, 3, {{0,0},{1,0}}, {{0,0,N},{1,0,N},{0,0,S},{1,0,S}}},
			{"river 2 bend", true, 2, {{0,0},{1,0},{0,1},{1,1}}, {{0,0,N},{1,0,N},{1,0,E},{1,1,E}}},
			{"river 2 fork", true, 0.3f, {{0,0},{1,0},{0,1},{1,1}}, {{0,0,N},{1,0,N},{1,0,E},{1,1,E},{0,0,W},{0,1,W}}},
			{"river 2 end", true, 0.3f, {{0,0},{1,0}}, {{0,0,N},{1,0,N}}},
		};
		static const int DX[4] = {0,1,0,-1}, DY[4] = {-1,0,1,0};
		std::map<std::string,int> seen; int join = 2;
		for (auto &s : sh) for (int r = 0; r < 4; r++) {
			auto rot = [&](int x, int y) { for (int k = 0; k < r; k++) { int nx = -y, ny = x; x = nx; y = ny; } return std::make_pair(x, y); };
			std::vector<std::pair<int,int>> t; int mx = 99, my = 99;
			for (auto &p : s.t) { auto q = rot(p.first, p.second); t.push_back(q); mx = std::min(mx, q.first); my = std::min(my, q.second); }
			for (auto &p : t) { p.first -= mx; p.second -= my; }
			std::vector<std::array<int,3>> o;
			for (auto &p : s.open) { auto q = rot(p[0], p[1]); o.push_back({q.first - mx, q.second - my, (p[2] + r) % 4}); }
			auto ts = t; std::sort(ts.begin(), ts.end()); auto os = o; std::sort(os.begin(), os.end());
			std::string key; for (auto &p : ts) key += std::to_string(p.first) + "," + std::to_string(p.second) + ";"; key += "|";
			for (auto &p : os) key += std::to_string(p[0]) + "," + std::to_string(p[1]) + "," + std::to_string(p[2]) + ";";
			if (seen.count(key)) continue; seen[key] = 1;
			std::map<std::pair<std::pair<int,int>,std::pair<int,int>>,int> joins;
			for (auto &p : t) {
				std::array<int,4> e = {0,0,0,0};
				for (int d = 0; d < 4; d++) {
					std::pair<int,int> nb(p.first + DX[d], p.second + DY[d]);
					if (std::find(t.begin(), t.end(), nb) != t.end()) { auto k = p < nb ? std::make_pair(p, nb) : std::make_pair(nb, p); if (!joins.count(k)) joins[k] = join++; e[d] = joins[k]; }
					else for (auto &q : o) if (q[0] == p.first && q[1] == p.second && q[2] == d) e[d] = 1;
				}
				if (!strcmp(s.name, "land")) landCell = count; if (!strcmp(s.name, "open water")) openCell = count;
				water.push_back(s.water); weight.push_back(s.w / t.size()); edge.push_back(e); count++;
			}
		}
		full = (count >= 64) ? ~0ull : ((1ull << count) - 1);
		for (int d = 0; d < 4; d++) for (int c = 0; c < count; c++) { u64 m = 0; for (int q = 0; q < count; q++) if (edge[c][d] == edge[q][(d + 2) % 4]) m |= 1ull << q; compat[d].push_back(m); }
	}
};

struct GenOut { std::vector<u8> water, desert; int tries = 0; };

inline bool collapse(const Pieces &P, Rng &rng, int W, int H, const std::vector<u8> &sea, const std::vector<float> &landMul, std::vector<u8> &out) {
	static const int DX[4] = {0,1,0,-1}, DY[4] = {-1,0,1,0};
	int n = W * H; std::vector<u64> dom(n, P.full); std::vector<int> pos(n, -1); std::vector<std::vector<int>> bucket(P.count + 1);
	std::vector<int> stack; auto pop = [](u64 m) { return (int)__popcnt64(m); };
	std::vector<int> opt(n, 0);
	auto setd = [&](int i, u64 m) {
		if (pos[i] >= 0) { auto &b = bucket[opt[i]]; int l = b.back(); b[pos[i]] = l; pos[l] = pos[i]; b.pop_back(); pos[i] = -1; }
		dom[i] = m; opt[i] = pop(m); if (opt[i] >= 2) { pos[i] = (int)bucket[opt[i]].size(); bucket[opt[i]].push_back(i); }
	};
	auto propagate = [&]() -> bool {
		while (!stack.empty()) {
			int i = stack.back(); stack.pop_back(); int x = i % W, y = i / W;
			for (int d = 0; d < 4; d++) {
				int nx = x + DX[d], ny = y + DY[d]; if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue; int j = ny * W + nx;
				u64 a = 0; for (u64 t = dom[i]; t; t &= t - 1) { unsigned long c; _BitScanForward64(&c, t); a |= P.compat[d][c]; }
				u64 m = dom[j] & a; if (m == dom[j]) continue; if (!m) return false; setd(j, m); stack.push_back(j);
			}
		}
		return true;
	};
	for (int i = 0; i < n; i++) {
		int x = i % W, y = i / W; u64 m = P.full;
		for (int d = 0; d < 4; d++) { int nx = x + DX[d], ny = y + DY[d]; if (nx < 0 || ny < 0 || nx >= W || ny >= H) for (int c = 0; c < P.count; c++) if (P.edge[c][d] >= 2) m &= ~(1ull << c); }
		if (sea[i]) m = 1ull << P.openCell;
		setd(i, m);
		if (m != P.full) stack.push_back(i);
	}
	if (!propagate()) return false;
	for (;;) {
		int s = 2; while (s <= P.count && bucket[s].empty()) s++; if (s > P.count) break;
		int i = bucket[s][rng.i((int)bucket[s].size())];
		float tot = 0; for (int c = 0; c < P.count; c++) if (dom[i] >> c & 1) tot += P.weight[c] * (c == P.landCell ? landMul[i] : 1);
		float r = rng.f() * tot; int pick = -1;
		for (int c = 0; c < P.count; c++) if (dom[i] >> c & 1) { pick = c; r -= P.weight[c] * (c == P.landCell ? landMul[i] : 1); if (r < 0) break; }
		setd(i, 1ull << pick); stack.push_back(i); if (!propagate()) return false;
	}
	out.assign(n, 0); for (int i = 0; i < n; i++) for (int c = 0; c < P.count; c++) if (dom[i] >> c & 1) out[i] = (u8)P.water[c];
	return true;
}

inline GenOut generate(u64 seed, int W, int H) {
	static const Pieces P; GenOut g; int n = W * H;
	for (int attempt = 0; attempt < 60; attempt++) {
		g.tries = attempt + 1; Rng rng; rng.seed(seed * 7919 + attempt);
		Noise bend((u32)(seed * 31 + 7 + attempt)), wet((u32)(seed * 57 + 3 + attempt));
		std::vector<u8> sea(n, 0); g.desert.assign(n, 0); std::vector<float> land(n, 1);
		// Region centres kept apart, so each terrain has its own neighbourhoods.
		struct B { float x, y, r; int kind; }; std::vector<B> bs; float k = W / 192.0f;
		int nd = 2 + rng.i(2), ns = 2 + rng.i(2);
		for (int j = 0; j < nd + ns; j++) for (int t = 0; t < 80; t++) {
			B b; b.kind = j < nd ? 0 : 1; b.r = (b.kind ? rng.r(13, 22) : rng.r(22, 33)) * k; b.x = rng.r(b.r * 0.6f, W - b.r * 0.6f); b.y = rng.r(b.r * 0.6f, H - b.r * 0.6f);
			bool ok = true; for (auto &o : bs) if (hypotf(o.x - b.x, o.y - b.y) < (o.r + b.r) * (o.kind == b.kind ? 1.5f : 1.05f)) ok = false;
			if (ok) { bs.push_back(b); break; }
		}
		for (int i = 0; i < n; i++) {
			float x = (float)(i % W), y = (float)(i / W), w = bend.fbm(x / 22, y / 22) * 13, w2 = bend.fbm(x / 9 + 50, y / 9) * 4;
			for (auto &b : bs) { float d = hypotf(x - b.x, y - b.y) + w + w2; if (d < b.r) (b.kind ? sea[i] : g.desert[i]) = 1; }
			land[i] = expf(wet.fbm(x / 40, y / 40) * 1.6f);
		}
		if (!collapse(P, rng, W, H, sea, land, g.water)) continue;
		int c = 0; for (u8 v : g.water) c += v; float share = (float)c / n;
		if (share > 0.14f && share < 0.42f) return g;
	}
	if (g.water.empty()) g.water.assign(n, 0);
	return g;
}
