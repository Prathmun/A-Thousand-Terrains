"""Map the attractors of the world, from the maps that `lab_run.py --dump` keeps.

  python tools/attractors.py lab_out/long2 [--size 192] [--png docs/attractors.png]
Two scales. LOCAL: the map cut into 24x24-tile neighbourhoods, each summarised every 5 minutes by
its mix of land and holders. WORLD: the whole map every 5 minutes. Both are sorted into states by
k-means, then read as a journey between states:
  stay     share of 5-minute steps that stay put        life   median minutes per visit
  leaves   share of finished-or-long visits that end    depth  distinct states passed through before the first visit
  loops    closed walks (Hill cycles), counted in each direction: a true cycle turns one way more than the other.
"""
import argparse, collections, glob, os, re
import numpy as np
LAND = ["abyss", "deep", "shallow", "sand", "smooth", "meadow", "forest"]; WHO = ["", "orc", "orb", "vessel", "dream", "kith"]
F = 7 + 4                                   # features: land mix, and the share held by orc, orb, vessel, kith

def load(folder, size, step=5, minutes=0):
    out = {}
    for f in sorted(glob.glob(os.path.join(folder, "s*.map")), key=lambda p: int(re.findall(r"s(\d+)\.map", p)[0])):
        m = np.fromfile(f, np.uint8); T = len(m) // (size * size); out[int(re.findall(r"s(\d+)\.map", f)[0])] = m[:T * size * size].reshape(T, size, size)[:minutes or None][::step]
    return out
def feats(m, c):                            # -> time, cells, features
    T, n, _ = m.shape; g = n // c; m = m[:, :g * c, :g * c].reshape(T, g, c, g, c).transpose(0, 1, 3, 2, 4).reshape(T, g * g, c * c); land, who = m & 7, m >> 3
    x = np.stack([(land == k).mean(2) for k in range(7)] + [(who == k).mean(2) for k in (1, 2, 3, 5)], 2); return x.astype(np.float32)
def kmeans(X, k, seed=0, it=60):
    r = np.random.default_rng(seed); C = [X[r.integers(len(X))]]
    for _ in range(k - 1): d = np.min([((X - c) ** 2).sum(1) for c in C], 0); C.append(X[r.choice(len(X), p=d / d.sum())])
    C = np.array(C)
    for _ in range(it):
        L = np.argmin(((X[:, None] - C) ** 2).sum(2) if len(X) < 60000 else np.stack([((X - c) ** 2).sum(1) for c in C], 1), 1); N = np.array([X[L == j].mean(0) if (L == j).any() else C[j] for j in range(k)])
        if np.allclose(N, C): break
        C = N
    return C
def assign(X, C): return np.argmin(np.stack([((X - c) ** 2).sum(-1) for c in C], -1), -1)
def silhouette(X, L, r):
    i = r.choice(len(X), min(1500, len(X)), replace=False); X, L = X[i], L[i]; D = np.sqrt(((X[:, None] - X) ** 2).sum(2)); s = []
    for a in range(len(X)):
        own = L == L[a]; 
        if own.sum() < 2: continue
        w = D[a][own].sum() / (own.sum() - 1); b = min(D[a][L == j].mean() for j in set(L) if j != L[a]); s.append((b - w) / max(w, b))
    return float(np.mean(s))
def name(x):
    land = sorted(range(7), key=lambda k: -x[k]); s = LAND[land[0]] + ("+" + LAND[land[1]] if x[land[1]] > 0.22 else ""); h = 7 + int(np.argmax(x[7:])); 
    return s + (" / " + ["orc", "orb", "vessel", "kith"][h - 7] if x[h] > 0.18 else "")
def study(title, paths, raw, k, r, minutes=5, wall=None):
    n = k; J = np.zeros((n, n)); dwell = collections.defaultdict(list); ended = collections.defaultdict(list); depth = collections.defaultdict(list); loops = collections.Counter(); seen = []
    for p in paths:
        np.add.at(J, (p[:-1], p[1:]), 1); cut = np.flatnonzero(np.diff(p)) + 1; runs = np.split(p, cut); visited = []
        for q, run in enumerate(runs):
            s = int(run[0]); last = q == len(runs) - 1; dwell[s].append(len(run) * minutes); 
            if not last or len(run) * minutes >= 60: ended[s].append(not last)
            if s not in visited: depth[s].append(len(visited)); visited.append(s)
        seen.append(len(visited)); st = []
        for run in runs:                    # loop erasure: each return closes one cycle
            s = int(run[0])
            if s in st: i = st.index(s); c = st[i:]; st = st[:i + 1]; m = c.index(min(c)); loops[tuple(c[m:] + c[:m])] += 1 if len(c) > 2 else 0
            else: st.append(s)
    share = J.sum(1) / J.sum(); names = [name(c) for c in raw]; order = np.argsort(-share)
    print(f"\n== {title}: {n} states, {len(paths)} journeys, median {np.median(seen):.0f} different states each")
    print(f"{'':3s}{'state':32s}{'share':>6s}{'stay':>6s}{'life':>7s}{'p90':>6s}{'leaves':>8s}{'depth':>7s}   goes on to")
    for a in order:
        if not dwell[a]: continue
        nx = J[a].copy(); nx[a] = 0; t = np.argsort(-nx)[:3]; tot = max(1, nx.sum())
        print(f"{a:2d} {names[a]:32s}{100*share[a]:5.1f}%{J[a,a]/max(1,J[a].sum()):6.2f}{np.median(dwell[a]):6.0f}m{np.percentile(dwell[a],90):5.0f}m{100*np.mean(ended[a]) if ended[a] else 0:7.0f}%{np.mean(depth[a]):7.1f}   " + ", ".join(f"{names[b]} {100*nx[b]/tot:.0f}%" for b in t))
    P = J / np.maximum(1, J.sum(1, keepdims=True)); ev = np.sort(np.abs(np.linalg.eigvals(P)))[::-1]; ts = [-minutes / np.log(max(1e-9, min(.99999, e))) for e in ev[1:5]]; print("slowest forgetting times (min):", " ".join(f"{t:.0f}" for t in ts))
    print("cycles that turn one way (times round, times backwards):"); done = 0; big = []
    for c, v in loops.most_common():
        if len(c) < 3 or v < 3: continue
        b = [c[0]] + list(c[1:])[::-1]; back = loops.get(tuple(b), 0)
        z = (v - back) / (v + back) ** .5
        if v > back and z > 2: print(f"  {v:4d} vs {back:3d}   " + " -> ".join(names[s] for s in c)); done += 1; big.append((c, v, back))
        if done >= 10: break
    if not done: print("  none beyond chance")
    return J, names, share, big, [np.mean(depth[q]) if depth[q] else 0 for q in range(n)], [100 * np.mean(ended[q]) if ended[q] else 0 for q in range(n)], [np.median(dwell[q]) if dwell[q] else 0 for q in range(n)]

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("folder"); ap.add_argument("--size", type=int, default=192); ap.add_argument("--png"); ap.add_argument("--minutes", type=int, default=0, help="read only the first so many minutes, to compare runs of different length"); a = ap.parse_args(); r = np.random.default_rng(1)
    M = load(a.folder, a.size, minutes=a.minutes); seeds = list(M); res = {}
    for title, c, ks in (("LOCAL (24x24 tiles)", 24, range(8, 15)), ("WORLD", a.size, range(4, 9))):
        X = {s: feats(M[s], c) for s in seeds}; allx = np.concatenate([x.reshape(-1, F) for x in X.values()]); h = np.sqrt(allx); fit = h[r.choice(len(h), min(len(h), 20000), replace=False)]
        sc = {k: silhouette(fit, assign(fit, C), r) for k in ks for C in [kmeans(fit, k)]}; k = max(sc, key=sc.get); C = kmeans(fit, k); L = assign(h, C); raw = np.array([allx[L == j].mean(0) if (L == j).any() else C[j] ** 2 for j in range(k)])
        print("silhouette by number of states:", {q: round(v, 2) for q, v in sc.items()}); paths = [p for s in seeds for p in assign(np.sqrt(X[s]), C).T]; res[c] = study(title, paths, raw, k, r)
        if c == a.size: print("journeys of whole worlds:"); [print(f"  seed {s:3d}: " + " -> ".join(f"{q}" for q in [int(p[0])] + [int(p[i + 1]) for i in np.flatnonzero(np.diff(p))])[:180]) for s, p in zip(seeds, paths)]
    # how alike are different seeds, and how alike is one world to itself later?
    W = {s: np.sqrt(feats(M[s], a.size)[:, 0]) for s in seeds}; T = min(len(w) for w in W.values()); d = lambda u, v: float(np.sqrt(((u - v) ** 2).sum()))
    apart = np.mean([d(W[s][T // 2:T].mean(0), W[q][T // 2:T].mean(0)) for s in seeds for q in seeds if s < q]); own = np.mean([d(W[s][t], W[s][t + 12]) for s in seeds for t in range(T // 4, T - 12, 6)]); far = np.mean([d(W[s][T // 4], W[s][T - 1]) for s in seeds])
    print(f"\ndistance between different seeds' second halves {apart:.2f}; one world to itself an hour later {own:.2f}; quarter-way to the end {far:.2f}")
    if a.png:                               # the local map as a picture: how common, how sticky, how deep, and where it leads
        import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt; from matplotlib.patches import FancyArrowPatch
        J, names, share, big, depth, left, life = res[24]; bg, ink, dim, grid = "#0d0b1a", "#e8e6ff", "#8a8fc4", "#2e2a5c"; plt.rcParams.update({"font.family": "Segoe UI", "text.color": ink})
        fig, ax = plt.subplots(figsize=(13, 8.2), dpi=110, facecolor=bg); ax.set_facecolor(bg); o = np.argsort(depth); xs = np.zeros(len(o)); xs[o] = np.arange(len(o)); ys = np.zeros(len(o))
        for q, i in enumerate(o): ys[i] = (0, .95, -.95)[q % 3]
        P = J.copy(); np.fill_diagonal(P, 0); tot = P.sum(1, keepdims=True); P = P / np.maximum(1, tot); rad = 14 + 62 * np.sqrt(share)
        for i in range(len(o)):
            for j in range(len(o)):
                if i != j and P[i, j] >= .15: ax.add_patch(FancyArrowPatch((xs[i], ys[i]), (xs[j], ys[j]), connectionstyle="arc3,rad=0.16", arrowstyle="-|>", mutation_scale=13, shrinkA=rad[i] * .62, shrinkB=rad[j] * .62, lw=.8 + 5 * P[i, j], color="#9b5cff", alpha=.35 + .5 * P[i, j], zorder=1))
        ax.scatter(xs, ys, s=(rad * 1.15) ** 2, c="#1f1a3a", edgecolors="#00e5ff", linewidths=1.5, zorder=2)
        for i in range(len(o)): ax.text(xs[i], ys[i], f"{100*share[i]:.0f}%", ha="center", va="center", fontsize=12, weight="bold", zorder=3); ax.annotate(f"{names[i]}\ndepth {depth[i]:.1f}, stays {life[i]:.0f} min\n{left[i]:.0f}% leave", (xs[i], ys[i]), xytext=(0, -rad[i] * .62 - 5), textcoords="offset points", ha="center", va="top", fontsize=9, color=ink, linespacing=1.35, zorder=4, bbox=dict(fc=bg, ec="none", alpha=.75, pad=1))
        ax.set_xlim(-.6, max(xs) + .7); ax.set_ylim(-1.75, 1.5); ax.set_yticks([]); ax.set_xticks([]); ax.set_xlabel("Shallow states on the left, deep ones on the right. Depth: how many other states a neighbourhood passes through before it first gets here", color=dim)
        for k, sp in ax.spines.items(): sp.set_visible(k == "bottom"); sp.set_color(grid)
        ax.set_title("Where a neighbourhood of 24 by 24 tiles goes", loc="left", fontsize=16, pad=26); ax.text(0, 1.015, "Circle: share of all time spent in that state. Arrow: where it goes next, thicker is likelier (15% and up). Height means nothing.", transform=ax.transAxes, color=dim, fontsize=10)
        fig.tight_layout(); fig.savefig(a.png, facecolor=bg)
