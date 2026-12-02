"""Generate the milestone 3 faction art from the delivered orc flags.

Run from the repo root:  python tools/make_faction_art.py
Writes pink copies of the main flag, a smaller 2x2 expansion banner in both
colours (normal and under attack), and a 2x2 supply hut in both colours.
Uses only the standard library.
"""
import struct
import zlib

CYAN = (0, 229, 255, 255)
PINK = (255, 110, 199, 255)


def read_png(path):
    data = open(path, "rb").read()
    i, idat = 8, b""
    while i < len(data):
        n, kind = struct.unpack(">I4s", data[i:i + 8])
        chunk = data[i + 8:i + 8 + n]
        i += 12 + n
        if kind == b"IHDR":
            w, h = struct.unpack(">II", chunk[:8])
        elif kind == b"IDAT":
            idat += chunk
    raw = zlib.decompress(idat)
    stride = w * 4 + 1
    rows, prev = [], bytearray(w * 4)
    for y in range(h):
        f = raw[y * stride]
        r = bytearray(raw[y * stride + 1:(y + 1) * stride])
        for x in range(w * 4):
            a = r[x - 4] if x >= 4 else 0
            b = prev[x]
            c = prev[x - 4] if x >= 4 else 0
            if f == 1:
                r[x] = (r[x] + a) & 255
            elif f == 2:
                r[x] = (r[x] + b) & 255
            elif f == 3:
                r[x] = (r[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                r[x] = (r[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append([tuple(r[x * 4:x * 4 + 4]) for x in range(w)])
        prev = r
    return rows


def write_png(path, rows):
    h, w = len(rows), len(rows[0])
    raw = b"".join(b"\0" + bytes(v for px in row for v in px) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    open(path, "wb").write(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def recolour(rows, src, dst):
    return [[dst if px == src else px for px in row] for row in rows]


# Rows of the 16x24 banner kept for the 16x16 expansion banner: the finial,
# the frame, a shortened field, the bottom frame and the tassels.
SMALL_ROWS = [1, 2, 3, 4, 5, 6, 8, 10, 11, 12, 14, 16, 17, 18, 19, 22]

HUT = [
    "................",
    ".......oo.......",
    "......orro......",
    ".....orrrro.....",
    "....orrrrrro....",
    "...orrrrrrrro...",
    "..orrrrrrrrrro..",
    ".oooooooooooooo.",
    "..owwwwwwwwwwo..",
    "..ollllllllllo..",
    "..owwwwoowwwwo..",
    "..ollllddllllo..",
    "..owwwwddwwwwo..",
    "..ollllddllllo..",
    "..oooooddooooo..",
    "................",
]
HUT_COLOURS = {
    ".": (0, 0, 0, 0),
    "o": (58, 38, 34, 255),
    "w": (186, 97, 86, 255),
    "l": (140, 70, 62, 255),
    "d": (20, 18, 18, 255),
}


def main():
    base = read_png("art/flags/orc-flag-tier1-base.png")
    attacked = read_png("art/flags/orc-flag-under-attack.png")
    write_png("art/flags/orc-flag-tier1-base-pink.png", recolour(base, CYAN, PINK))
    write_png("art/flags/orc-flag-under-attack-pink.png", recolour(attacked, CYAN, PINK))
    for name, colour in (("cyan", CYAN), ("pink", PINK)):
        small = [row for i, row in enumerate(recolour(base, CYAN, colour)) if i in SMALL_ROWS]
        small_hit = [row for i, row in enumerate(recolour(attacked, CYAN, colour)) if i in SMALL_ROWS]
        write_png(f"art/flags/expansion-flag-{name}.png", small)
        write_png(f"art/flags/expansion-flag-{name}-under-attack.png", small_hit)
        hut = [[colour if ch == "r" else HUT_COLOURS[ch] for ch in row] for row in HUT]
        write_png(f"art/buildings/supply-hut-{name}.png", hut)


if __name__ == "__main__":
    main()
