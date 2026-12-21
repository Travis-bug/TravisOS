#!/usr/bin/env python3
"""Draws the TravisOS artwork with cairo.

Outputs:
  layer/files/usr/local/share/travisos/grub-theme/background.png  (1440x900, boot menu)
  installer/splash.png                                            (800x600, installer menu)
Run from the repo root:  python3 assets/make-art.py
"""
import math
try:
    import cairocffi as cairo
except ImportError:
    import cairo

BG_TOP, BG_BOTTOM = (0.051, 0.067, 0.090), (0.020, 0.027, 0.039)   # #0d1117 -> #05070a
ACCENT = (0.345, 0.651, 1.0)                                       # #58a6ff
TEXT, DIM = (0.902, 0.929, 0.953), (0.545, 0.580, 0.620)


def backdrop(ctx, w, h):
    g = cairo.LinearGradient(0, 0, 0, h)
    g.add_color_stop_rgb(0, *BG_TOP)
    g.add_color_stop_rgb(1, *BG_BOTTOM)
    ctx.set_source(g)
    ctx.paint()
    # soft blue glow behind the wordmark
    r = cairo.RadialGradient(w / 2, h * 0.5, 0, w / 2, h * 0.5, w * 0.5)
    r.add_color_stop_rgba(0, *ACCENT, 0.16)
    r.add_color_stop_rgba(1, *ACCENT, 0.0)
    ctx.set_source(r)
    ctx.paint()


def logo_mark(ctx, cx, cy, s):
    """A rounded 'T' tile: the TravisOS mark."""
    ctx.save()
    ctx.translate(cx - s / 2, cy - s / 2)
    rad = s * 0.22
    ctx.new_sub_path()
    ctx.arc(s - rad, rad, rad, -math.pi / 2, 0)
    ctx.arc(s - rad, s - rad, rad, 0, math.pi / 2)
    ctx.arc(rad, s - rad, rad, math.pi / 2, math.pi)
    ctx.arc(rad, rad, rad, math.pi, 3 * math.pi / 2)
    ctx.close_path()
    ctx.set_source_rgb(*ACCENT)
    ctx.fill()
    ctx.set_source_rgb(*BG_TOP)
    ctx.rectangle(s * 0.22, s * 0.24, s * 0.56, s * 0.14)   # T bar
    ctx.rectangle(s * 0.43, s * 0.24, s * 0.14, s * 0.54)   # T stem
    ctx.fill()
    ctx.restore()


def centered(ctx, text, y, size, rgb, weight=cairo.FONT_WEIGHT_NORMAL, w=None):
    ctx.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, weight)
    ctx.set_font_size(size)
    xb, _, width, _, _, _ = ctx.text_extents(text)
    ctx.move_to((w - width) / 2 - xb, y)
    ctx.set_source_rgb(*rgb)
    ctx.show_text(text)


def wordmark(ctx, cx, y, size):
    ctx.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(size)
    a, b = "Travis", "OS"
    wa, wb = ctx.text_extents(a)[4], ctx.text_extents(b)[4]
    x = cx - (wa + wb) / 2
    ctx.move_to(x, y)
    ctx.set_source_rgb(*TEXT)
    ctx.show_text(a)
    ctx.set_source_rgb(*ACCENT)
    ctx.show_text(b)


def draw(path, w, h, subtitle, footer, top=0.0):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, w, h)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    backdrop(ctx, w, h)
    s = h * 0.085
    logo_mark(ctx, w / 2, h * (0.15 + top), s)
    wordmark(ctx, w / 2, h * (0.30 + top), h * 0.075)
    centered(ctx, subtitle, h * (0.355 + top), h * 0.024, DIM, w=w)
    if footer:
        centered(ctx, footer, h * 0.955, h * 0.019, DIM, w=w)
    surf.write_to_png(path)


draw("layer/files/usr/local/share/travisos/grub-theme/background.png", 1440, 900,
     "MacBook Air 2010 edition", "")
draw("installer/splash.png", 800, 600,
     "Installer  ·  MacBook Air 2010 edition",
     "Wi-Fi name, a username and a password are all it will ask for", top=0.33)
# selection bar for the boot menu theme (GRUB "styled box": 9 flat pieces)
for part in ["c", "n", "s", "e", "w", "ne", "nw", "se", "sw"]:
    piece = cairo.ImageSurface(cairo.FORMAT_ARGB32, 4, 4)
    pc = cairo.Context(piece)
    pc.set_source_rgb(0x1c / 255, 0x2b / 255, 0x40 / 255)
    pc.paint()
    piece.write_to_png(f"layer/files/usr/local/share/travisos/grub-theme/select_{part}.png")
print("art written")
