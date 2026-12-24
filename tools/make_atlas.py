"""Draws the sprite sheet of the ecology build: art/atlas.png, and sim/atlas.h so the C++ side
knows where each sprite sits. Pixel by pixel, no generator: the sprites below are drawn by hand
in palette v1, or taken from the art already in this repo.

Two colours are team colours: 00e5ff and 0a8fb3 are swapped for a colony's own light and dark.
  python tools/make_atlas.py
"""
import math, os
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); A = os.path.join(ROOT, "art")
PAL = {'k': '0d0b1a', 'K': '1f1a3a', 'i': '2e2a5c', 'I': '4a4e8c', 's': '8a8fc4', 'w': 'e8e6ff', 'p': 'ff2e88', 'P': 'b3126b', 'c': '00e5ff', 'C': '0a8fb3',
       'g': '39ff7a', 'G': '1a9e4a', 'y': 'ffe03a', 'o': 'ff8a1f', 'v': '9b5cff', 'V': '5b34a8', 'r': 'ff3b3b',
       'B': '3a2622', 'b': 'ba6156', 'm': '8c463e', 'M': '8c3f5d', 'n': 'e8be78', 'T': '3ca370', 't': '5dde87', 'D': '23603f', 'O': 'c4501c', 'Y': 'fff3a8', 'h': '141212'}
SPR = {}; ORDER = []
def rgba(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
def add(name, im): SPR[name] = im; ORDER.append(name)
def art(name, rows):
    rows = [r for r in rows.strip("\n").split("\n")]; w = max(map(len, rows)); im = Image.new("RGBA", (w, len(rows)))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in PAL: im.putpixel((x, y), rgba(PAL[ch]))
    add(name, im)
def file(name, path, key=None):
    im = Image.open(os.path.join(A, path)).convert("RGBA")
    if key: im.putdata([(0, 0, 0, 0) if '%02x%02x%02x' % p[:3] == key else p for p in im.getdata()])
    add(name, im)

BG = "222323"; TILES = "stock/kenney-micro-roguelike-1.2/Tiles/Colored/"
for i, n in enumerate(["1-classic", "2-tall", "3-tiered", "4-wide"]): file(f"pine{i}", f"trees/pine-{n}.png", BG)
file("sapling", "trees/pine-5-young.png", BG); file("log", "logs/log-B-cut-end.png", BG); file("logs", "logs/log-C-pair.png", BG)
file("fish", "water/fish.png"); 
for i in range(3): file(f"fishdead{i}", f"water/fish-dead-{i+1}.png")
file("weed", "water/seaweed.png"); 
for i in range(5): file(f"crab{i}", f"crabs/crab-{i+1}.png")
file("hut", "buildings/supply-hut-cyan.png"); file("flag", "flags/expansion-flag-cyan.png"); file("flaghit", "flags/expansion-flag-cyan-under-attack.png")
file("main1", "flags/orc-flag-tier1-base.png"); file("main2", "flags/orc-flag-tier2.png"); file("main3", "flags/orc-flag-tier3-final.png"); file("mainhit", "flags/orc-flag-under-attack.png")
file("spark", TILES + "tile_0116.png", BG); file("orbcore", "orb/orb-core.png")
for r in "ab":
    for s in ("back", "front"): file(f"orb{r}{s}", f"orb/orb-ring-{r}-{s}.png")

# Orcs: the stock orc with a cord in the clan's colour, a second step for walking.
o = Image.open(os.path.join(A, TILES + "tile_0011.png")).convert("RGBA"); o.putdata([(0, 0, 0, 0) if '%02x%02x%02x' % p[:3] == BG else p for p in o.getdata()])
for x in range(8):
    if o.getpixel((x, 4))[3] and 1 < x < 6: o.putpixel((x, 4), rgba(PAL['c']))
o2 = o.copy(); foot = o.crop((0, 7, 8, 8)); o2.paste((0, 0, 0, 0), (0, 7, 8, 8))
for x in (3, 4): o2.putpixel((x, 7), rgba(PAL['M']))
add("orc0", o); add("orc1", o2)

art("stump", """
..bnnb..
.bnbnnb.
.mbnnbm.
.mmbbmm.
..M..M..""")
art("cactus", """
...G....
..GgG.p.
.gGgG.G.
.GGgGGG.
..GgGG..
..GgG...
..GgG...
..GGG...""")
art("berry", """
..TTt...
.TtrTTr.
TrTTtTT.
TTtTrTtT
.TTTTTT.
..D.DD..""")
art("boar", """
........
.mm.mmm.
mbbmbbbm
wbbbbbbm
wkbbbbbm
.bbbbbb.
.M.M.M.M""")
art("rabbit", """
..w..w
..ws.w
..wwww
.wwkwp
wwwww.
sw.sw.""")
art("dboar", """
......M.
.w.mmmM.
wwrbbrrm
.wwwrrwm
..M.w.w.""")
art("drabbit", """
......
.ws...
rwwwsw
swrrw.""")
art("dorc", """
..www..
.wwwww.
.wkwkw.
..www..
..sws..""")
art("dcrab", """
.s......s.
..swwwws..
.swskkwws.
s.s....s.s""")
art("dhulk", """
......ssssssssss......
...sswwwwpppwwwwwss...
..swwPkkwwwwwwkkPwws..
.swwkkkkwwppwwkkkkwws.
sswwwkkwwwwwwwwkkwwwss
.s.swwwPwwwwwwPwwws.s.
s..s..swwswwswwws..s..s
.....s..s....s..s.....""")
art("ddreamer", """
....vv..iiii....
..vviVViVVVVi...
.v..iVVVVVVVVi..
w..iVVkkkkVVVVi.
..iVVVVVVVVVViw.
.wiVViiVVViiVi..
...ii.vviiv.i.vw
.w..vv...w.vv...""")
art("camp0", """
.......o........
......oyo.......
..m..oyYyo..m...
.mbm.oyYyo.mbm..
..bbnnooonnbb...
.sksmbbbbmmsks..
..ss.sksks.ss...""")
art("camp1", """
......o.........
.......oo.......
..m...oyyo..m...
.mbm.oyYYo.mbm..
..bbnnoyonnbb...
.sksmbbbbmmsks..
..ss.sksks.ss...""")
c = SPR["camp0"].copy(); c.putdata([rgba("4a4e8c") if '%02x%02x%02x' % p[:3] in ("ffe03a", "fff3a8") else rgba("2e2a5c") if '%02x%02x%02x' % p[:3] in ("ff8a1f",) else p for p in c.getdata()])
for yy in range(3):
    for xx in range(16): c.putpixel((xx, yy), (0, 0, 0, 0))
add("campcold", c)
# The sun symbol: planks on two legs, a cord in the clan's colour, a small orb with eight loose rays.
S = [list("BBBBBBBBBBBBBBBB"), list("BbbbbbbbbbbbbbbB"), list("BbmbbbbbbbbbmbbB"), list("BmmmmmmmmmmmmmmB"), list("BbbbbbbbbbbbbbbB"), list("BbbbbbbbbbbbmbbB"), list("BmmmmmmmmmmmmmmB"),
     list("BbbmbbbbbbbbbbbB"), list("BbbbbbbbbbbmbbbB"), list("BmmmmmmmmmmmmmmB"), list("BbbbbbmbbbbbbbbB"), list("BBBBBBBBBBBBBBBB"), list("..cC........cC.."), list("..Bb........bB.."), list("..Bb........bB.."), list("..BB........BB..")]
core = [(7, 4), (8, 4), (6, 5), (7, 5), (8, 5), (9, 5), (6, 6), (7, 6), (8, 6), (9, 6), (7, 7), (8, 7)]
rays = [(8, 1), (8, 2), (10, 3), (11, 6), (12, 6), (10, 8), (7, 9), (7, 10), (5, 8), (3, 5), (4, 5), (5, 3)]
for lit in (0, 1):
    R = [r[:] for r in S]
    for n, (x, y) in enumerate(core): R[y][x] = 'k' if not lit else 'yYoY'[(n * 7) % 4]
    for n, (x, y) in enumerate(rays): R[y][x] = 'k' if not lit else 'oyr'[(n * 5) % 3]
    art(f"sun{lit}", "\n".join("".join(r) for r in R))
art("site", """
B..nn..B
bB....Bb
b.B..B.b
nn.BB.nn
b.B..B.b
bB....Bb
B..nn..B""")
art("palanquin", """
.....y.yry.y....
...yyyyyyyyyy...
...ycccwwcccy...
...yccwwwwccy...
...yccwsswccy...
...ycccwwcccy...
...yyyyyyyyyy...
....y.y..y.y....
.......mb.......
nnnnnnnnnnnnnnnn
.BB..........BB.
.B............B.""")
# The orbholders, drawn for this build: a bowed head that is itself a small orb, robes that trail like a comet.
art("holder0", """
...vv...
..vwwv..
..vwvv..
.IvvvvI.
sIIvvIIs
.sIIIIs.
..sIIs..
...cc...""")
art("holder1", """
...vv...
..vwwv..
..vwvv..
.IvvvvI.
.IIvvIIs
sIIIIIs.
.sIIs...
..cc....""")
art("moon", """
.yyy.
yYYyy
yYyyo
yyyoo
.ooo.""")
art("booster", """
...cc...
..c..c..
.c.ww.c.
c.wccw.c
c.wccw.c
.c.ww.c.
..c..c..
...cc...""")
# The great crab.
art("hulk", """
.pp....................pp.
ppPp..................pPpp
pP.pp......kk..kk....pp.Pp
pp..p......kw..wk....p..pp
.pp.pp..PPPkkPPkkPP.pp.pp.
..pppp.PpppppppppppPpppp..
...ppPpppwwppppppwwppPpp..
....PppwwppppPPpppwwppP...
...PpppppppPPppPPppppppP..
.PPPpppwpppppppppppwpppPPP
P..PppppppwwwwwwwppppppP..P
..PPPpppppppppppppppppPPP..
.P..PPPppppppppppppPPP..P.
P..P..PPPPPPPPPPPPPP..P..P
..P...P..P......P..P...P..""")
# The Kith: rings, tenders, Old Caps.
art("ring1", """
....oo....
...owOo...
...OnnO.o.
.o..nn.owo
owo.nn..n.
.n......n.
..o...o...
.owo.owo..
..n...n...""")
art("ring2", """
.....oooo....
....owoowo...
...ooooooOo..
...OOnnnnOO..
.oo...nn.....
owoo..nn..oo.
OnnO..nn.owoo
.nn......OnnO
.nn..oo...nn.
....owoo..nn.
....OnnO.....
.....nn......""")
art("ring3", """
......yooooy....
....yoowoooooy..
...ooooooowoooo.
...owoooooooooO.
...OOOYnYYnOOOO.
.oo....YnnY.....
owoo...YnnY.ooo.
OnnO...YnnYowooo
.nn....YnnYOnnnO
.nn.ooo.....nn..
...owooo....nn..
...OnnnO..oo....
....nn...owoo...
....nn...OnnO...
..........nn....""")
art("tender0", """
..ooo..
.owoow.
ooooooO
..nnk..
.cnnnc.
..nnn..
..n.n..""")
art("tender1", """
..ooo..
.owoow.
ooooooO
..nnk..
..cncn.
..nnn..
.n...n.""")
art("oldcap", """
.....ooooooo....
...oowwoooooow..
..ooowwoooowooo.
.ooooooooooooooO
.oowooooowwooooO
.OoooooooooooOOO
..OOYYYnnnYYOOO.
....nnnnnnnn....
....nkknnkkn....
...cnnnnnnnnc...
..nCcccccccCnn..
..n.nnnnnnnn.n..
..n.nMnnnnMn.n..
....nnnnnnnn....
....nnn..nnn....
...nnn....nnn...""")
art("blight", """
.k..P.
k.Pk..
.kPPk.
P.k..P
.P.kk.""")
# The Dreamer: an orbholder upside down. Its arms are drawn by the game out of dots.
H = ["......iiiiiiii......", "....iiVVVVVVVVii....", "...iVVvvvvvvVVVVi...", "..iVVvvvvvvvvvVVVi..", ".iVVvvvvvvvvvvvVVVi.", ".iVvvvvvvvvvvvvvVVi.", "iVVvvvvvvvvvvvvvVVVi", "iVVvvv######vvvvVVVi", "iVVvv########vvvVVVi", "iVVVvv######vvvVVVVi", ".iVVVvvvvvvvvvVVVVi.", ".iVVVVVvvvvVVVVVVVi.", "..iVVVVVVVVVVVVVVi..", "..iiVViiVVVViiVVii..", "...iii..iiii..iii..."]
eyes = {"dream0": ["iiiiii", "VVVVVVVV", "VVVVVV"], "dream1": ["iiiiii", "yykkyyyy", "yyyyyy"], "dream2": ["yyyyyy", "yyykkyyy", "yykkyy"]}
for n, e in eyes.items():
    R = [r for r in H]; 
    R[7] = R[7].replace("######", e[0]); R[8] = R[8].replace("########", e[1]); R[9] = R[9].replace("######", e[2]); art(n, "\n".join(R))
art("bubble", """
.ss.
s.ws
s..s
.ss.""")
art("bubs", """
.s
s.""")
art("zzz", """
www....
..w....
.w.www.
www..w.
....w..
...www.""")
art("alarm", """
.rr.
rwwr
rwwr
rwwr
.rr.
rwwr
.rr.""")
art("smoke", """
.ss.
ssss
sss.""")
GL = ["#.#|###|#.#|.#.|.#.", "###|..#|.#.|#..|###", ".#.|#.#|#.#|###|#..", "#..|##.|#.#|.##|..#", "###|#..|##.|..#|##.", "#.#|.#.|.#.|#.#|#.#", ".##|#..|#.#|#..|.##", "#.#|#.#|###|..#|..#", ".#.|###|.#.|#.#|#.#", "##.|..#|.#.|..#|##.", "#..|#.#|###|#.#|..#", "###|#.#|..#|.#.|#..", ".#.|.#.|###|#.#|###", "#.#|##.|#..|##.|#.#", "..#|.##|#.#|##.|#.."]
for i, g in enumerate(GL): art(f"glyph{i}", g.replace("|", "\n").replace("#", "w"))
# One icon for each thing a unit can be doing (enum Do in sim/world.h), white so the game can tint it, on a dark edge.
DO = {"fight": ".....ww|....www|w..www.|.www...|.ww....|w.ww...|...w...", "chop": ".www...|wwwww..|ww.ww..|...ww..|...ww..|...ww..|...ww..", "fetch": "...w...|...w...|.wwwww.|..www..|...w...|w.....w|wwwwwww",
      "home": "...w...|..www..|.wwwww.|wwwwwww|.ww.ww.|.ww.ww.|.ww.ww.", "build": ".wwwww.|wwwwwww|.wwwww.|...w...|...w...|...w...|...w...", "write": ".....ww|....www|...www.|..www..|.ww....|.w.....|w......",
      "hunt": "...w...|.wwwww.|.w...w.|ww.w.ww|.w...w.|.wwwww.|...w...", "grow": ".ww.ww.|wwwwwww|wwwwwww|..www..|...w...|...w...|...w...", "smooth": ".......|wwwwwww|.......|.wwwww.|.......|..www..|.......",
      "dance": ".wwwww.|w.....w|w.www.w|w.w.w.w|w...w.w|.www..w|.....w.", "flood": "...w...|...w...|..www..|.wwwww.|wwwwwww|wwwwwww|.wwwww.", "deepen": "w.....w|ww...ww|.ww.ww.|w.www.w|ww.w.ww|.ww.ww.|..www..",
      "sleep": "wwwwww.|....ww.|...ww..|..ww...|.ww....|wwwwww.|.......", "march": "w......|wwww...|wwwwwww|wwwww..|ww.....|w......|w......", "search": ".wwww..|ww..ww.|....ww.|...ww..|..ww...|.......|..ww...",
      "tend": ".ww.ww.|wwwwwww|wwwwwww|wwwwwww|.wwwww.|..www..|...w...", "die": ".......|ww...ww|.ww.ww.|..www..|.ww.ww.|ww...ww|......."}
for n, g in DO.items():
    g = g.split("|"); on = {(x + 1, y + 1) for y, r in enumerate(g) for x, c in enumerate(r) if c == "w"}; im = Image.new("RGBA", (9, 9))
    for y in range(9):
        for x in range(9):
            if (x, y) in on: im.putpixel((x, y), (255, 255, 255, 255))
            elif any((x + a, y + b) in on for a in (-1, 0, 1) for b in (-1, 0, 1)): im.putpixel((x, y), rgba(PAL["k"]))
    add("do_" + n, im)
for n in (1, 2, 3, 4):
    im = Image.new("RGBA", (n, n), (255, 255, 255, 255))
    if n > 2:
        for x in (0, n - 1):
            for y in (0, n - 1): im.putpixel((x, y), (0, 0, 0, 0))
    add(f"dot{n}", im)
sh = Image.new("RGBA", (8, 4))
for y in range(4):
    for x in range(8):
        if ((x - 3.5) / 4) ** 2 + ((y - 1.5) / 2) ** 2 <= 1: sh.putpixel((x, y), (13, 11, 26, 95))
add("shadow", sh)
gl = Image.new("RGBA", (64, 64)); BAY = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
for y in range(64):
    for x in range(64):
        d = math.hypot(x - 31.5, y - 31.5) / 32; v = max(0, 1 - d) ** 1.6; q = min(1, math.floor(v * 6 + BAY[y % 4][x % 4] / 16) / 6); gl.putpixel((x, y), (255, 255, 255, int(q * 190)))
add("glow", gl)
ray = Image.new("RGBA", (24, 24))
for a in range(8):
    for r in range(7, 12):
        if r < 11 or a % 2 == 0: ray.putpixel((int(11.5 + math.cos(a * math.pi / 4) * r + .5), int(11.5 + math.sin(a * math.pi / 4) * r + .5)), (255, 255, 255, 255))
add("rays", ray)

W = 256; x = y = 1; h = 0; pos = {}; order = sorted(ORDER, key=lambda n: -SPR[n].height)
for n in order:
    im = SPR[n]
    if x + im.width + 1 > W: x = 1; y += h + 1; h = 0
    pos[n] = (x, y); x += im.width + 1; h = max(h, im.height)
H_ = 256; assert y + h <= H_, y + h
sheet = Image.new("RGBA", (W, H_))
for n in order: sheet.paste(SPR[n], pos[n])
sheet.save(os.path.join(A, "atlas.png"))
with open(os.path.join(ROOT, "sim", "atlas.h"), "w", newline="\n") as f:
    f.write("// Written by tools/make_atlas.py. Where each sprite sits in art/atlas.png.\n#pragma once\nstruct Spr { short x, y, w, h; };\nenum SprId {" + ", ".join("S_" + n for n in ORDER) + ", S_COUNT};\nstatic const Spr SPR[] = {" + ", ".join("{%d,%d,%d,%d}" % (*pos[n], SPR[n].width, SPR[n].height) for n in ORDER) + "};\n")
print(len(ORDER), "sprites, used", y + h, "rows")
