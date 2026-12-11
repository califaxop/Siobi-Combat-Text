# Draws the four addon logos (original artwork) at 1024 px, then scales down.
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import math, os

S = 1024
OUT = os.path.dirname(os.path.abspath(__file__))
BRONZE = (166, 125, 69)
BRONZE_HI = (222, 182, 112)

def radial(size, inner, outer, center=None, radius=None):
    cx, cy = center or (size / 2, size / 2)
    r = radius or size * 0.7
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = min(1, math.hypot(x - cx, y - cy) / r)
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(3))
    return img

def tile(inner=(40, 46, 62), outer=(10, 12, 18)):
    """Dark rounded tile with a bronze rim - the shared look."""
    base = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bg = radial(S, inner, outer).convert("RGBA")
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([40, 40, S - 40, S - 40], radius=170, fill=255)
    base.paste(bg, (0, 0), mask)
    d = ImageDraw.Draw(base)
    d.rounded_rectangle([40, 40, S - 40, S - 40], radius=170, outline=BRONZE + (255,), width=26)
    d.rounded_rectangle([62, 62, S - 62, S - 62], radius=150, outline=BRONZE_HI + (110,), width=6)
    return base, mask

def glow_layer(draw_fn, color, blur, strength=1.0):
    """Something drawn in `color`, blurred into a soft glow."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer), color)
    g = layer.filter(ImageFilter.GaussianBlur(blur))
    if strength != 1.0:
        a = g.getchannel("A").point(lambda v: min(255, int(v * strength)))
        g.putalpha(a)
    return g

def finish(img, mask, name):
    # keep everything inside the tile, add a soft top sheen
    clipped = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    clipped.paste(img, (0, 0), mask)
    sheen = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    sd = ImageDraw.Draw(sheen)
    sd.ellipse([-200, -620, S + 200, 420], fill=(255, 255, 255, 22))
    sheen_m = Image.new("L", (S, S), 0); sheen_m.paste(mask, (0, 0))
    clipped = Image.alpha_composite(clipped, Image.composite(sheen, Image.new("RGBA", (S, S), (0,0,0,0)), sheen_m))
    # re-draw the rim on top so glows never cover it
    d = ImageDraw.Draw(clipped)
    d.rounded_rectangle([40, 40, S - 40, S - 40], radius=170, outline=BRONZE + (255,), width=26)
    d.rounded_rectangle([62, 62, S - 62, S - 62], radius=150, outline=BRONZE_HI + (110,), width=6)
    big = clipped.resize((512, 512), Image.LANCZOS)
    big.save(os.path.join(OUT, name + ".png"))
    return clipped

