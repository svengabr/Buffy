"""Draws BuffY's logo: a checklist card (green check, yellow mark, red cross) with an elixir vial in front of it.
Own artwork, no game assets (CurseForge forbids those in logos).

    python tools/make_logo.py        -> media/logo.png (512 x 512)

Drawn at 4x and scaled down for smooth edges. Needs Pillow.
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 2048          # drawing size
OUT = 512         # logo size

GOLD = (222, 178, 92)
GOLD_DARK = (150, 110, 48)
GREEN = (74, 214, 96)
YELLOW = (250, 204, 64)
RED = (226, 66, 58)


def background():
    img = Image.new("RGBA", (S, S))
    px = img.load()
    cx, cy = S * 0.42, S * 0.38
    top, bottom = (58, 34, 92), (14, 9, 24)
    for y in range(S):
        for x in range(0, S, 2):
            d = min(1.0, math.hypot(x - cx, y - cy) / (S * 0.85))
            c = tuple(int(top[i] + (bottom[i] - top[i]) * d) for i in range(3)) + (255,)
            px[x, y] = c
            if x + 1 < S:
                px[x + 1, y] = c
    draw = ImageDraw.Draw(img)
    rnd = random.Random(7)
    for _ in range(140):  # faint stars
        x, y, r = rnd.randrange(S), rnd.randrange(S), rnd.choice((3, 4, 5, 7))
        a = rnd.randrange(60, 170)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=(255, 240, 220, a))
    return img


def rounded(draw, box, radius, fill=None, outline=None, width=0):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def check(draw, cx, cy, size, color, width):
    pts = [(cx - size * 0.5, cy), (cx - size * 0.12, cy + size * 0.38), (cx + size * 0.55, cy - size * 0.42)]
    draw.line(pts, fill=color, width=width, joint="curve")
    for p in (pts[0], pts[2]):
        draw.ellipse((p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2), fill=color)


def cross(draw, cx, cy, size, color, width):
    h = size * 0.42
    for a, b in (((cx - h, cy - h), (cx + h, cy + h)), ((cx - h, cy + h), (cx + h, cy - h))):
        draw.line((a, b), fill=color, width=width)
        for p in (a, b):
            draw.ellipse((p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2), fill=color)


def card(img):
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((300, 470, 1330, 1770), radius=90, fill=(0, 0, 0, 170))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(40)))
    draw = ImageDraw.Draw(img)
    box = (270, 420, 1300, 1720)
    rounded(draw, box, 90, fill=(43, 31, 24, 255))
    rounded(draw, (box[0] + 22, box[1] + 22, box[2] - 22, box[3] - 22), 72, fill=(58, 42, 30, 255))
    rounded(draw, box, 90, outline=GOLD, width=26)
    rounded(draw, (box[0] + 40, box[1] + 40, box[2] - 40, box[3] - 40), 60, outline=GOLD_DARK, width=8)
    rows = [(GREEN, "check"), (YELLOW, "dot"), (RED, "cross")]
    for i, (color, mark) in enumerate(rows):
        y = 680 + i * 360
        if mark == "check":
            check(draw, 470, y, 190, color, 58)
        elif mark == "cross":
            cross(draw, 470, y, 170, color, 54)
        else:
            draw.ellipse((470 - 62, y - 62, 470 + 62, y + 62), fill=color)
        # an item slot and its name line
        rounded(draw, (620, y - 92, 804, y + 92), 26, fill=(24, 17, 13, 255), outline=GOLD_DARK, width=10)
        rounded(draw, (650, y - 62, 774, y + 62), 16, fill=(color[0] // 3 + 30, color[1] // 3 + 30, color[2] // 3 + 30, 255))
        rounded(draw, (850, y - 26, 1180 - i * 90, y + 26), 26, fill=(196, 170, 130, 220))


def vial(img):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx = 1480
    body = (1110, 980, 1850, 1840)       # round-bottomed flask body
    neck = (1385, 470, 1575, 1010)
    # glow behind
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((1040, 900, 1920, 1920), fill=(255, 170, 60, 120))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(90)))
    # glass
    glass = (225, 235, 255, 70)
    draw.ellipse(body, fill=glass)
    draw.rectangle(neck, fill=glass)
    # liquid: lower part of the body, amber to orange
    liquid = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(liquid)
    for y in range(1230, 1841):
        t = (y - 1230) / 610
        col = (int(255 - 40 * t), int(196 - 110 * t), int(70 - 40 * t), 255)
        ld.line((1100, y, 1860, y), fill=col)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((body[0] + 30, body[1] + 30, body[2] - 30, body[3] - 30), fill=255)
    cut = Image.new("L", (S, S), 0)
    ImageDraw.Draw(cut).rectangle((0, 1230, S, S), fill=255)
    from PIL import ImageChops
    liquid.putalpha(ImageChops.multiply(mask, cut))
    layer.alpha_composite(liquid)
    draw = ImageDraw.Draw(layer)
    # liquid surface
    draw.ellipse((1175, 1198, 1785, 1262), fill=(255, 222, 120, 255))
    # bubbles
    for bx, by, r in ((1360, 1440, 34), (1580, 1360, 24), (1480, 1600, 44), (1650, 1540, 18), (1300, 1640, 20)):
        draw.ellipse((bx - r, by - r, bx + r, by + r), outline=(255, 245, 210, 200), width=8)
    # glass outline and highlight
    draw.ellipse(body, outline=(240, 246, 255, 235), width=24)
    draw.rectangle(neck, outline=(240, 246, 255, 235), width=22)
    draw.rectangle((neck[0] + 11, body[1] - 10, neck[2] - 11, body[1] + 60), fill=glass)  # open the neck into the body
    draw.arc((body[0] + 80, body[1] + 90, body[2] - 80, body[3] - 80), 200, 255, fill=(255, 255, 255, 200), width=30)
    draw.line((neck[0] + 50, neck[1] + 70, neck[0] + 50, neck[3] - 40), fill=(255, 255, 255, 160), width=22)
    # lip and cork
    rounded(draw, (1350, 430, 1610, 510), 30, fill=(240, 246, 255, 240))
    rounded(draw, (1400, 300, 1560, 450), 34, fill=(150, 96, 52, 255), outline=(98, 60, 30, 255), width=12)
    draw.line((1420, 350, 1540, 350), fill=(120, 76, 40, 255), width=10)
    img.alpha_composite(layer)


def sparkle(img, cx, cy, size):
    draw = ImageDraw.Draw(img)
    pts = []
    for i in range(8):
        a = math.pi / 4 * i
        r = size if i % 2 == 0 else size * 0.22
        pts.append((cx + r * math.cos(a - math.pi / 2), cy + r * math.sin(a - math.pi / 2)))
    draw.polygon(pts, fill=(255, 236, 170, 255))


def frame(img):
    draw = ImageDraw.Draw(img)
    rounded(draw, (40, 40, S - 40, S - 40), 220, outline=GOLD, width=34)
    rounded(draw, (96, 96, S - 96, S - 96), 180, outline=(*GOLD_DARK, 160), width=10)


def main():
    img = background()
    card(img)
    vial(img)
    sparkle(img, 1790, 420, 110)
    sparkle(img, 1900, 620, 55)
    frame(img)
    # round the outer corners
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=260, fill=255)
    img.putalpha(mask)
    os.makedirs(os.path.join(ROOT, "media"), exist_ok=True)
    out = os.path.join(ROOT, "media", "logo.png")
    img.resize((OUT, OUT), Image.LANCZOS).save(out)
    print(out)


if __name__ == "__main__":
    main()
