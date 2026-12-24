// The headless lab: runs one seed as fast as it will go and prints a row per minute.
//   lab --seed 3 --minutes 240 [--size 192] [--every 60] [--set name=value] [--file tuning.txt] [--events] [--check]
#include "world.h"
#include <cstdio>
#include <chrono>
#include <fstream>
bool setParam(Params &P, const std::string &n, float v) {
#define X(a, b, c) if (n == #a) { P.a = v; return true; }
	PARAMS(X)
#undef X
	return false;
}
int main(int argc, char **argv) {
	static World w; u64 seed = 1; int minutes = 60, size = 192, every = 60; bool events = false, check = false; std::string dump, cfile; struct Shock { std::string what; int x, y; float r; int min; }; std::vector<Shock> shocks;   // --shock water,96,96,60@180
	for (int i = 1; i < argc; i++) { std::string a = argv[i]; auto nx = [&]() { return std::string(i + 1 < argc ? argv[++i] : ""); };
		if (a == "--seed") seed = std::stoull(nx()); else if (a == "--minutes") minutes = std::stoi(nx()); else if (a == "--size") size = std::stoi(nx()); else if (a == "--every") every = std::stoi(nx()); else if (a == "--events") events = true; else if (a == "--check") check = true; else if (a == "--dump") dump = nx(); else if (a == "--colonies") cfile = nx();
		else if (a == "--shock") { Shock k; char w_[32] = {}; std::string v = nx(); if (sscanf(v.c_str(), "%31[^,],%d,%d,%f@%d", w_, &k.x, &k.y, &k.r, &k.min) != 5) { fprintf(stderr, "bad shock\n"); return 1; } k.what = w_; shocks.push_back(k); }
		else if (a == "--params") {
#define X(n, v, d) printf("%s\t%g\t%s\n", #n, (double)(v), d);
			PARAMS(X)
#undef X
			return 0; }
		else if (a == "--set") { std::string s = nx(); size_t e = s.find('='); if (!setParam(w.P, s.substr(0, e), std::stof(s.substr(e + 1)))) { fprintf(stderr, "unknown %s\n", s.c_str()); return 1; } }
		else if (a == "--file") { std::ifstream f(nx()); std::string l; while (std::getline(f, l)) { l = l.substr(0, l.find('#')); size_t e = l.find('='); if (e == std::string::npos) continue; std::string n = l.substr(0, e); n.erase(std::remove(n.begin(), n.end(), ' '), n.end()); if (!setParam(w.P, n, std::stof(l.substr(e + 1)))) { fprintf(stderr, "unknown %s\n", n.c_str()); return 1; } } } }
	auto t0 = std::chrono::steady_clock::now(); w.reset(seed, size, size); auto t1 = std::chrono::steady_clock::now();
	if (check) {                             // same seed, same world; and a loaded save carries on identically
		for (int k = 0; k < minutes * 600; k++) w.step1(); Ar o; std::vector<u8> b; o.out = &b; w.io(o); static World v; Params p = w.P; Ar r; r.in = b.data(); r.size = b.size(); v.P = p; v.io(r); if (r.bad) { printf("LOAD FAILED\n"); return 1; }
		for (int k = 0; k < 6000; k++) { w.step1(); v.step1(); } Ar a1, a2; std::vector<u8> x, y; a1.out = &x; a2.out = &y; w.io(a1); v.io(a2); u64 h1 = 1469598103934665603ull, h2 = h1; for (float f : w.roots) h1 = (h1 ^ *(u32 *)&f) * 1099511628211ull; for (float f : v.roots) h2 = (h2 ^ *(u32 *)&f) * 1099511628211ull;
		printf("save %zu bytes; after 10 more minutes roots hash %llx vs %llx: %s; units %zu vs %zu\n", b.size(), (unsigned long long)h1, (unsigned long long)h2, h1 == h2 ? "SAME" : "DIFFERENT", w.us.size(), v.us.size()); return h1 != h2; }
	printf("min,abyss,deep,shallow,sand,smooth,meadow,forest,own_none,own_orc,own_orb,own_vessel,own_dream,own_kith,orcs,boar,rabbit,fish,crab,hulk,dreamer,holder,tender,cap,clans,orbs,reefs,dreams,webs,changes,spill,b_orc,b_orb,b_ves,b_dre,b_kith,d_orc,d_orb,d_ves,d_dre,d_kith,red,green,yellow,blue,magenta,cyan,white,held\n");
	FILE *df = dump.empty() ? nullptr : fopen(dump.c_str(), "wb");
	for (int m = 0; m <= minutes * 60; m += every) {
		for (Shock &k : shocks) if (k.min * 60 == m) for (int j = 0; j < (k.what == "water" ? 8 : 3); j++) w.god(k.what, k.x, k.y, k.r);
		if (m) for (int k = 0; k < every * 10; k++) w.step1();
		int al[C_KINDS] = {}; for (Colony &c : w.cs) if (c.alive) al[c.kind]++;
		printf("%g", m / 60.0); for (int v : w.landCount) printf(",%d", v); for (int v : w.domCount) printf(",%d", v); int o[] = {U_ORC, U_BOAR, U_RABBIT, U_FISH, U_CRAB, U_HULK, U_DREAMER, U_HOLDER, U_TENDER, U_CAP}; int bound = 0; for (Unit &a : w.us) if (a.k == U_DREAMER && a.party) bound++; for (int k : o) printf(",%u", w.kinds[k] - (k == U_DREAMER ? bound : 0)); for (int k = 1; k < C_KINDS; k++) printf(",%d", al[k]); printf(",%u,%u", w.changes, w.spill); for (int k = 1; k < C_KINDS; k++) printf(",%u", w.births[k]); for (int k = 1; k < C_KINDS; k++) printf(",%u", w.deaths[k]); int hu[8] = {}, held = 0; for (int i = 0; i < w.N; i++) hu[w.hue(i)]++; for (size_t c = 1; c < w.cs.size(); c++) if (w.cs[c].alive && w.cs[c].kind == C_VESSEL && w.cs[c].tier == 4) held++; for (int k = 1; k < 8; k++) printf(",%d", hu[k]); printf(",%d\n", held);
		if (df) { std::vector<u8> px(w.N); for (int i = 0; i < w.N; i++) { int ow = w.owner[i]; px[i] = (u8)(w.landOf(i) | (ow ? w.cs[ow].kind : w.depth[i] >= 4 ? C_DREAM : 0) << 3); } fwrite(px.data(), 1, px.size(), df); }
	}
	auto t2 = std::chrono::steady_clock::now(); if (df) fclose(df);
	if (!cfile.empty()) { FILE *f = fopen(cfile.c_str(), "w"); fprintf(f, "kind\tborn\tdied\talive\ttier\tpath\tpeak\tarea\tkills\tparent\tx\ty\tname\tend\n"); for (size_t k = 1; k < w.cs.size(); k++) { Colony &c = w.cs[k]; fprintf(f, "%d\t%.0f\t%.0f\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\n", c.kind, c.born, c.alive ? w.now : c.died, c.alive, c.toptier, c.path, c.peak, c.ppeak, c.kills, c.parent, c.x, c.y, c.name.c_str(), c.end.c_str()); } fclose(f); }
	if (events) for (Event &e : w.events) if (!(e.kind & 0x80)) fprintf(stderr, "%3d:%02d (%d,%d) %s\n", (int)e.t / 60, (int)e.t % 60, e.x, e.y, e.text.c_str());
	fprintf(stderr, "seed %llu: generated in %.2fs, %d min in %.1fs = %.0fx, units %zu colonies %zu\n", (unsigned long long)seed, std::chrono::duration<double>(t1 - t0).count(), minutes, std::chrono::duration<double>(t2 - t1).count(), minutes * 60 / std::chrono::duration<double>(t2 - t1).count(), w.us.size(), w.cs.size());
}
