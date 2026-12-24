"""Run many seeds in the lab at once and check the world against the principles.

  python tools/lab_run.py --seeds 1-12 --minutes 240 [--set name=value ...] [--out dir]
Uses at most --jobs processes (default: 60% of the cores, at low priority).
"""
import argparse, csv, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KINDS = ["orc", "orb", "vessel", "dream", "kith"]

def seeds(s):
    out = []
    for part in s.split(","):
        a, _, b = part.partition("-"); out += range(int(a), int(b or a) + 1)
    return out

def run(seed, a):
    base = os.path.join(a.out, f"s{seed}")
    cmd = [a.lab, "--seed", str(seed), "--minutes", str(a.minutes), "--every", str(a.every), "--events", "--colonies", base + ".tsv"]
    if a.dump: cmd += ["--dump", base + ".map"]
    for s in a.set: cmd += ["--set", s]
    flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
    with open(base + ".csv", "w") as o, open(base + ".txt", "w") as e:
        rc = subprocess.run(cmd, stdout=o, stderr=e, creationflags=flags).returncode
    return seed, rc

def load(path):
    with open(path) as f: return [{k: float(v) for k, v in r.items()} for r in csv.DictReader(f)]

def summary(rows):
    n = sum(rows[0][k] for k in ["own_none"] + ["own_" + k for k in KINDS]); r = {}
    late = rows[len(rows) // 6:]
    for k in KINDS:
        own = [x["own_" + k] / n for x in rows]; r[k] = (min(own[len(own)//6:]), sum(own) / len(own), max(own))
    r["lead"] = sum(1 for a, b in zip(late, late[1:]) if max(KINDS, key=lambda k: a["own_" + k]) != max(KINDS, key=lambda k: b["own_" + k]))
    span = (late[-1]["min"] - late[0]["min"]) / 60 or 1
    r["change"] = (late[-1]["changes"] - late[0]["changes"]) / span / n
    r["spill"] = (late[-1]["spill"] - late[0]["spill"]) / max(1, late[-1]["changes"] - late[0]["changes"])
    r["land"] = [rows[-1][k] / n for k in ["abyss", "deep", "shallow", "sand", "smooth", "meadow", "forest"]]
    r["births"] = [int(rows[-1][k]) for k in ["b_orc", "b_orb", "b_ves", "b_dre", "b_kith"]]
    return r

if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("--seeds", default="1-10"); p.add_argument("--minutes", type=int, default=240); p.add_argument("--every", type=int, default=60)
    p.add_argument("--set", action="append", default=[]); p.add_argument("--out", default=os.path.join(ROOT, "lab_out")); p.add_argument("--jobs", type=int, default=max(1, int(os.cpu_count() * 0.6))); p.add_argument("--lab", default=os.path.join(ROOT, "bin", "lab.exe")); p.add_argument("--dump", action="store_true")
    a = p.parse_args(); os.makedirs(a.out, exist_ok=True); t = time.time(); S = seeds(a.seeds)
    with ThreadPoolExecutor(a.jobs) as ex: res = list(ex.map(lambda s: run(s, a), S))
    bad = [s for s, rc in res if rc]
    print("share of the map held, as low-mean-high % (after the first sixth); land mix at the end")
    print("seed   orc          orb          vessel       dream        kith         lead chg/h spill  aby dee sha san smo mea for  births(orc orb ves dre kith)")
    for s in S:
        r = summary(load(os.path.join(a.out, f"s{s}.csv")))
        print(f"{s:4d}  " + " ".join("%3.0f-%3.0f-%3.0f " % tuple(100 * v for v in r[k]) for k in KINDS) + f" {r['lead']:3d}  {r['change']:.2f}  {r['spill']:.2f}  " + " ".join("%3.0f" % (100 * v) for v in r["land"]) + "  " + str(r["births"]))
    import collections, statistics as st
    print("lives   n   median-min  90%  longest  tier2 tier3  medianpeak  paths  endings")
    for ki, k in enumerate(KINDS, 1):
        rows = [r for s in S for r in csv.DictReader(open(os.path.join(a.out, f"s{s}.tsv")), delimiter="\t", quoting=csv.QUOTE_NONE) if r["kind"] == str(ki)]
        if not rows: print(k, "none"); continue
        L = sorted((float(r["died"]) - float(r["born"])) / 60 for r in rows); T = [int(r["tier"]) for r in rows]
        ends = collections.Counter(" ".join(r["end"].split()[:3]) for r in rows if r["alive"] == "0").most_common(4)
        print(f"{k:7s}{len(rows):4d}  {st.median(L):6.1f} {L[int(len(L)*.9)]:6.1f} {L[-1]:6.1f}   {sum(x>=2 for x in T):4d} {sum(x>=3 for x in T):4d}   {st.median(int(r['area']) for r in rows):6.0f}   {[sum(r['path']==str(p) for r in rows) for p in (1,2,3)]}  {ends}")
    sp = [open(os.path.join(a.out, f"s{s}.txt")).read().rsplit("= ", 1)[-1].split(",")[0] for s in S]
    print("speeds", " ".join(sp), "| failed", bad, "| %.0fs" % (time.time() - t))
