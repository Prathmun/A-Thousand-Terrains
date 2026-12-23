"""Generate the crab people sprites (12x8, five ages) and the coral's groove pattern.

Run from the repo root:  python tools/make_crab_art.py
Writes art/crabs/. A crab starts bone and turns pink from the claws inward.
coral-grooves.png is a 64x64 pattern that tiles seamlessly: white is ridge,
black is groove. scripts/coral.gd colours it by the coral's age.
Uses only the standard library.
"""
import math
import os
import random
import struct
import zlib

COLORS = {"p": "ff2e88", "d": "b3126b", "w": "e8e6ff", "l": "8a8fc4", "k": "0d0b1a", "#": "ffffff", "_": "000000"}
CRABS = [
    [".l.l....l.l.", ".lll....lll.", "..l.k..k.l..", "..wwwwwwww..", "llwwwwwwwwll", "..lwwwwwwl..", ".l.llllll.l.", "l..l....l..l"],
    [".p.p....p.p.", ".ppp....ppp.", "..l.k..k.l..", "..wwwwwwww..", "llwwwwwwwwll", "..lwwwwwwl..", ".l.llllll.l.", "l..l....l..l"],
    [".p.p....p.p.", ".ppp....ppp.", "..p.k..k.p..", "..wwwwwwww..", "ppwwwwwwwwpp", "..lwwwwwwl..", ".p.llllll.p.", "p..p....p..p"],
    [".p.p....p.p.", ".ppp....ppp.", "..p.k..k.p..", "..pwwwwwwp..", "ppppwwwwpppp", "..dppppppd..", ".p.dddddd.p.", "p..p....p..p"],
    [".d.d....d.d.", ".ddd....ddd.", "..d.k..k.d..", "..pppppppp..", "ddppppppppdd", "..dppppppd..", ".d.dddddd.d.", "d..d....d..d"],
]


def write_png(path, rows):
    raw = b""
    for row in rows:
        raw += b"\0"
        for ch in row:
            raw += bytes(4) if ch == "." else bytes.fromhex(COLORS[ch] + "ff")
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def blur(grid, sigma):
    """Gaussian blur that wraps at the edges, so the pattern tiles."""
    n = len(grid)
    reach = int(sigma * 3) + 1
    k = [math.exp(-i * i / (2 * sigma * sigma)) for i in range(-reach, reach + 1)]
    total = sum(k)
    k = [v / total for v in k]
    rows = [[sum(k[i + reach] * r[(x + i) % n] for i in range(-reach, reach + 1)) for x in range(n)] for r in grid]
    return [[sum(k[i + reach] * rows[(y + i) % n][x] for i in range(-reach, reach + 1)) for x in range(n)] for y in range(n)]


def grooves(n=64, seed=4):
    """Noise, blurred at two scales and thresholded over and over, settles into winding folds."""
    rng = random.Random(seed)
    g = [[rng.random() for _ in range(n)] for _ in range(n)]
    for _ in range(16):
        a, b = blur(g, 0.8), blur(g, 1.5)
        g = [[1.0 if a[y][x] > b[y][x] else 0.0 for x in range(n)] for y in range(n)]
    return ["".join("#" if v else "_" for v in row) for row in g]


os.makedirs("art/crabs", exist_ok=True)
for k, rows in enumerate(CRABS):
    write_png(f"art/crabs/crab-{k + 1}.png", rows)
write_png("art/crabs/coral-grooves.png", grooves())
