"""The four checks from the game principles, run on kept lab output.
  python tools/principles.py lab_out/long3
Thresholds are mine; each line prints the numbers so you can disagree."""
import csv, glob, os, re, sys, itertools
import numpy as np
K = ["orc", "orb", "vessel", "dream", "kith"]; D = sys.argv[1]; S = sorted(int(re.findall(r"s(\d+)\.csv$", f)[0]) for f in glob.glob(os.path.join(D, "s*.csv")))
R = {s: [{k: float(v) for k, v in r.items()} for r in csv.DictReader(open(f"{D}/s{s}.csv"))] for s in S}
C = {s: list(csv.DictReader(open(f"{D}/s{s}.tsv", encoding="latin1"), delimiter="\t", quoting=csv.QUOTE_NONE)) for s in S}
own = {s: np.array([[r["own_" + k] for k in K] for r in R[s]]) / (192 * 192) for s in S}; land = {s: np.array([[r[k] for k in ("abyss", "deep", "shallow", "sand", "smooth", "meadow", "forest")] for r in R[s]]) / 36864 for s in S}
ok = lambda b: "PASS" if b else "FAIL"; hrs = R[S[0]][-1]["min"] / 60; print(f"{len(S)} worlds, {hrs:.0f} hours each\n\n1. Factions rise and fall")
for i, k in enumerate(K):
    big = [c for s in S for c in C[s] if int(c["kind"]) == i + 1 and int(c["tier"]) >= 2]; dead = [c for c in big if c["alive"] == "0"]; swing = []; present = 0
    for s in S:
        o = own[s][len(own[s]) // 8:, i]; present += o.max() > .02
        if o.max() > .02: swing.append((o.max() - o.min()) / o.max()); 
    falls = again = 0
    for s in S:                            # full swings: up past 60% of its best, down below 30% of it
        o = own[s][:, i]; up = False
        for v in o:
            if v > .6 * o.max(): up = True
            elif up and v < .3 * o.max(): falls += 1; up = False
        low = False; lim = o.max()
        for v in np.convolve(o, np.ones(20) / 20, 'valid'):   # and big again: back over half its best after sinking under 30% of it
            if v > .5 * lim:
                if low == 'sunk': again += 1
                low = 'been'
            elif low == 'been' and v < .3 * lim: low = 'sunk'
    gone = back = 0                        # wiped off the whole map for 10 minutes or more; and later holding ground again
    for s in S:
        n = 0; c = own[s][30:, i]
        for v in c:
            if v < 1e-4: n += 1
            else: back += n >= 10; gone += n >= 10; n = 0
        gone += n >= 10
    print(f"   {ok(len(dead) > .7 * len(big) and np.median(swing) > .5)}  {k:7s} matters in {present}/{len(S)} worlds; {len(big)} grew up, {len(dead)} of those fell; share swings by {100*np.median(swing):.0f}% of its peak; {falls} full collapses, {again} times big again after one; wiped out {gone} times, came back {back}")
print("\n2. Spillover between regions"); sp = [R[s][-1]["spill"] / R[s][-1]["changes"] for s in S]; print(f"   {ok(min(sp) > .05)}  {100*np.mean(sp):.0f}% of ground changes (worst world {100*min(sp):.0f}%) were made more than 24 tiles from the home of whoever made them")
kids = sum(1 for s in S for c in C[s] if int(c["parent"]) and int(c["tier"]) >= 2); print(f"   {ok(kids > len(S))}  {kids} grown peoples were born out of another people somewhere else")
print("\n3. The map never settles")
q = {s: [(R[s][min(len(R[s]) - 1, (j + 1) * len(R[s]) // 4)]["changes"] - R[s][j * len(R[s]) // 4]["changes"]) / 36864 / (hrs / 4) for j in range(4)] for s in S}; m = np.array(list(q.values()))
print(f"   {ok((m[:, 3] > .35 * m[:, 1]).all())}  ground changes per tile per hour, by quarter: " + " ".join(f"{v:.2f}" for v in m.mean(0)) + f"; quietest last quarter {m[:, 3].min():.2f}")
top = [max(l[-1]) for l in land.values()]; print(f"   {ok(max(top) < .8)}  most of the map any one ground holds at the end: {100*max(top):.0f}% (average {100*np.mean(top):.0f}%)")
ab = [l[-60:, 0].mean() for l in land.values()]; print(f"   {ok(max(ab) < .7)}  abyss in the last hour: average {100*np.mean(ab):.0f}%, worst {100*max(ab):.0f}%")
print("\n4. Different seeds unfold differently"); lead = {s: "".join("oRVK"[int(np.argmax(np.delete(w, 3)))] for w in own[s][30::60]) for s in S}
for s in S: print(f"      seed {s:2d} led, hour by hour: {lead[s]}")
d = [np.linalg.norm(np.sqrt(own[a][-60:].mean(0)) - np.sqrt(own[b][-60:].mean(0))) for a, b in itertools.combinations(S, 2)]; w = [np.linalg.norm(np.sqrt(own[s][-60:].mean(0)) - np.sqrt(own[s][-120:-60].mean(0))) for s in S]
print("      (o orcs, R orbholders, V Vessels, K Kith; Dreamers left out because the abyss is always theirs)"); print(f"   {ok(np.mean(d) > 1.5 * np.mean(w))}  worlds differ from each other by {np.mean(d):.2f}, from themselves an hour earlier by {np.mean(w):.2f}; {len(set(lead.values()))} of {len(S)} histories are unique")
for i, k in enumerate(K):
    n = np.array([[sum(1 for c in C[s] if int(c["kind"]) == i + 1 and c["path"] == str(p) and int(c["tier"]) >= 2) for p in (1, 2, 3)] for s in S]); print(f"      {k:7s} paths taken over all worlds: {n.sum(0)}; favourite path differs between worlds: {len(set(n.argmax(1).tolist())) > 1}")
