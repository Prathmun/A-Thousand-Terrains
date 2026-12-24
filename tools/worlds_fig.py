"""Who held each world, hour by hour, as small multiples.  python tools/worlds_fig.py lab_out/day3 out.png"""
import csv, glob, re, sys
import numpy as np, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
bg, ink, dim, grid = "#0d0b1a", "#e8e6ff", "#8a8fc4", "#2e2a5c"; K = [("dream", "Dreamers", "#3a7bd5"), ("kith", "Kith", "#d9741a"), ("orb", "Orbholders", "#8f5cf0"), ("orc", "Orcs", "#22a34e"), ("vessel", "Vessels", "#d6246f")]
F = sorted(glob.glob(sys.argv[1] + "/s*.csv"), key=lambda f: int(re.findall(r"s(\d+)\.csv", f)[0])); n = len(F); c = 4; r = -(-n // c); plt.rcParams.update({"font.family": "Segoe UI", "text.color": ink})
fig, ax = plt.subplots(r, c, figsize=(14, 2.5 * r + 1.1), dpi=110, facecolor=bg, sharex=True, sharey=True, squeeze=False)
for a in ax.flat: a.set_visible(False)
for a, f in zip(ax.flat, F):
    R = list(csv.DictReader(open(f))); t = np.array([float(x["min"]) for x in R]) / 60; Y = [np.array([float(x["own_" + k]) for x in R]) / 368.64 for k, _, _ in K]
    a.set_visible(True); a.set_facecolor(bg); a.stackplot(t, Y, colors=[q[2] for q in K], edgecolor=bg, linewidth=.25); a.set_title("Seed " + re.findall(r"s(\d+)\.csv", f)[0], loc="left", fontsize=10); a.set_ylim(0, 100); a.set_xlim(0, t[-1]); a.set_yticks([0, 50, 100], ["0", "50%", "100%"]); a.tick_params(colors=dim, labelsize=8); a.set_axisbelow(True)
    for s in a.spines.values(): s.set_visible(False)
for a in ax[-1]: a.set_xlabel("hours", color=dim, fontsize=9)
fig.suptitle(sys.argv[3] if len(sys.argv) > 3 else "Who holds the ground, world by world", x=.012, y=.985, ha="left", fontsize=16); fig.legend([plt.Rectangle((0, 0), 1, 1, color=q[2]) for q in K[::-1]], [q[1] for q in K[::-1]], loc="upper right", ncol=5, frameon=False, labelcolor=ink, fontsize=10)
fig.tight_layout(rect=(0, 0, 1, .95)); fig.savefig(sys.argv[2], facecolor=bg)
