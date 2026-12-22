"""Generate the orbholders' orb: a 32x32 (4x4 tile) core with two crossed rings.

Run from the repo root:  python tools/make_orb_art.py
Each part is its own image in art/orb/, so parts can later become visuals for
upgrades. A ring is split into the half behind the core and the half in front.
The moving particles are drawn in scripts/orb.gd, which uses the same ring
numbers (RING_RX, RING_RY, RING_TILT). Uses only the standard library.
"""
import math
import os
import struct
import zlib

SIZE, MID = 32, 15.5
CORE = (155, 92, 255, 255)                  # palette v1 violet
RINGS = {"a": ((0, 229, 255, 255), 35.0), "b": ((255, 224, 58, 255), -35.0)}  # cyan, yellow; tilt in degrees
RX, RY, CORE_R = 14.5, 5.0, 7.0


def write_png(path, px):
    raw = b"".join(b"\0" + b"".join(bytes(px.get((x, y), (0, 0, 0, 0))) for x in range(SIZE)) for y in range(SIZE))
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def ring(color, tilt, front):
    px, t = {}, math.radians(tilt)
    for k in range(1440):
        a = k * math.pi / 720
        if (math.sin(a) > 0) != front:
            continue
        x, y = RX * math.cos(a), RY * math.sin(a)
        cx = round(MID + x * math.cos(t) - y * math.sin(t))
        cy = round(MID + x * math.sin(t) + y * math.cos(t))
        px[(cx, cy)] = px[(cx, cy + 1)] = color
    return px


os.makedirs("art/orb", exist_ok=True)
write_png("art/orb/orb-core.png", {(x, y): CORE for x in range(SIZE) for y in range(SIZE)
                                   if (x - MID) ** 2 + (y - MID) ** 2 <= CORE_R ** 2})
for name, (color, tilt) in RINGS.items():
    write_png(f"art/orb/orb-ring-{name}-back.png", ring(color, tilt, False))
    write_png(f"art/orb/orb-ring-{name}-front.png", ring(color, tilt, True))
