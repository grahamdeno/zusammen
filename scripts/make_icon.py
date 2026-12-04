#!/usr/bin/env python3
"""Draws the Zusammen app icon: three nested bowls with three lines of heat fading as they rise (2026-12-03).
Light: plum bowls and one gold inner bowl on lilac. Dark: white bowls and one gold inner bowl on deep plum.
Matches the 1024 master on the design canvas (docs/design-system/README.md). Usage: make_icon.py [out.png] [light|dark]"""
import math
import sys
from PIL import Image, ImageDraw

S, SS = 1024, 4  # draw at 4x, then downsample for smooth edges
plum, deep, lilac = (107, 46, 111), (78, 31, 82), (243, 232, 244)
white, gold = (255, 255, 255), (217, 164, 65)
variant = sys.argv[2] if len(sys.argv) > 2 else "light"


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


if variant == "dark":
    ground, cream, middle, inner = deep, white, white, gold
else:
    ground, cream, middle, inner = lilac, plum, mix(plum, lilac, 0.3), gold
gold, ember = middle, inner
img = Image.new("RGBA", (S * SS, S * SS), ground + (255,))
d = ImageDraw.Draw(img)


def stroke_path(points, width, color, alpha_at=None):
    w = width * SS
    for i, (x, y) in enumerate(points):
        a = 255 if alpha_at is None else int(255 * alpha_at(y))
        if a <= 0:
            continue
        layer_color = color + (a,)
        r = w / 2
        d.ellipse([x * SS - r, y * SS - r, x * SS + r, y * SS + r], fill=layer_color)


def arc(cx, cy, r, n=720):
    return [(cx + r * math.cos(math.pi * t / n), cy + r * math.sin(math.pi * t / n)) for t in range(n + 1)]


def cubic(p0, p1, p2, p3, n=240):
    pts = []
    for i in range(n + 1):
        t = i / n
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


for radius, color in [(300, cream), (205, gold), (110, ember)]:
    stroke_path(arc(512, 500, radius), 66, color)


def fade(y):  # full at y 412, 85% at 40% of the way up, gone at y 200
    t = (420 - y) / (420 - 200)
    if t <= 0:
        return 1.0
    if t >= 1:
        return 0.0
    return 1 - 0.15 * (t / 0.4) if t < 0.4 else 0.85 * (1 - (t - 0.4) / 0.6)


heat = Image.new("RGBA", img.size, (0, 0, 0, 0))
hd = ImageDraw.Draw(heat)
for x, top in [(448, 292), (512, 252), (576, 292)]:
    mid = (412 + top) / 2
    pts = cubic((x, 412), (x - 16, 412 - (412 - top) / 3), (x + 16, top + (412 - top) / 3), (x, top))
    for (px, py) in pts:
        r = 18 * SS
        hd.ellipse([px * SS - r, py * SS - r, px * SS + r, py * SS + r], fill=cream + (int(255 * fade(py)),))
img = Image.alpha_composite(img, heat)
img = img.resize((S, S), Image.LANCZOS).convert("RGB")
img.save(sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png", "PNG")
