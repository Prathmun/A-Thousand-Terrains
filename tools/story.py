"""What the big peoples got up to: python tools/story.py lab_out/x  (after lab_run.py)
Wakings per hour, Vessel share by quarter, folds closed and broken, letters lit by colour, whole Words."""
import csv, glob, os, re, sys
D = sys.argv[1]
print("seed  wake/h awake%  vessel% by quarter   reefs10+ t3 t4 folds broke wars  words  lit tiles, average (r g y b m c w)   kith/orc/orb share")
for f in sorted(glob.glob(D + "/s*.csv"), key=lambda p: int(re.findall(r"s(\d+)\.csv", p)[0])):
    if not re.search(r"s\d+\.csv$", f): continue
    R = [{k: float(v) for k, v in r.items()} for r in csv.DictReader(open(f))]; T = open(f[:-3] + "txt", encoding="latin1").read(); n = 36864; h = R[-1]["min"] / 60; q = len(R) // 4
    C = [r for r in csv.DictReader(open(f[:-3] + "tsv", encoding="latin1"), delimiter="\t", quoting=csv.QUOTE_NONE)]; V = [c for c in C if c["kind"] == "3"]
    av = lambda k, a=0, b=None: sum(r[k] for r in R[a:b]) / len(R[a:b])
    print(f"{os.path.basename(f)[1:-4]:>4}  {R[-1]['b_dre']/h:5.1f}  {100*sum(r['dreamer']>0 for r in R)/len(R):4.0f}   " + " ".join(f"{100*av('own_vessel', i*q, (i+1)*q)/n:4.1f}" for i in range(4)) + f"  max {100*max(r['own_vessel'] for r in R)/n:3.0f}  {sum(int(c['area'] or 0) >= 10 or int(c['area'] or 0) >= 10 for c in V):4d} {sum(int(c['tier'])>=3 for c in V):3d} {sum(int(c['tier'])>=4 for c in V):3d}  {T.count('begins to fold'):4d} {T.count('wakes inside'):4d} {T.count('sends half'):4d}  {T.count('whole Word'):4d}   " + " ".join(f"{av(k):4.0f}" for k in ("red", "green", "yellow", "blue", "magenta", "cyan", "white")) + "   " + " ".join(f"{100*av(k)/n:4.1f}" for k in ("own_kith", "own_orc", "own_orb")) + f"  abyss end {100*R[-1]['abyss']/n:3.0f}")
