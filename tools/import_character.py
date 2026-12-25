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
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
CELL_W, CELL_H, BODY_H = 320, 232, 224
BOOT_CUT = 0.81  # altura a la que empiezan las botas
LEG_OVERLAP = 14  # píxeles de pierna que quedan ocultos detrás del cuerpo
HEAD_SHARE = 0.56  # parte superior del cuerpo que entra en el retrato


def label(mask):
    """Lista de componentes conectados de una máscara, como arreglos (y, x)."""
    left, parts = mask.copy(), []
    for y, x in zip(*np.where(mask)):
        if not left[y, x]:
            continue
        left[y, x] = False
        stack, part = [(y, x)], []
        while stack:
            a, b = stack.pop()
            part.append((a, b))
            for c, d in ((a - 1, b), (a + 1, b), (a, b - 1), (a, b + 1)):
                if 0 <= c < mask.shape[0] and 0 <= d < mask.shape[1] and left[c, d]:
                    left[c, d] = False
                    stack.append((c, d))
        parts.append(np.array(part))
    return parts


def hanging(mask, rgb, height):
    """De perfil: colas, alas y manos que cuelgan junto a las botas, o sea zonas de color
    que se salen de las suelas hacia atrás, con su contorno. Adelante asoma la otra bota."""
    margin, sole = round(height * 0.016), max(3, round(height * 0.03))
    soles = np.where(mask[-sole:].any(0))[0]
    out = np.zeros_like(mask)
    for part in label(mask & (rgb.max(2) > 58)):
        if part[:, 0].max() >= len(mask) - sole:
            continue
        if part[:, 1].min() < soles[0] - margin:
            out[part[:, 0], part[:, 1]] = True
    grown = Image.fromarray(out).convert("L").filter(ImageFilter.MaxFilter(margin * 2 + 1))
    return mask & (np.asarray(grown) > 0)


def draped(data, cut):
    """De frente y de espaldas: colas y ropa que cuelgan por delante de las botas. Son
    zonas de color que no llegan a la suela y que tapan el hueco entre las dos botas o
    se salen de su ancho. Devuelve su máscara, con contorno."""
    solid = data[..., 3] > 40
    soles = np.where(solid[-6:].any(0))[0]
    step = np.diff(soles).argmax()
    gap = (soles[step] + soles[step + 1]) // 2
    out, rest = np.zeros_like(solid), np.zeros_like(solid)
    for part in label(solid & (data[..., :3].max(2) > 40)):
        y, x = part[:, 0], part[:, 1]
        if y.max() < cut:
            continue
        outside = x.min() < soles[0] - 4 or x.max() > soles[-1] + 4
        between = ((x == gap) & (y > cut + 6)).any()
        hangs = y.max() < CELL_H - 12 and (outside or between)
        (out if hangs else rest)[y, x] = True

    def grow(mask, size):
        return np.asarray(Image.fromarray(mask).convert("L").filter(ImageFilter.MaxFilter(size))) > 0

    # El contorno compartido queda con la cola; los restos sueltos de línea también.
    return grow(out, 7) & ~rest | grow(out, 21) & ~grow(rest, 9)


def split_boots(cell, profile):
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
    whole = boots.copy()
    boots &= ~(hanging(boots, data[..., :3], BODY_H) if profile else draped(data, cut))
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
    # La bota sigue un poco por detrás de lo que le cuelga delante: al dar el paso no
    # debe quedar una rendija.
    for x in range(CELL_W if not profile else 0):
        for y in range(CELL_H - 2, cut, -1):
            if boots[y, x] and whole[y - 1, x] and not boots[y - 1, x]:
                top = max(cut, y - 6)
                hole = ~boots[top:y, x] & whole[top:y, x]
                data[top:y, x][hole] = data[min(y + 2, CELL_H - 1), x]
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


def near_leg(box):
    """Pierna más cercana del perfil, sola, para animar el paso. La bota de atrás
    asoma por delante: se descartan sus zonas de color, que el contorno separa, y se
    conserva solo la tinta pegada a lo que queda. Devuelve la imagen y su eje."""
    x0, y0, x1, y1 = box
    height = y1 - y0
    cut = round(height * BOOT_CUT)
    data = np.asarray(image.crop(box)).copy()
    legs = data[cut:]
    filled = legs[..., 3] > 60
    # Solo lo unido al suelo: fuera colas y manos.
    ground = [p for p in label(filled) if p[:, 0].max() >= len(legs) - height * 0.03]
    filled = np.zeros_like(filled)
    for part in ground:
        filled[part[:, 0], part[:, 1]] = True
    filled &= ~hanging(filled, legs[..., :3], height)
    toe = np.where(filled[-max(3, round(height * 0.012)):].any(0))[0].max()
    colored = filled & (legs[..., :3].max(2) > 24)
    keep = np.zeros_like(filled)
    parts = [p for p in label(colored) if len(p) > height * 0.05]
    # La suela cercana es la zona de color más baja: marca hasta dónde llega la bota.
    lowest = max(p[:, 0].max() for p in parts)
    toe = max([toe] + [p[:, 1].max() for p in parts if p[:, 0].max() >= lowest - height * 0.003])
    near = [p for p in parts if p[:, 1].max() <= toe + height * 0.006]
    for part in near:
        keep[part[:, 0], part[:, 1]] = True
    ink = round(height * 0.016) * 2 + 1
    keep = np.asarray(Image.fromarray(keep).convert("L").filter(ImageFilter.MaxFilter(ink))) > 0
    # Si no asoma otra bota, la pierna ya está sola y no hay nada que quitar.
    legs[~(filled if len(near) == len(parts) else keep & filled)] = 0
    # Por encima del corte solo asoma al girar: se prolonga la tela, sin manos.
    data[:cut] = 0
    rise = round(height * LEG_OVERLAP / BODY_H)
    for part in label(legs[..., 3] > 0):
        if len(part) < height:
            legs[part[:, 0], part[:, 1]] = 0
    hem = round(height * 0.05)
    cloth = (legs[:hem, :, :3].max(2) > 24) & (legs[:hem, :, 3] > 200)
    # La primera fila casi sin contorno: más abajo ya puede ser el puño o la media.
    share = cloth.sum(1) / np.maximum(1, (legs[:hem, :, 3] > 200).sum(1))
    data[cut - rise:cut] = legs[(share >= share.max() * 0.93).argmax()]
    ankle = np.where((legs[2:round(height * 0.06), :, 3] > 60).any(0))[0]
    return Image.fromarray(data), (ankle[0] + ankle[-1]) / 2


# Se centra por las botas (de perfil, por la pierna): colas, capas y punteras no
# deben correr el cuerpo.
feet = [middle(v, 0.95, 1.0) for v in views]
leg, feet[1] = near_leg(views[1])
reach = max(max(f, v[2] - v[0] - f) for f, v in zip(feet, views))
scale = min(BODY_H / max(v[3] - v[1] for v in views), CELL_W / 2 / reach)
# Fila 0: cuerpo; fila 1: botas y, en la cuarta columna, la pierna suelta del perfil.
sheet = Image.new("RGBA", (CELL_W * 4, CELL_H * 2))
for i, box in enumerate(views):
    view = image.crop(box)
    view = view.resize((round(view.width * scale), round(view.height * scale)), Image.LANCZOS)
    cell = Image.new("RGBA", (CELL_W, CELL_H))
    cell.paste(view, (round(CELL_W / 2 - feet[i] * scale), CELL_H - view.height))
    for row, part in enumerate(split_boots(cell, i == 1)):
        sheet.paste(part, (i * CELL_W, row * CELL_H))
leg = leg.resize((round(leg.width * scale), round(leg.height * scale)), Image.LANCZOS)
sheet.paste(leg, (CELL_W * 3 + round(CELL_W / 2 - feet[1] * scale), CELL_H * 2 - leg.height))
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
