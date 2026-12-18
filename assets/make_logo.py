"""Draws the Trice logo and every file made from it.

The logo is a lowercase t drawn as the crosshair pointer you drag with: three
equal arms, and the fourth runs on into the t's hook.

It is described once, as a short list of shapes on a 512 x 512 grid. The same
list is written out as an SVG and drawn as PNGs, so the two always match.

    python make_logo.py

writes, next to this file: logo.svg, logo-512.png, logo-256.png, logo-64.png,
trice.ico (16 to 256 px), wordmark-light.png, wordmark-dark.png and sheet.png
(an overview of all of them).
"""
import os

from PIL import Image, ImageDraw, ImageFont

GRID = 512
TILE = "#1F1F1F"     # the tool's own bar colour
INK = "#F2F2F2"
FONT = "C:/Windows/Fonts/seguisb.ttf"   # Segoe UI Semibold, the tool's own typeface
HERE = os.path.dirname(os.path.abspath(__file__))

# A path is a list of ("M", x, y), ("L", x, y) and ("Q", cx, cy, x, y) steps,
# drawn as a stroke with round ends and joins.
STROKE = 46
STEM = [("M", 253, 112), ("L", 253, 316), ("Q", 253, 392, 329, 392), ("L", 355, 392)]
BAR = [("M", 157, 208), ("L", 349, 208)]


def shapes(tile=TILE, ink=INK):
    """The logo: a rounded tile (or none) and the two strokes of the t."""
    out = []
    if tile:
        out.append(("rrect", 0, 0, GRID, GRID, 116, tile))
    out.append(("path", STEM, ink, STROKE))
    out.append(("path", BAR, ink, STROKE))
    return out


def to_svg(items):
    out = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d">' % (GRID, GRID)]
    for s in items:
        if s[0] == "rrect":
            _, x0, y0, x1, y1, r, fill = s
            out.append('  <rect x="%g" y="%g" width="%g" height="%g" rx="%g" fill="%s"/>' % (x0, y0, x1 - x0, y1 - y0, r, fill))
        else:
            _, steps, stroke, width = s
            d = " ".join("%s%s" % (st[0], " ".join("%g" % v for v in st[1:])) for st in steps)
            out.append('  <path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"/>'
                       % (d, stroke, width))
    out.append("</svg>")
    return "\n".join(out) + "\n"


def flatten(steps):
    """Turns a path into a list of points, curves cut into short lines."""
    pts = []
    for st in steps:
        if st[0] in ("M", "L"):
            pts.append((st[1], st[2]))
        else:
            x0, y0 = pts[-1]
            _, cx, cy, x1, y1 = st
            for i in range(1, 25):
                t = i / 24
                pts.append(((1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1,
                            (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1))
    return pts


def render(items, size):
    """Draws the shapes at size x size pixels, smoothed by drawing 8x larger."""
    big = max(size * 8, 512)
    k = big / GRID
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for s in items:
        if s[0] == "rrect":
            _, x0, y0, x1, y1, r, fill = s
            draw.rounded_rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], radius=r * k, fill=fill)
        else:
            _, steps, stroke, width = s
            pts = [(x * k, y * k) for x, y in flatten(steps)]
            half = width * k / 2
            draw.line(pts, fill=stroke, width=round(width * k))
            for x, y in pts:
                draw.ellipse([x - half, y - half, x + half, y + half], fill=stroke)
    return img.resize((size, size), Image.LANCZOS)


def wordmark(background, text_colour, icon=96):
    """The tile with the name beside it."""
    font = ImageFont.truetype(FONT, round(icon * 0.62))
    left, top, right, bottom = font.getbbox("Trice")
    gap, pad = round(icon * 0.28), round(icon * 0.33)
    img = Image.new("RGB", (pad + icon + gap + (right - left) + pad, icon + 2 * pad), background)
    mark = render(shapes(), icon)
    img.paste(mark, (pad, pad), mark)
    # centre the letters' height (not the font's line box) on the tile
    ImageDraw.Draw(img).text((pad + icon + gap - left, pad + (icon - (bottom - top)) // 2 - top), "Trice",
                             fill=text_colour, font=font)
    return img


def sheet():
    """One picture of everything: the icon, small sizes, and the wordmarks."""
    img = Image.new("RGB", (1000, 470), "#FFFFFF")
    draw = ImageDraw.Draw(img)
    small = ImageFont.truetype(FONT, 13)
    big = render(shapes(), 256)
    img.paste(big, (40, 40), big)
    # how it reads small, on a light and a dark taskbar
    for row, (bg, fg) in enumerate([("#F3F3F3", "#555555"), ("#202020", "#BBBBBB")]):
        y = 330 + row * 60
        draw.rounded_rectangle([40, y, 296, y + 48], radius=8, fill=bg)
        cx = 56
        for size in (32, 24, 20, 16):
            icon = render(shapes(), size)
            img.paste(icon, (cx, y + (48 - size) // 2), icon)
            cx += size + 20
        draw.text((228, y + 16), "32-16 px", fill=fg, font=small)
    light = wordmark("#FFFFFF", "#1F1F1F")
    dark = wordmark("#1F1F1F", "#F2F2F2")
    draw.rounded_rectangle([360, 40, 960, 220], radius=12, outline="#DDDDDD")
    img.paste(light, (360 + (600 - light.width) // 2, 40 + (180 - light.height) // 2))
    draw.rounded_rectangle([360, 250, 960, 430], radius=12, fill="#1F1F1F")
    # on the tool's own dark colour the tile disappears and the t stands alone
    img.paste(dark, (360 + (600 - dark.width) // 2, 250 + (180 - dark.height) // 2))
    return img


def main():
    with open(os.path.join(HERE, "logo.svg"), "w", encoding="utf-8") as f:
        f.write(to_svg(shapes()))
    for size in (512, 256, 64):
        render(shapes(), size).save(os.path.join(HERE, "logo-%d.png" % size))
    sizes = [16, 20, 24, 32, 40, 48, 64, 256]
    icons = [render(shapes(), s) for s in sizes]
    icons[-1].save(os.path.join(HERE, "trice.ico"), format="ICO",
                   sizes=[(s, s) for s in sizes], append_images=icons[:-1])
    wordmark("#FFFFFF", "#1F1F1F").save(os.path.join(HERE, "wordmark-light.png"))
    wordmark("#1F1F1F", "#F2F2F2").save(os.path.join(HERE, "wordmark-dark.png"))
    sheet().save(os.path.join(HERE, "sheet.png"))


if __name__ == "__main__":
    main()
