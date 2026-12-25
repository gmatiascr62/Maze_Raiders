#!/usr/bin/env python3
"""Dibuja las seis ambientaciones en assets/environments/<id>.png. Requiere Pillow.

Uso: python3 tools/generate_environments.py

Cada atlas tiene 8x5 baldosas de 96 px:
  filas 0-1  paredes, según qué lados dan a un pasillo (bits N,E,S,O)
  fila 2     4 pisos y los mismos 4 con la sombra de la pared superior
  fila 3     4 adornos para el techo de los muros y 4 exteriores
  fila 4     4 calcos de piso, el tesoro y la base
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets/environments"
T, S = 96, 4  # tamaño de baldosa y sobremuestreo
INK = (46, 34, 42)
GOLD, GOLD_LIT, GOLD_DARK = (255, 194, 26), (255, 240, 160), (214, 136, 12)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def vary(c, amount=.05):
    return shade(c, random.uniform(1 - amount, 1 + amount))


class Pen:
    """Dibuja en coordenadas de baldosa (0-96) sobre un lienzo sobremuestreado."""

    def __init__(self, fill=None):
        self.im = Image.new("RGBA", (T * S, T * S), (*fill, 255) if fill else (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im, "RGBA")

    def rect(self, x, y, w, h, c, r=0):
        self.d.rounded_rectangle([v * S for v in (x, y, x + w, y + h)], r * S, fill=c)

    def oval(self, x, y, rx, ry, c):
        self.d.ellipse([v * S for v in (x - rx, y - ry, x + rx, y + ry)], fill=c)

    def poly(self, pts, c):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=c)

    def line(self, pts, c, w):
        self.d.line([(x * S, y * S) for x, y in pts], fill=c, width=int(w * S), joint="curve")
        for x, y in (pts[0], pts[-1]):
            self.oval(x, y, w / 2, w / 2, c)

    def arc(self, x, y, rx, ry, a, b, c, w):
        self.d.arc([v * S for v in (x - rx, y - ry, x + rx, y + ry)], a, b, fill=c, width=int(w * S))

    def outlined(self, width=3.2, shadow=True):
        """Contorno de tinta alrededor de lo dibujado, como en los personajes."""
        a = self.im.getchannel("A")
        size = int(width * S) * 2 + 1
        small = a.resize((T * 2, T * 2))
        grown = small.filter(ImageFilter.MaxFilter(max(3, int(width * 2) * 2 + 1))).resize(a.size, Image.BICUBIC) \
            if size > 9 else a.filter(ImageFilter.MaxFilter(size))
        out = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        if shadow:
            box = grown.getbbox()
            ImageDraw.Draw(out).ellipse((box[0], box[3] - 12 * S, box[2], box[3] + 3 * S), fill=(20, 14, 30, 70))
        out.paste(Image.new("RGBA", out.size, (*INK, 255)), (0, 0), grown)
        out.alpha_composite(self.im)
        self.im = out
        return self

    def done(self):
        return self.im.resize((T, T), Image.LANCZOS)


def star(x, y, r, inner=.45, n=5, turn=-90):
    return [(x + math.cos(math.radians(turn + i * 180 / n)) * (r if i % 2 == 0 else r * inner),
             y + math.sin(math.radians(turn + i * 180 / n)) * (r if i % 2 == 0 else r * inner)) for i in range(n * 2)]


def ring(x, y, rx, ry, n=20, a=0, b=360):
    return [(x + math.cos(math.radians(a + (b - a) * i / n)) * rx, y + math.sin(math.radians(a + (b - a) * i / n)) * ry)
            for i in range(n + 1)]


# --- Pisos ---

LAYOUTS = [
    [(0, 0, 56, 44), (56, 0, 40, 44), (0, 44, 36, 52), (36, 44, 60, 52)],
    [(0, 0, 40, 50), (40, 0, 56, 50), (0, 50, 58, 46), (58, 50, 38, 46)],
    [(0, 0, 48, 48), (48, 0, 48, 48), (0, 48, 48, 48), (48, 48, 48, 48)],
    [(0, 0, 60, 40), (60, 0, 36, 56), (0, 40, 60, 56), (60, 56, 36, 40)],
]


def slabs(joint, stone, radius=7, gap=2, amount=.045):
    def draw(i):
        p = Pen(joint)
        for x, y, w, h in LAYOUTS[i]:
            c = vary(stone, amount)
            p.rect(x + gap, y + gap, w - gap * 2, h - gap * 2, shade(c, .9), radius)
            p.rect(x + gap, y + gap, w - gap * 2, h - gap * 2 - 3, c, radius)
        return p
    return draw


def ground(base, spots, count=16):
    """Suelo continuo con manchas suaves que no tocan los bordes."""
    def draw(i):
        p = Pen(base)
        for _ in range(count):
            r = random.uniform(2, 8)
            p.oval(random.uniform(12, 84), random.uniform(12, 84), r * 1.7, r * .8, random.choice(spots))
        return p
    return draw


def metal(i):
    p = Pen((92, 104, 138))
    p.rect(1.5, 1.5, 93, 93, (150, 164, 196), 6)
    p.rect(1.5, 1.5, 93, 90, vary((172, 186, 214), .02), 6)
    if i % 2:
        p.rect(46.5, 6, 3, 84, (138, 152, 184))
    if i > 1:
        p.rect(6, 46.5, 84, 3, (138, 152, 184))
    for x in (10, 86):
        for y in (10, 84):
            p.oval(x, y, 2.6, 2.6, (112, 126, 160))
    return p


# --- Paredes ---

def bricks(mortar, brick, rows=2, w=48):
    def draw(p, top):
        h = (T - 3 - top) / rows
        p.rect(0, top, 96, 96 - top, mortar)
        for r in range(rows):
            x = -w + (w / 2 if r % 2 else 0)
            while x < 96:
                c = vary(brick, .06)
                p.rect(x + 2, top + r * h + 2, w - 4, h - 3, shade(c, .86), 4)
                p.rect(x + 2, top + r * h + 2, w - 4, h - 6, c, 4)
                x += w
    return draw


def glyphs(p, top):
    bricks((168, 120, 62), (216, 168, 98), 1, 48)(p, top)
    c = (150, 100, 48)
    y = top + 21
    p.arc(24, y, 9, 6, 0, 360, c, 2.6)
    p.oval(24, y, 3, 3, c)
    p.line([(24, y + 7), (22, y + 12)], c, 2.4)
    p.arc(72, y - 5, 5, 6, 0, 360, c, 2.6)
    p.line([(72, y + 1), (72, y + 12)], c, 2.6)
    p.line([(65, y + 4), (79, y + 4)], c, 2.6)


def mossy(p, top):
    bricks((66, 78, 62), (126, 134, 112), 2, 48)(p, top)
    for x in range(4, 96, 11):
        h = 6 + (x * 7) % 13
        p.line([(x, top), (x, top + h)], (74, 146, 58), 5)


def icy(p, top):
    bricks((104, 164, 210), (164, 214, 242), 2, 48)(p, top)
    for x in range(0, 96, 12):
        h = 9 + (x * 5) % 9
        p.poly([(x, top), (x + 12, top), (x + 6, top + h)], (240, 250, 255))


def planks(p, top):
    p.rect(0, top, 96, 96 - top, (96, 58, 34))
    for r in range(3):
        y = top + r * 13.5
        p.rect(-4, y + 1, 104, 11.5, vary((172, 112, 62), .05), 2)
        for x in ((18, 66), (42, 90), (10, 58))[r]:
            p.oval(x, y + 6.5, 1.8, 1.8, (84, 52, 34))


def hull(p, top):
    p.rect(0, top, 96, 96 - top, (74, 78, 122))
    p.rect(0, top + 3, 96, 14, (104, 110, 160))
    p.rect(0, top + 20, 96, 7, (20, 90, 120))
    p.rect(0, top + 21.5, 96, 4, (94, 240, 255))
    for x in (0, 48):
        p.rect(x + 6, top + 30, 36, 6, (54, 56, 94), 3)


def tufts(base, spot, count=9, rx=5, ry=3):
    def draw(p):
        p.rect(0, 0, 96, 96, base)
        for _ in range(count):
            p.oval(random.uniform(18, 78), random.uniform(18, 60), rx, ry, spot)
    return draw


def leafy(p):
    p.rect(0, 0, 96, 96, (46, 112, 58))
    for _ in range(14):
        x, y = random.uniform(18, 78), random.uniform(18, 56)
        p.oval(x, y, 8, 5, random.choice([(58, 134, 66), (40, 100, 52), (74, 150, 72)]))


def deck(p):
    p.rect(0, 0, 96, 96, (120, 74, 44))
    for y in range(0, 96, 16):
        p.rect(-4, y + .8, 104, 14.4, vary((146, 92, 54), .03))


def plating(p):
    p.rect(0, 0, 96, 96, (62, 64, 108))
    p.rect(22, 18, 52, 34, (72, 75, 122), 5)
    p.rect(26, 22, 44, 26, (66, 69, 114), 4)


def wall(env, mask):
    """mask: bits N,E,S,O encendidos cuando ese lado no es muro."""
    p = Pen()
    env["top"](p)
    lit, stone = env["rim"]
    rim, line, top = 13, 5, 54
    if mask & 1:
        p.rect(0, 0, 96, rim, lit)
    if mask & 8:
        p.rect(0, 0, rim, 96, lit)
    if mask & 2:
        p.rect(96 - rim, 0, rim, 96, stone)
    if mask & 4:
        p.rect(0, top - 11, 96, 11, lit)
        env["face"](p, top)
        p.rect(0, top - 1.5, 96, 3, INK)
        p.rect(0, 96 - line, 96, line, INK)
    if mask & 1:
        p.rect(0, 0, 96, line, INK)
    if mask & 8:
        p.rect(0, 0, line, 96, INK)
    if mask & 2:
        p.rect(96 - line, 0, line, 96, INK)
    return p


# --- Adornos ---

def bush(c, dots=None):
    def draw():
        p = Pen()
        for x, y, r in ((32, 58, 16), (62, 58, 17), (47, 45, 19)):
            p.oval(x, y, r, r * .85, c)
        for x, y in ((40, 38), (30, 54), (60, 52)):
            p.oval(x, y, 8, 5, shade(c, 1.2))
        if dots:
            for x, y in ((34, 48), (52, 40), (63, 58), (45, 60)):
                p.oval(x, y, 4, 4, dots)
        return p.outlined()
    return draw


def flowers():
    p = Pen()
    for x, y, c in ((30, 40, (255, 120, 140)), (60, 34, (255, 214, 74)), (50, 62, (240, 240, 255))):
        for a in range(5):
            p.oval(x + math.cos(a * 1.257) * 6, y + math.sin(a * 1.257) * 6, 5, 5, c)
        p.oval(x, y, 4, 4, (255, 170, 40) if c[2] > 100 else (180, 90, 30))
    return p.outlined(2.4, False)


def banner():
    p = Pen()
    p.rect(45, 14, 5, 62, (120, 84, 56), 2)
    p.poly([(50, 18), (78, 24), (50, 44)], (214, 60, 66))
    p.poly([(50, 18), (78, 24), (50, 30)], (240, 92, 92))
    p.oval(47.5, 14, 5, 5, GOLD)
    return p.outlined()


def rock(c):
    def draw():
        p = Pen()
        p.poly([(22, 66), (28, 44), (46, 34), (66, 42), (76, 66), (50, 72)], c)
        p.poly([(28, 44), (46, 34), (52, 50), (36, 56)], shade(c, 1.18))
        p.poly([(76, 66), (66, 42), (52, 50), (56, 71)], shade(c, .84))
        return p.outlined()
    return draw


def palm():
    p = Pen()
    for i in range(6):
        p.rect(44 + i * .8, 76 - i * 7, 9, 8, vary((176, 122, 70), .08), 2)
    for a in (-165, -130, -95, -50, -15, 20, 160):
        x, y = 51 + math.cos(math.radians(a)) * 34, 34 + math.sin(math.radians(a)) * 22 + 8
        mx, my = 51 + math.cos(math.radians(a)) * 18, 28 + math.sin(math.radians(a)) * 16
        p.poly([(51, 32), (mx - 5, my - 7), (x, y), (mx + 4, my + 6)], vary((70, 164, 76), .12))
    p.oval(47, 36, 4.5, 4.5, (128, 78, 44))
    p.oval(56, 37, 4.5, 4.5, (128, 78, 44))
    return p.outlined()


def vase():
    p = Pen()
    p.poly([(36, 30), (60, 30), (56, 38), (70, 52), (58, 76), (38, 76), (26, 52), (40, 38)], (206, 108, 62))
    p.poly([(29, 48), (67, 48), (70, 53), (66, 60), (30, 60), (26, 53)], (58, 132, 172))
    p.line([(31, 54), (40, 50), (48, 58), (56, 50), (65, 54)], (250, 220, 140), 2.6)
    p.rect(33, 25, 30, 7, (228, 134, 80), 3)
    return p.outlined()


def obelisk():
    p = Pen()
    p.poly([(38, 78), (42, 26), (48, 14), (54, 26), (58, 78)], (226, 178, 104))
    p.poly([(48, 14), (54, 26), (58, 78), (48, 78)], (194, 142, 78))
    p.poly([(42, 26), (48, 14), (54, 26)], GOLD)
    p.rect(30, 74, 36, 8, (206, 158, 90), 2)
    for y in (38, 50, 62):
        p.line([(44, y), (52, y)], (140, 92, 46), 2.4)
    return p.outlined()


def cactus():
    p = Pen()
    g = (88, 164, 92)
    p.line([(48, 24), (48, 76)], g, 15)
    p.line([(48, 56), (28, 54), (28, 40)], g, 9)
    p.line([(48, 48), (68, 46), (68, 32)], g, 9)
    p.line([(45, 26), (45, 72)], shade(g, 1.2), 3)
    p.oval(48, 17, 5, 4, (255, 120, 150))
    return p.outlined()


def fern():
    p = Pen()
    for a in range(-170, 1, 24):
        r = 36 if a % 48 else 30
        x, y = 48 + math.cos(math.radians(a)) * r, 66 + math.sin(math.radians(a)) * r
        nx, ny = -math.sin(math.radians(a)) * 6, math.cos(math.radians(a)) * 6
        mx, my = (48 + x) / 2, (66 + y) / 2
        p.poly([(48, 68), (mx + nx, my + ny), (x, y), (mx - nx, my - ny)], vary((90, 184, 74), .12))
    return p.outlined()


def mushrooms():
    p = Pen()
    for x, y, r in ((36, 48, 18), (64, 60, 12)):
        p.rect(x - r * .3, y, r * .6, r * 1.2, (244, 226, 196), 3)
        p.poly(ring(x, y + 2, r, r * .95, 20, 180, 360), (226, 74, 66))
        p.oval(x - r * .4, y - r * .4, r * .2, r * .2, (255, 240, 230))
        p.oval(x + r * .3, y - r * .5, r * .24, r * .24, (255, 240, 230))
    return p.outlined()


def totem():
    p = Pen()
    p.rect(30, 18, 36, 60, (146, 112, 76), 7)
    p.rect(30, 46, 36, 5, (108, 78, 54))
    p.rect(20, 28, 56, 8, (98, 176, 90), 4)
    for x in (39, 57):
        p.oval(x, 38 + 2, 5, 5, (255, 224, 90))
        p.oval(x, 40, 2, 2, INK)
    p.rect(37, 58, 22, 10, (70, 44, 40), 3)
    for x in (40, 47, 54):
        p.rect(x, 58, 3.4, 4.5, (250, 244, 224))
    return p.outlined()


def pine():
    p = Pen()
    p.rect(43, 66, 10, 13, (126, 84, 58))
    for y, w in ((68, 30), (52, 24), (36, 17)):
        p.poly([(48 - w, y), (48, y - 28), (48 + w, y)], (56, 132, 116))
        p.poly([(48 - w * .62, y - 9), (48, y - 28), (48 + w * .62, y - 9), (48 + w * .2, y - 13), (48 - w * .2, y - 8)],
               (244, 251, 255))
    return p.outlined()


def snowman():
    p = Pen()
    for y, r in ((62, 18), (36, 13)):
        p.oval(48, y, r, r * .95, (222, 238, 250))
        p.oval(46, y - 2, r * .85, r * .8, (250, 253, 255))
    p.rect(36, 44, 24, 6, (226, 70, 76), 3)
    p.rect(56, 46, 6, 14, (226, 70, 76), 3)
    for x in (43, 52):
        p.oval(x, 33, 1.9, 1.9, INK)
    p.poly([(47, 36), (60, 39), (47, 40)], (255, 150, 50))
    p.rect(35, 21, 26, 4, (60, 62, 92), 2)
    p.rect(39, 9, 18, 14, (60, 62, 92), 2)
    return p.outlined()


def crystals(c):
    def draw():
        p = Pen()
        for x, y, w, h in ((32, 74, 10, 34), (64, 74, 10, 28), (48, 78, 13, 58)):
            p.poly([(x - w, y - 4), (x - w, y - h * .65), (x, y - h), (x + w, y - h * .65), (x + w, y - 4), (x, y)], c)
            p.poly([(x - w, y - 4), (x - w, y - h * .65), (x, y - h), (x, y)], shade(c, 1.25))
        return p.outlined()
    return draw


def snow_mound():
    p = Pen()
    p.poly(ring(48, 64, 32, 24, 24, 180, 360), (214, 234, 248))
    p.poly(ring(42, 61, 22, 17, 24, 180, 360), (250, 253, 255))
    return p.outlined()


def barrel():
    p = Pen()
    p.poly([(32, 24), (64, 24), (71, 50), (64, 78), (32, 78), (25, 50)], (184, 120, 66))
    for x in (40, 48, 56):
        p.line([(x, 26), (x + (x - 48) * .3, 50), (x, 76)], (142, 88, 50), 2)
    for y in (34, 64):
        p.rect(27, y, 42, 6, (112, 116, 134), 2)
    p.oval(48, 24, 16, 6, (212, 150, 88))
    return p.outlined()


def anchor():
    p = Pen()
    c = (132, 142, 166)
    p.arc(48, 22, 8, 8, 0, 360, c, 5)
    p.line([(48, 30), (48, 74)], c, 7)
    p.line([(33, 38), (63, 38)], c, 6)
    p.arc(48, 50, 25, 25, 15, 165, c, 7)
    p.poly([(18, 50), (30, 50), (22, 64)], c)
    p.poly([(78, 50), (66, 50), (74, 64)], c)
    return p.outlined()


def flag():
    p = Pen()
    p.rect(26, 12, 5, 66, (150, 100, 62), 2)
    p.poly([(31, 16), (74, 20), (70, 34), (74, 50), (31, 46)], (52, 46, 66))
    p.oval(51, 30, 8, 7, (250, 248, 240))
    p.rect(47, 34, 8, 6, (250, 248, 240), 2)
    p.oval(48, 30, 2, 2.2, INK)
    p.oval(54, 30, 2, 2.2, INK)
    return p.outlined()


def antenna():
    p = Pen()
    p.poly([(40, 78), (56, 78), (51, 46), (45, 46)], (150, 160, 196))
    p.poly(ring(48, 32, 27, 21, 24, 20, 200), (214, 222, 244))
    p.poly(ring(48, 32, 27, 7, 24, 0, 360), (160, 172, 208))
    p.line([(48, 32), (62, 12)], (150, 160, 196), 3)
    p.oval(63, 11, 5, 5, (255, 92, 110))
    return p.outlined()


def crate():
    p = Pen()
    p.rect(24, 30, 48, 46, (126, 134, 180), 6)
    p.rect(24, 30, 48, 14, (164, 172, 216), 6)
    p.rect(33, 50, 30, 18, (40, 46, 84), 4)
    p.rect(37, 54, 12, 4, (94, 240, 255), 2)
    p.rect(37, 61, 20, 3, (255, 196, 70), 1)
    return p.outlined()


def beacon():
    p = Pen()
    p.rect(30, 62, 36, 14, (120, 128, 172), 5)
    p.poly(ring(48, 62, 14, 26, 24, 180, 360), (255, 150, 60))
    p.poly(ring(44, 60, 6, 17, 24, 180, 360), (255, 214, 130))
    return p.outlined()


def capsule():
    p = Pen()
    p.rect(30, 16, 36, 62, (150, 220, 236), 16)
    p.rect(29, 66, 38, 13, (120, 128, 172), 4)
    p.rect(29, 14, 38, 10, (120, 128, 172), 5)
    p.line([(48, 66), (48, 44)], (60, 150, 84), 4)
    p.oval(40, 44, 8, 5, (92, 200, 104))
    p.oval(56, 38, 8, 5, (92, 200, 104))
    p.rect(35, 28, 4, 30, (226, 250, 255), 2)
    return p.outlined()


# --- Exteriores ---

def sea(i):
    p = Pen((38, 160, 200))
    for k in range(3):
        x, y = 18 + (i * 37 + k * 29) % 56, 18 + k * 28
        p.line([(x - 9, y), (x - 4, y - 3), (x, y), (x + 5, y - 3), (x + 10, y)], (104, 208, 230), 3)
    return p


def stars(i):
    p = Pen((24, 18, 54))
    for _ in range(9):
        r = random.choice([.8, 1.1, 1.8])
        p.oval(random.uniform(4, 92), random.uniform(4, 92), r, r, random.choice([(255, 255, 255), (170, 200, 255), (255, 220, 170)]))
    if i == 3:
        p.oval(48, 48, 17, 17, (196, 104, 190))
        p.oval(43, 43, 11, 10, (222, 138, 210))
        p.arc(48, 49, 29, 8, -20, 200, (250, 206, 130), 4)
    return p


# --- Calcos de piso: planos y suaves, para que no parezcan obstáculos ---

def cracks(c):
    def draw(i):
        p = Pen()
        x, y = (28, 30) if i == 0 else (62, 24)
        pts = [(x, y)]
        for _ in range(4):
            x, y = x + random.uniform(2, 11) * (1 if i == 0 else -1), y + random.uniform(6, 13)
            pts.append((x, y))
        p.line(pts, c, 2.4)
        p.line([pts[2], (pts[2][0] + (14 if i else -12), pts[2][1] + 7)], c, 2)
        return p
    return draw


def patches(c, n=4):
    def draw(_i):
        p = Pen()
        for _ in range(n):
            r = random.uniform(6, 13)
            p.oval(random.uniform(26, 70), random.uniform(28, 68), r * 1.5, r * .7, c)
        return p
    return draw


def leaves(colors):
    def draw(_i):
        p = Pen()
        for _ in range(5):
            x, y, a = random.uniform(20, 76), random.uniform(20, 76), random.uniform(0, 6.28)
            dx, dy = math.cos(a) * 7, math.sin(a) * 7
            p.poly([(x - dx, y - dy), (x - dy * .5, y + dx * .5), (x + dx, y + dy), (x + dy * .5, y - dx * .5)], random.choice(colors))
        return p
    return draw


def shells(i):
    p = Pen()
    if i % 2:
        p.poly(star(44, 50, 14, .5), (240, 132, 96, 210))
        p.poly(star(44, 50, 8, .5), (252, 170, 130, 210))
    else:
        p.poly(ring(56, 46, 10, 10, 16, 180, 360) + [(56, 56)], (250, 236, 226, 220))
        for x in (50, 56, 62):
            p.line([(56, 54), (x, 40)], (220, 180, 170, 220), 1.6)
    return p


def markings(i):
    p = Pen()
    if i % 2:
        for k in range(4):
            p.poly([(22 + k * 13, 42), (29 + k * 13, 42), (24 + k * 13, 54), (17 + k * 13, 54)], (255, 196, 60, 200))
    else:
        for k in range(4):
            p.rect(30, 32 + k * 9, 36, 4, (104, 118, 152), 2)
    return p


def sunmark(i):
    if i % 2:
        return patches((240, 212, 160, 255))(i)
    p = Pen()
    p.arc(48, 48, 20, 20, 0, 360, (190, 138, 76, 190), 3)
    for a in range(0, 360, 45):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.line([(48 + c * 25, 48 + s * 25), (48 + c * 31, 48 + s * 31)], (190, 138, 76, 190), 3)
    return p


# --- Tesoros ---

def gem():
    p = Pen()
    h = [(33, 16), (65, 17), (79, 45), (62, 79), (30, 77), (17, 46)]
    m = (43, 40)
    p.poly(h, GOLD)
    p.poly([h[0], h[1], m], (255, 243, 168))
    p.poly([h[5], h[0], m], (255, 226, 92))
    p.poly([h[2], h[3], m], (240, 160, 16))
    p.poly([h[3], h[4], m], (217, 132, 7))
    return p.outlined(4, False)


def scarab():
    p = Pen()
    for s in (-1, 1):
        for y, r in ((38, 30), (52, 33), (66, 28)):
            p.line([(48 + s * 14, y), (48 + s * r, y - 4), (48 + s * (r + 3), y + 6)], GOLD_DARK, 5)
    p.oval(48, 54, 24, 27, GOLD)
    p.poly(ring(48, 54, 24, 27, 20, 90, 270), (255, 222, 90))
    p.line([(48, 40), (48, 78)], GOLD_DARK, 3)
    p.oval(48, 27, 15, 11, (44, 150, 190))
    p.arc(48, 46, 21, 11, 180, 360, (44, 150, 190), 6)
    p.oval(37, 52, 4, 8, GOLD_LIT)
    return p.outlined(4, False)


def idol():
    p = Pen()
    p.rect(26, 14, 44, 46, GOLD, 12)
    p.rect(32, 58, 32, 22, (240, 164, 20), 5)
    p.rect(18, 26, 10, 22, (240, 164, 20), 4)
    p.rect(68, 26, 10, 22, (240, 164, 20), 4)
    p.rect(30, 17, 36, 7, GOLD_LIT, 3)
    for x in (39, 57):
        p.oval(x, 35, 6, 6, (34, 160, 110))
        p.oval(x - 1.5, 33.5, 2, 2, (200, 255, 220))
    p.poly([(48, 36), (43, 46), (53, 46)], GOLD_DARK)
    p.rect(37, 50, 22, 5, INK, 2)
    return p.outlined(4, False)


def frost():
    p = Pen()
    for a in range(0, 180, 60):
        c, s = math.cos(math.radians(a - 90)), math.sin(math.radians(a - 90))
        p.line([(48 - c * 34, 48 - s * 34), (48 + c * 34, 48 + s * 34)], (150, 228, 255), 9)
        for k in (-1, 1):
            bx, by = 48 + c * k * 22, 48 + s * k * 22
            for t in (-50, 50):
                cc, ss = math.cos(math.radians(a - 90 + t)), math.sin(math.radians(a - 90 + t))
                p.line([(bx, by), (bx + cc * k * 11, by + ss * k * 11)], (150, 228, 255), 6)
    p.poly([(48, 27), (66, 38), (66, 58), (48, 69), (30, 58), (30, 38)], GOLD)
    p.poly([(48, 27), (30, 38), (48, 48)], GOLD_LIT)
    p.poly([(48, 69), (66, 58), (48, 48)], GOLD_DARK)
    return p.outlined(4, False)


def chest():
    p = Pen()
    for x, y in ((32, 38), (44, 33), (56, 34), (66, 39), (50, 40)):
        p.oval(x, y, 9, 7, GOLD)
        p.oval(x - 2, y - 2, 4, 2.6, GOLD_LIT)
    p.poly([(16, 34), (20, 12), (76, 12), (80, 34), (72, 30), (24, 30)], (150, 86, 48))
    p.rect(16, 42, 64, 36, (182, 108, 58), 5)
    for x in (22, 66):
        p.rect(x, 42, 8, 36, GOLD_DARK, 1)
    p.rect(16, 42, 64, 7, GOLD, 2)
    p.rect(41, 46, 14, 15, GOLD, 3)
    p.oval(48, 53, 2.6, 3.4, INK)
    return p.outlined(4, False)


def core():
    p = Pen()
    p.arc(48, 48, 36, 13, 0, 360, (170, 182, 222), 6)
    p.oval(48, 48, 24, 24, GOLD_DARK)
    p.oval(47, 46, 21, 21, GOLD)
    p.oval(44, 42, 13, 12, (255, 226, 92))
    p.oval(40, 38, 6, 5, (255, 252, 230))
    p.arc(48, 48, 36, 13, 10, 170, (200, 210, 244), 6)
    p.oval(80, 44, 6, 6, (94, 240, 255))
    return p.outlined(4, False)


# --- Bases: marco neutro; el color del participante lo pinta GateView encima ---

def base(shape, c):
    def draw():
        p = Pen()
        lit = shade(c, 1.15)
        if shape == "round":
            p.oval(48, 48, 43, 43, c)
            for a in range(0, 360, 45):
                p.oval(48 + math.cos(math.radians(a)) * 37, 48 + math.sin(math.radians(a)) * 37, 4, 4, lit)
        elif shape == "square":
            p.rect(6, 6, 84, 84, c, 6)
            for x in (15, 81):
                for y in (15, 81):
                    p.poly([(x, y - 6), (x + 6, y), (x, y + 6), (x - 6, y)], lit)
        elif shape == "leaf":
            for a in range(0, 360, 30):
                p.oval(48 + math.cos(math.radians(a)) * 34, 48 + math.sin(math.radians(a)) * 34, 10, 10, c if a % 60 else lit)
            p.oval(48, 48, 36, 36, c)
        elif shape == "snow":
            p.poly(star(48, 48, 45, .82, 8), c)
            p.poly(star(48, 48, 40, .84, 8, -67), lit)
        elif shape == "wheel":
            for a in range(0, 180, 45):
                x, y = math.cos(math.radians(a)) * 41, math.sin(math.radians(a)) * 41
                p.line([(48 - x, 48 - y), (48 + x, 48 + y)], shade(c, .8), 8)
            p.oval(48, 48, 37, 37, c)
        else:
            k = [(48 + math.cos(math.radians(a)) * 44, 48 + math.sin(math.radians(a)) * 44) for a in range(22, 382, 45)]
            p.poly(k, c)
            for a in range(0, 360, 90):
                p.oval(48 + math.cos(math.radians(a)) * 37, 48 + math.sin(math.radians(a)) * 37, 3.5, 3.5, (94, 240, 255))
        return p.outlined(2.4, False)
    return draw


GRASS, SAND, SNOW = (112, 176, 84), (218, 150, 82), (236, 246, 253)
ENVIRONMENTS = {
    "castle": dict(
        floor=slabs((171, 146, 106), (226, 201, 155)), top=tufts(GRASS, (132, 197, 96)),
        face=bricks((150, 120, 98), (176, 144, 116)), rim=((214, 191, 156), (184, 160, 128)),
        decor=[bush((78, 150, 74)), flowers, banner, rock((168, 162, 164))],
        outer=ground((96, 160, 76), [(108, 174, 84), (88, 150, 70)]),
        decal=[cracks((160, 132, 94, 210)), cracks((160, 132, 94, 210)), leaves([(126, 176, 84, 200), (204, 150, 70, 200)])],
        treasure=gem, base=base("round", (196, 176, 146))),
    "egypt": dict(
        floor=slabs((206, 170, 118), (250, 230, 188), 3), top=tufts(SAND, (230, 166, 96), 8, 9, 2.4),
        face=glyphs, rim=((246, 196, 122), (186, 120, 62)), decor=[palm, vase, obelisk, cactus],
        outer=ground((222, 176, 104), [(234, 192, 122), (208, 160, 92)], 12),
        decal=[sunmark, sunmark, cracks((176, 122, 68, 200))], treasure=scarab, base=base("square", (222, 172, 96))),
    "jungle": dict(
        floor=ground((168, 138, 96), [(180, 150, 106), (154, 126, 86), (142, 146, 88)], 18), top=leafy,
        face=mossy, rim=((112, 176, 84), (74, 134, 66)), decor=[fern, mushrooms, totem, bush((60, 146, 78), (255, 120, 170))],
        outer=ground((30, 84, 50), [(38, 98, 58), (24, 72, 44), (48, 112, 60)], 22),
        decal=[leaves([(92, 164, 70, 220), (60, 130, 62, 220)]), patches((120, 158, 78, 150)), leaves([(226, 170, 62, 210), (92, 164, 70, 220)])],
        treasure=idol, base=base("leaf", (96, 168, 78))),
    "ice": dict(
        floor=slabs((116, 162, 204), (166, 204, 234), 9, 2, .02), top=tufts(SNOW, (218, 235, 248), 7, 9, 3),
        face=icy, rim=((255, 255, 255), (196, 222, 242)), decor=[pine, snowman, crystals((112, 204, 244)), snow_mound],
        outer=ground((206, 228, 243), [(222, 239, 250), (192, 218, 238)], 12),
        decal=[cracks((126, 172, 212, 255)), patches((206, 230, 247, 255)), patches((206, 230, 247, 255))],
        treasure=frost, base=base("snow", (176, 214, 238))),
    "pirate": dict(
        floor=ground((244, 222, 168), [(236, 210, 152), (250, 232, 186)], 18), top=deck,
        face=planks, rim=((206, 146, 88), (160, 104, 62)), decor=[palm, barrel, anchor, flag], outer=sea,
        decal=[shells, shells, patches((226, 198, 138, 170))], treasure=chest, base=base("wheel", (176, 116, 66))),
    "space": dict(
        floor=metal, top=plating, face=hull, rim=((150, 156, 208), (100, 106, 156)),
        decor=[antenna, crate, beacon, capsule], outer=stars,
        decal=[markings, markings, patches((150, 164, 196, 120), 2)], treasure=core, base=base("octagon", (126, 136, 182))),
}


def build(name, env):
    random.seed(name)
    atlas = Image.new("RGBA", (T * 8, T * 5))

    def put(col, row, pen):
        atlas.paste(pen.done(), (col * T, row * T))
    for mask in range(16):
        put(mask % 8, mask // 8, wall(env, mask))
    for i in range(4):
        state = random.getstate()
        for shadow in (False, True):
            random.setstate(state)
            p = env["floor"](i)
            if shadow:
                p.im.alpha_composite(Image.new("RGBA", (T * S, 16 * S), (60, 40, 60, 95)))
            put(i + 4 * shadow, 2, p)
        put(i, 3, env["decor"][i]())
        put(i + 4, 3, env["outer"](i))
        put(i, 4, env["decal"][i % len(env["decal"])](i))
    put(4, 4, env["treasure"]())
    put(5, 4, env["base"]())
    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / f"{name}.png", optimize=True)


for key, value in ENVIRONMENTS.items():
    build(key, value)
