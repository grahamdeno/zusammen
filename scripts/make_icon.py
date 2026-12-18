#!/usr/bin/env python3
"""Draws the Zusammen app icon (rebuilt 2026-12-17, Graham approved): three nested bowls (white, white, gold) on a
deep plum gradient, one thicker line of heat, and a warm glow inside the gold bowl. The same image serves light and
dark; the final layered version for Icon Composer uses the same shapes. Usage: make_icon.py out.png"""
import math, sys
from PIL import Image, ImageDraw, ImageFilter
S, SS = 1024, 3
top, bottom = (120, 52, 125), (52, 20, 58)
white, gold, warm = (255, 255, 255), (222, 170, 72), (255, 168, 92)
def gradient():
    g = Image.new("RGB", (S*SS, S*SS))
    d = ImageDraw.Draw(g)
    for y in range(S*SS):
        t = y / (S*SS)
        d.line([(0, y), (S*SS, y)], fill=tuple(round(a+(b-a)*t) for a, b in zip(top, bottom)))
    return g.convert("RGBA")
img = gradient()
# warm glow inside the inner bowl, on its own soft layer
glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
cx, cy = 512*SS, 520*SS
for r, a in [(250, 40), (190, 70), (130, 110), (80, 150)]:
    gd.ellipse([cx-r*SS, cy-r*SS*0.7, cx+r*SS, cy+r*SS*0.9], fill=warm+(a,))
glow = glow.filter(ImageFilter.GaussianBlur(60*SS))
img = Image.alpha_composite(img, glow)
d = ImageDraw.Draw(img)
def arc(cx, cy, r, w, color):
    for t in range(0, 1441):
        a = math.pi * t / 1440
        x, y = cx + r*math.cos(a), cy + r*math.sin(a)
        rr = w/2
        d.ellipse([(x-rr)*SS, (y-rr)*SS, (x+rr)*SS, (y+rr)*SS], fill=color)
arc(512, 470, 318, 82, white + (255,))
arc(512, 470, 205, 82, white + (225,))
arc(512, 470, 94, 82, gold + (255,))
# one thicker rising line of heat, fading upward
heat = Image.new("RGBA", img.size, (0, 0, 0, 0))
hd = ImageDraw.Draw(heat)
for i in range(400):
    t = i / 399
    y = 372 - t * 190
    x = 512 + 26 * math.sin(t * math.pi * 1.6)
    a = int(255 * (1 - t) ** 1.2)
    r = 26 * SS
    hd.ellipse([x*SS-r, y*SS-r, x*SS+r, y*SS+r], fill=white + (a,))
img = Image.alpha_composite(img, heat)
img = img.resize((S, S), Image.LANCZOS).convert("RGB")
img.save(sys.argv[1])
