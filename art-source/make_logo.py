# Siobi Combat Text's logo, in the house style (dark tile, bronze rim, one motif): what it looks
# like in game, an enemy nameplate with outlined numbers bursting off it. Original artwork.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house import *
from PIL import ImageFont

BOLD = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"

def number(img, text, cx, cy, size, fill, glow=None, stroke=None):
    f = ImageFont.truetype(BOLD, size)
    sw = stroke or max(6, size // 9)
    if glow:
        img = Image.alpha_composite(img, glow_layer(
            lambda d, c: d.text((cx, cy), text, font=f, fill=c, anchor="mm", stroke_width=sw, stroke_fill=c), glow, size // 4, 1.2))
    d = ImageDraw.Draw(img)
    # soft drop shadow, then the black outline the game draws ("OUTLINE")
    d.text((cx, cy), text, font=f, fill=fill, anchor="mm", stroke_width=sw, stroke_fill=(8, 6, 4, 255))
    return img

def trail(img, pts, color):
    # the path a number took: fading dots
    d = ImageDraw.Draw(img)
    for i, (x, y) in enumerate(pts):
        a = int(40 + 150 * i / max(1, len(pts) - 1)); r = 5 + 5 * i / max(1, len(pts) - 1)
        d.ellipse([x - r, y - r, x + r, y + r], fill=color + (a,))
    return img

def radial_disc(r, inner, outer, hx=0.4, hy=0.35):
    # a disc lit from the top left
    size = 2 * r
    im = radial(size, inner, outer, center=(size * hx, size * hy), radius=size * 0.75).convert("RGBA")
    m = Image.new("L", (size, size), 0); ImageDraw.Draw(m).ellipse([0, 0, size - 1, size - 1], fill=255)
    im.putalpha(m)
    return im

def medallion(img, cx, cy, r):
    # the Siobi mark (as on Siobi Minimap's logo): gold ring, navy face, gold serif S
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([cx - r + 6, cy - r + 12, cx + r + 6, cy + r + 12], fill=(0, 0, 0, 170))
    img = Image.alpha_composite(img, sh.filter(ImageFilter.GaussianBlur(10)))
    img.alpha_composite(radial_disc(r, (255, 236, 160), (150, 104, 22)), (cx - r, cy - r))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(100, 68, 14, 255), width=6)
    ri = int(r * 0.76)
    img.alpha_composite(radial_disc(ri, (58, 86, 150), (24, 38, 82), 0.5, 0.4), (cx - ri, cy - ri))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - ri, cy - ri, cx + ri, cy + ri], outline=(244, 210, 122, 255), width=7)
    f = ImageFont.truetype(BOLD, int(r * 1.45))
    # the S in gold: a gradient through the letter's shape
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).text((cx, cy + r * 0.04), "S", font=f, fill=255, anchor="mm")
    gold = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(gold)
    for y in range(cy - r, cy + r):
        t = (y - (cy - r)) / (2 * r)
        c = tuple(int(a + (b - a) * t) for a, b in zip((255, 232, 150), (196, 134, 30)))
        gd.line([cx - r, y, cx + r, y], fill=c + (255,))
    ImageDraw.Draw(img).text((cx, cy + r * 0.04), "S", font=f, fill=(42, 26, 2, 255), anchor="mm", stroke_width=6, stroke_fill=(42, 26, 2, 255))
    img.paste(gold, (0, 0), m)
    return img

def sct():
    img, mask = tile((48, 34, 30), (12, 9, 10))
    # the nameplate: red health bar, dark frame, a little missing health
    bar = [300, 712, 830, 790]
    img = Image.alpha_composite(img, glow_layer(lambda d, c: d.rounded_rectangle(bar, radius=14, fill=c), (255, 40, 30, 255), 30, 0.7))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([bar[0] - 12, bar[1] - 12, bar[2] + 12, bar[3] + 12], radius=20, fill=(10, 8, 8, 255), outline=BRONZE + (255,), width=8)
    fill_to = 690
    d.rectangle([bar[0], bar[1], fill_to, bar[3]], fill=(200, 26, 20, 255))
    d.rectangle([bar[0], bar[1], fill_to, bar[1] + 22], fill=(240, 80, 64, 255))
    d.rectangle([fill_to, bar[1], bar[2], bar[3]], fill=(48, 14, 12, 255))
    # the name over it
    nf = ImageFont.truetype(BOLD, 52)
    d.text((565, 668), "Enemy", font=nf, fill=(255, 210, 80, 255), anchor="mm", stroke_width=4, stroke_fill=(0, 0, 0, 255))

    # trails, then the numbers: a fountain hit to the left, a heal-ish green to the right, the crit up top
    img = trail(img, [(470, 640), (420, 590), (370, 540), (318, 490)], (255, 224, 60))
    img = trail(img, [(560, 640), (612, 600), (660, 555), (705, 505)], (255, 140, 40))
    img = number(img, "1234", 300, 452, 124, (255, 226, 60, 255))
    img = number(img, "862", 736, 470, 116, (255, 150, 40, 255))
    img = number(img, "4321", 512, 260, 230, (255, 196, 70, 255), glow=(255, 120, 20, 255))
    # crit sparks
    d = ImageDraw.Draw(img)
    for (x1, y1, x2, y2) in [(200, 175, 245, 205), (824, 175, 779, 205), (512, 98, 512, 132), (250, 330, 205, 345), (774, 330, 819, 345)]:
        d.line([x1, y1, x2, y2], fill=(255, 236, 160, 230), width=12)
    img = medallion(img, 232, 751, 112)
    return finish(img, mask, "SCT")

im = sct()
im.save("Logo-1024.png")
im.resize((400, 400), Image.LANCZOS).save("Logo-400.png")
