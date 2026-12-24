"""Push worlds and see whether they come back.  python tools/shocks.py [lab exe]
Each seed runs once untouched and once per shock (a god's hand at minute 60), on otherwise identical dice."""
import subprocess, sys, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); LAB = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(R, "bin", "lab.exe"); O = os.path.join(R, "lab_out", "shock"); os.makedirs(O, exist_ok=True)
SEEDS = [3, 5, 7, 9]; SH = {"none": None, "pebble": "water,96,96,1@60", "flood": "water,96,96,45@60", "raise": "land,96,96,45@60"}; MIN = 240
def run(j):
    s, n = j; f = f"{O}/{n}{s}.map"
    subprocess.run([LAB, "--seed", str(s), "--minutes", str(MIN), "--dump", f] + (["--shock", SH[n]] if SH[n] else []), stdout=subprocess.DEVNULL, check=True)
with ThreadPoolExecutor(8) as e: list(e.map(run, [(s, n) for n in SH for s in SEEDS]))
M = {(s, n): np.fromfile(f"{O}/{n}{s}.map", np.uint8).reshape(-1, 192, 192) for s in SEEDS for n in SH}
yy, xx = np.mgrid[:192, :192]; near = (yy - 96) ** 2 + (xx - 96) ** 2 < 45 ** 2
def mix(m, w): l = m[w] & 7; return np.sqrt(np.bincount(l, minlength=7) / len(l))
print("tiles whose land differs from the untouched twin (%), then distance between land mixes, inside the pushed circle and over the rest")
for n in list(SH)[1:]:
    for t in (59, 62, 90, 120, 180, MIN - 1):
        a = [100 * ((M[s, n][t] & 7) != (M[s, "none"][t] & 7)).mean() for s in SEEDS]; i = [np.linalg.norm(mix(M[s, n][t], near) - mix(M[s, "none"][t], near)) for s in SEEDS]; o = [np.linalg.norm(mix(M[s, n][t], ~near) - mix(M[s, "none"][t], ~near)) for s in SEEDS]
        print(f"{n:7s} {t+1:4d} min   differ {np.mean(a):5.1f}%   inside {np.mean(i):.2f}   rest {np.mean(o):.2f}")
q = [np.linalg.norm(mix(M[a, "none"][-1], near) - mix(M[b, "none"][-1], near)) for a in SEEDS for b in SEEDS if a < b]; p = [np.linalg.norm(mix(M[a, "none"][-1], ~near) - mix(M[b, "none"][-1], ~near)) for a in SEEDS for b in SEEDS if a < b]
print(f"for scale, two different seeds at the end: inside {np.mean(q):.2f}, rest {np.mean(p):.2f}; same tile differs {100*np.mean([((M[a,'none'][-1]&7)!=(M[b,'none'][-1]&7)).mean() for a in SEEDS for b in SEEDS if a<b]):.0f}%")
