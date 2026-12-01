#!/usr/bin/env python3
"""Draws the app icon and store graphics. Requires Pillow (pip install pillow).

Outputs:
  assets/brand/icon.png             1024x1024 full icon (iOS + legacy Android)
  assets/brand/icon_foreground.png  1024x1024 adaptive-icon foreground (transparent)
  ../docs/store/icon_512.png        Google Play hi-res icon
  ../docs/store/feature_graphic.png Google Play feature graphic (1024x500)
"""
from __future__ import annotations

import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

APP = Path(__file__).resolve().parent.parent
NAVY = (20, 33, 61, 255)
FLAME = (242, 107, 29, 255)
GLOW = (255, 196, 107, 255)

# Material "local fire department" flame, 24x24 viewBox: outer flame and inner drop.
OUTER = "M16,6l-0.44,0.55C14.38,8.02 12,7.19 12,5.3V2c0,0 -8,4 -8,11c0,2.92 1.56,5.47 3.89,6.86C7.33,19.07 7,18.1 7,17.06c0,-1.32 0.52,-2.56 1.47,-3.5L12,10.1l3.53,3.47c0.95,0.93 1.47,2.17 1.47,3.5c0,1.02 -0.31,1.96 -0.85,2.75c1.89,-1.15 3.29,-3.06 3.71,-5.3C20.52,11.01 18.77,7.7 16,6z"
INNER = "M12,12.9l-2.13,2.09c-0.56,0.56 -0.87,1.29 -0.87,2.07C9,18.68 10.35,20 12,20s3,-1.32 3,-2.94c0,-0.78 -0.31,-1.52 -0.87,-2.07L12,12.9z"


def path_points(d: str, steps: int = 24) -> list[tuple[float, float]]:
    """Flattens an SVG path (M L H V C S Z, absolute or relative) to points."""
    tokens = re.findall(r"[MLHVCSZmlhvcsz]|-?\d*\.?\d+(?:e-?\d+)?", d)
    pts: list[tuple[float, float]] = []
    x = y = 0.0
    last_ctrl = None
    i = 0
    cmd = ""

    def num() -> float:
        nonlocal i
        v = float(tokens[i])
        i += 1
        return v

    def cubic(p0, p1, p2, p3):
        for k in range(1, steps + 1):
            t = k / steps
            mt = 1 - t
            pts.append((
                mt**3 * p0[0] + 3 * mt * mt * t * p1[0] + 3 * mt * t * t * p2[0] + t**3 * p3[0],
                mt**3 * p0[1] + 3 * mt * mt * t * p1[1] + 3 * mt * t * t * p2[1] + t**3 * p3[1],
            ))

    while i < len(tokens):
        if re.match(r"[A-Za-z]", tokens[i]):
            cmd = tokens[i]
            i += 1
            if cmd in "Zz":
                last_ctrl = None
                continue
        rel = cmd.islower()
        c = cmd.upper()
        if c == "M":
            nx, ny = num(), num()
            x, y = (x + nx, y + ny) if rel else (nx, ny)
            pts.append((x, y))
            cmd = "l" if rel else "L"
            last_ctrl = None
        elif c == "L":
            nx, ny = num(), num()
            x, y = (x + nx, y + ny) if rel else (nx, ny)
            pts.append((x, y))
            last_ctrl = None
        elif c == "H":
            nx = num()
            x = x + nx if rel else nx
            pts.append((x, y))
            last_ctrl = None
        elif c == "V":
            ny = num()
            y = y + ny if rel else ny
            pts.append((x, y))
            last_ctrl = None
        elif c == "C":
            a = [num() for _ in range(6)]
            if rel:
                a = [a[0] + x, a[1] + y, a[2] + x, a[3] + y, a[4] + x, a[5] + y]
            cubic((x, y), (a[0], a[1]), (a[2], a[3]), (a[4], a[5]))
            last_ctrl = (a[2], a[3])
            x, y = a[4], a[5]
        elif c == "S":
            a = [num() for _ in range(4)]
            if rel:
                a = [a[0] + x, a[1] + y, a[2] + x, a[3] + y]
            c1 = (2 * x - last_ctrl[0], 2 * y - last_ctrl[1]) if last_ctrl else (x, y)
            cubic((x, y), c1, (a[0], a[1]), (a[2], a[3]))
            last_ctrl = (a[0], a[1])
            x, y = a[2], a[3]
        else:
            raise ValueError(f"unsupported path command {cmd}")
    return pts


def draw_flame(size: int, scale: float, offset: tuple[float, float]) -> Image.Image:
    """Draws the flame at 4x and downsamples for smooth edges."""
    ss = 4
    big = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)

    def tr(points):
        return [((px * scale + offset[0]) * ss, (py * scale + offset[1]) * ss) for px, py in points]

    d.polygon(tr(path_points(OUTER)), fill=FLAME)
    d.polygon(tr(path_points(INNER)), fill=GLOW)
    return big.resize((size, size), Image.LANCZOS)


def flame_layer(size: int, fraction: float) -> Image.Image:
    """Flame centred, its 24-unit box filling `fraction` of the canvas."""
    box = size * fraction
    scale = box / 24.0
    off = ((size - box) / 2, (size - box) / 2 + size * 0.01)
    return draw_flame(size, scale, off)


def app_icon(size: int = 1024) -> Image.Image:
    img = Image.new("RGBA", (size, size), NAVY)
    # Soft warm glow behind the flame.
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    r = size * 0.30
    gd.ellipse((size / 2 - r, size * 0.56 - r, size / 2 + r, size * 0.56 + r), fill=(242, 107, 29, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.08))
    img.alpha_composite(glow)
    img.alpha_composite(flame_layer(size, 0.66))
    return img


def adaptive_foreground(size: int = 1024) -> Image.Image:
    # Android masks adaptive icons to the centre ~66%; keep the flame well inside.
    return flame_layer(size, 0.50)


def font(path_candidates: list[str], px: int) -> ImageFont.FreeTypeFont:
    for p in path_candidates:
        if Path(p).exists():
            return ImageFont.truetype(p, px, layout_engine=ImageFont.Layout.RAQM)
    return ImageFont.load_default(px)


def feature_graphic() -> Image.Image:
    w, h = 1024, 500
    img = Image.new("RGBA", (w, h), NAVY)
    icon = app_icon(300)
    mask = Image.new("L", (300, 300), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), radius=66, fill=255)
    tile = Image.new("RGBA", (300, 300), (0, 0, 0, 0))
    tile.paste(icon, (0, 0), mask)
    img.alpha_composite(tile, (80, 100))

    d = ImageDraw.Draw(img)
    bn = font([str(APP / "assets/fonts/NotoSansBengali-700.ttf")], 86)
    latin_bold = font(["/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"], 86)
    latin = font(["/usr/share/fonts/truetype/google-fonts/Poppins-Medium.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"], 34)
    x = 430
    d.text((x, 130), "গ্যাস আছে", font=bn, fill="white")
    qx = x + d.textlength("গ্যাস আছে", font=bn) + 6
    d.text((qx, 118), "?", font=latin_bold, fill=FLAME)
    d.text((x, 262), "Live gas & power status", font=latin, fill=(255, 255, 255, 215))
    d.text((x, 306), "for every Dhaka neighbourhood", font=latin, fill=(255, 255, 255, 215))
    return img


def main() -> None:
    brand = APP / "assets" / "brand"
    brand.mkdir(parents=True, exist_ok=True)
    app_icon().convert("RGB").save(brand / "icon.png")
    adaptive_foreground().save(brand / "icon_foreground.png")
    store = APP.parent / "docs" / "store"
    store.mkdir(parents=True, exist_ok=True)
    app_icon(512).convert("RGB").save(store / "icon_512.png")
    feature_graphic().convert("RGB").save(store / "feature_graphic.png")
    print("icons written")


if __name__ == "__main__":
    main()
