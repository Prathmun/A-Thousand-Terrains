"""Generate the water life sprites (8x8): a fish, its three stages of decay, seaweed.

Run from the repo root:  python tools/make_water_art.py
Writes art/water/. Each sprite is a grid of palette v1 colours; '.' is clear.
The fish faces left. Uses only the standard library.
"""
import os
import struct
import zlib

COLORS = {"o": "ff8a1f", "w": "e8e6ff", "l": "8a8fc4", "s": "4a4e8c", "k": "0d0b1a", "g": "39ff7a", "G": "1a9e4a"}
CLEAR = "........"
SPRITES = {
    "fish": [CLEAR, CLEAR, "..ooo..o", ".okoooo.", ".ooooooo", "..ooo..o", CLEAR, CLEAR],
    "fish-dead-1": [CLEAR, CLEAR, "..lll..l", ".ooooll.", ".lkollll", "..lll..l", CLEAR, CLEAR],
    "fish-dead-2": [CLEAR, CLEAR, "..l.l..s", ".lls.ls.", ".sk.ss.s", "..l.....", CLEAR, CLEAR],
    "fish-dead-3": [CLEAR, CLEAR, "..w.w..w", ".wwwwww.", ".wkw.w.w", CLEAR, CLEAR, CLEAR],
    "seaweed": ["..g..G..", "..G..g..", ".g..G...", ".G..g..g", "..g..G.G", "..G..g.g", ".g..G.G.", ".G..G.G."],
}


def write_png(path, rows):
    raw = b""
    for row in rows:
        raw += b"\0"
        for ch in row:
            raw += bytes(4) if ch == "." else bytes.fromhex(COLORS[ch] + "ff")
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 8, 8, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


os.makedirs("art/water", exist_ok=True)
for name, rows in SPRITES.items():
    write_png(f"art/water/{name}.png", rows)
