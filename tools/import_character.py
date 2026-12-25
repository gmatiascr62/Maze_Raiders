#!/usr/bin/env python3
"""Convierte una lámina de 3 vistas (frente, perfil derecho, espalda) en el sprite
y el retrato de un personaje. Requiere Pillow y NumPy.

Uso: python3 tools/import_character.py <id> [lámina]
Sin lámina usa assets/source/<id>.png. Fondo transparente o magenta #FF00FF.
"""
import re
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CELL_W, CELL_H, BODY_H = 320, 232, 224
BOOT_CUT = 0.81  # altura a la que empiezan las botas
LEG_OVERLAP = 14  # píxeles de pierna que quedan ocultos detrás del cuerpo
HEAD_SHARE = 0.56  # parte superior del cuerpo que entra en el retrato


def split_boots(cell):
    """Separa las botas: lo que, bajo el corte, está unido al borde inferior.
    Manos, alas y colas que cuelgan más abajo del corte quedan con el cuerpo."""
    data = np.asarray(cell).copy()
    cut = round(CELL_H - BODY_H * (1 - BOOT_CUT))
    boots = np.zeros(data.shape[:2], bool)
    filled = data[..., 3] > 40
    stack = [(y, x) for y in range(CELL_H - 8, CELL_H) for x in range(CELL_W) if filled[y, x]]
    while stack:
        y, x = stack.pop()
        if not (cut <= y < CELL_H and 0 <= x < CELL_W) or boots[y, x] or not filled[y, x]:
            continue
        boots[y, x] = True
        stack += [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)]
    # Borde suavizado de las botas.
    grown = boots.copy()
    grown[cut:, 1:] |= boots[cut:, :-1]
    grown[cut:, :-1] |= boots[cut:, 1:]
    grown[1:] |= boots[:-1]
    grown[cut + 1:] |= boots[cut:-1]
    body = data.copy()
    keep = grown.copy()
    keep[:cut + 2] = False
    body[keep] = 0
    legs = grown.copy()
    legs[cut - LEG_OVERLAP:cut] |= boots[cut]
    data[~legs] = 0
    return Image.fromarray(body), Image.fromarray(data)


cid = sys.argv[1]
source = ROOT / f"assets/source/{cid}.png"
if len(sys.argv) > 2:
    shutil.copyfile(sys.argv[2], source)
px = np.asarray(Image.open(source).convert("RGBA")).astype(float)
if (px[..., 3] > 250).all():
    rgb = px[..., :3]
    key = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]
    px[..., 3] = np.clip((200 - key) / 120, 0, 1) * 255
# Algunas herramientas exportan zonas opacas con 90-99% de alfa y ruido en el fondo.
px[..., 3] = np.clip((px[..., 3] - 24) / (225 - 24), 0, 1) * 255
solid = px[..., 3] > 60
image = Image.fromarray(px.astype("uint8"))

columns = np.append(solid.sum(0) > 2, False)
views, start = [], None
for x, filled in enumerate(columns):
    if filled and start is None:
        start = x
    elif not filled and start is not None:
        if x - start > image.width * 0.05:
            rows = np.where(solid[:, start:x].sum(1) > 2)[0]
            views.append((start, rows[0], x, rows[-1] + 1))
        start = None
if len(views) != 3:
    sys.exit(f"{cid}: se esperaban 3 vistas separadas y se encontraron {len(views)}")


def middle(box, top, bottom):
    """Centro horizontal de lo dibujado entre dos alturas (0 arriba, 1 abajo)."""
    x0, y0, x1, y1 = box
    rows = solid[y0 + int((y1 - y0) * top):y0 + int((y1 - y0) * bottom), x0:x1]
    cols = np.where(rows.any(0))[0]
    return (cols[0] + cols[-1]) / 2


# Se centra por las botas: colas y capas no deben correr el cuerpo.
feet = [middle(v, 0.95, 1.0) for v in views]
reach = max(max(f, v[2] - v[0] - f) for f, v in zip(feet, views))
scale = min(BODY_H / max(v[3] - v[1] for v in views), CELL_W / 2 / reach)
sheet = Image.new("RGBA", (CELL_W * 3, CELL_H * 2))  # fila 0: cuerpo; fila 1: botas
for i, box in enumerate(views):
    view = image.crop(box)
    view = view.resize((round(view.width * scale), round(view.height * scale)), Image.LANCZOS)
    cell = Image.new("RGBA", (CELL_W, CELL_H))
    cell.paste(view, (round(CELL_W / 2 - feet[i] * scale), CELL_H - view.height))
    for row, part in enumerate(split_boots(cell)):
        sheet.paste(part, (i * CELL_W, row * CELL_H))
sheet.save(ROOT / f"assets/characters/{cid}_sheet.png")

clothes = re.search(r"clothes = Color\(([^)]*)\)", (ROOT / f"data/characters/{cid}.tres").read_text())
tint = [float(v) * 255 for v in clothes.group(1).split(",")[:3]]
light = tuple(int(c * 0.3 + o * 0.7) for c, o in zip(tint, (207, 232, 255)))
x0, y0, x1, y1 = views[0]
side = (y1 - y0) * HEAD_SHARE * 1.12
cx, top = x0 + middle(views[0], 0.0, 0.35), y0 - side * 0.05
head = image.crop((round(cx - side / 2), round(top), round(cx + side / 2), round(top + side))).resize((640, 640), Image.LANCZOS)
mask = Image.new("L", (640, 640))
ImageDraw.Draw(mask).ellipse((8, 8, 631, 631), fill=255)
portrait = Image.new("RGBA", (640, 640), light + (255,))
portrait.alpha_composite(head)
portrait.putalpha(mask)
portrait.resize((160, 160), Image.LANCZOS).save(ROOT / f"assets/characters/{cid}_portrait.png")
print(f"{cid}: listo")
