#!/usr/bin/env python3
"""Genera el tileset provisional del castillo y los retratos. Requiere Pillow.

Uso: python3 tools/generate_art.py
"""
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
T, S = 96, 4  # tamaño de baldosa y sobremuestreo
random.seed(7)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def floor(shadow):
    im = Image.new("RGB", (T * S, T * S), (171, 146, 106))
    d = ImageDraw.Draw(im)
    g = 2 * S
    for x, y, w, h in random.choice([
        [(0, 0, 56, 44), (56, 0, 40, 44), (0, 44, 36, 52), (36, 44, 60, 52)],
        [(0, 0, 40, 50), (40, 0, 56, 50), (0, 50, 58, 46), (58, 50, 38, 46)],
        [(0, 0, 48, 48), (48, 0, 48, 48), (0, 48, 48, 48), (48, 48, 48, 48)],
    ]):
        c = shade((226, 201, 155), random.uniform(.95, 1.04))
        box = (x * S + g, y * S + g, (x + w) * S - g, (y + h) * S - g)
        d.rounded_rectangle(box, 7 * S, fill=shade(c, .9))
        d.rounded_rectangle((box[0], box[1], box[2], box[3] - 3 * S), 7 * S, fill=c)
    if shadow:
        ov = Image.new("RGBA", im.size)
        ImageDraw.Draw(ov).rectangle((0, 0, T * S, 16 * S), fill=(60, 40, 40, 95))
        im = Image.alpha_composite(im.convert("RGBA"), ov)
    return im.convert("RGB").resize((T, T), Image.LANCZOS)


def wall(mask):
    """mask: bits N,E,S,O encendidos cuando ese lado da a un pasillo."""
    im = Image.new("RGB", (T * S, T * S), (112, 176, 84))
    d = ImageDraw.Draw(im)
    for _ in range(9):  # matas de pasto sobre el muro
        x, y = random.randint(16, 78) * S, random.randint(16, 60) * S
        d.ellipse((x - 5 * S, y - 3 * S, x + 5 * S, y + 3 * S), fill=(132, 197, 96))
    line, ink = 5 * S, (46, 34, 42)
    e = T * S
    rim = 13 * S
    stone, lit = (184, 160, 128), (214, 191, 156)
    if mask & 1:
        d.rectangle((0, 0, e, rim), fill=lit)
    if mask & 8:
        d.rectangle((0, 0, rim, e), fill=lit)
    if mask & 2:
        d.rectangle((e - rim, 0, e, e), fill=stone)
    if mask & 4:  # cara frontal de ladrillos
        top = 54 * S
        d.rectangle((0, top - 11 * S, e, top), fill=lit)
        d.rectangle((0, top, e, e), fill=(150, 120, 98))
        for row in range(2):
            y = top + row * 21 * S
            off = 0 if row % 2 else 24
            for x in range(-48 + off, 96, 48):
                d.rounded_rectangle((x * S + 2 * S, y + 2 * S, (x + 48) * S - 2 * S, y + 19 * S), 4 * S,
                                    fill=shade((176, 144, 116), random.uniform(.94, 1.06)))
        d.line((0, top, e, top), fill=ink, width=3 * S)
        d.rectangle((0, e - line, e, e), fill=ink)
    if mask & 1:
        d.rectangle((0, 0, e, line), fill=ink)
    if mask & 8:
        d.rectangle((0, 0, line, e), fill=ink)
    if mask & 2:
        d.rectangle((e - line, 0, e, e), fill=ink)
    return im.resize((T, T), Image.LANCZOS)


atlas = Image.new("RGB", (T * 8, T * 3))
for m in range(16):
    atlas.paste(wall(m), (m % 8 * T, m // 8 * T))
for i in range(8):
    atlas.paste(floor(i >= 4), (i * T, 2 * T))
atlas.save(ROOT / "assets/tilesets/castle.png")

# Retratos circulares tomados del arte de referencia: centro y radio.
art = Image.open(ROOT / "assets/source/referencia_original.png").convert("RGBA")
for name, (x, y, r) in {"max": (1172, 754, 98), "flash": (1001, 780, 50), "zorro": (1398, 784, 52)}.items():
    p = art.crop((x - r, y - r, x + r, y + r)).resize((640, 640), Image.LANCZOS)
    k = Image.new("L", (640, 640))
    ImageDraw.Draw(k).ellipse((8, 8, 631, 631), fill=255)
    p.putalpha(k)
    p.resize((160, 160), Image.LANCZOS).save(ROOT / f"assets/characters/{name}_portrait.png")
