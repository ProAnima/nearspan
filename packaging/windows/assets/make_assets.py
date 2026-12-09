"""Takes the Nearspan icons from ProAnima Brand and draws the tray icons.

    python packaging/windows/assets/make_assets.py [path to proanima-brand] [--preview sheet.png]

The brand (https://github.com/ProAnima/proanima-brand, by default the
checkout next to this repository) is the only source of the icons and
colours; nothing here is drawn by hand. The script:

- copies icons/platform/nearspan/nearspan.ico to nearspan.ico here and to
  app/windows/runner/resources/app_icon.ico, and png/nearspan-512.png to
  nearspan-512.png (the installer tile);
- writes the in-app mark app/assets/brand/mark.png at 40 px and 2x/3x;
- copies the Android adaptive icon (icons/platform/nearspan/android) and
  writes the legacy launcher PNGs and the notification icon;
- draws the Windows tray icons app/assets/tray/{on,connecting,blocked,off}.ico
  (and -light.ico for a light taskbar) from the geometry of
  icons/products/nearspan-mono.svg, following the brand rule for tray icons:
  a one-colour mark, the state as a dot of 40 % of the size in the
  bottom-right corner (pa-success, pa-warning, pa-critical) and no dot when
  the VPN is off.

Needs Python 3.10+ and Pillow.
"""
import argparse
import json
import math
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
APP = ROOT / "app"
ANDROID_RES = APP / "android" / "app" / "src" / "main" / "res"

PRODUCT = "nearspan"
TRAY_SIZES = [16, 20, 24, 32, 40, 48, 64]
SUPERSAMPLE = 16

# Tray state -> the brand's state colour of the dot, None for no dot.
# The brand's "working" core state has no colour of its own, so connecting
# takes pa-warning, the one the tray rule names for a state in between.
TRAY_STATES = {
    "on": "success",
    "connecting": "warning",
    "blocked": "critical",
    "off": None,
}

# Legacy launcher icons for Android 7.x (no adaptive icons there).
LEGACY_MIPMAPS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def hex_rgb(value):
    value = value.lstrip("#")
    assert len(value) == 6, value
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


# ---------------------------------------------------------------- SVG geometry


def parse_path(d):
    """Absolute M, L, H, V, Z path data into closed polygons."""
    tokens = re.findall(r"[MLHVZmlhvz]|-?\d*\.?\d+(?:e-?\d+)?", d)
    polys, current, i, cmd, x, y = [], [], 0, None, 0.0, 0.0

    def num():
        nonlocal i
        i += 1
        return float(tokens[i - 1])

    while i < len(tokens):
        if tokens[i].isalpha():
            cmd = tokens[i]
            i += 1
        if cmd not in "MLHVZ":
            raise ValueError(f"unsupported path command {cmd!r} in {d!r}")
        if cmd == "M":
            if current:
                raise ValueError(f"open subpath in {d!r}")
            x, y = num(), num()
            current = [(x, y)]
            cmd = "L"
        elif cmd == "L":
            x, y = num(), num()
            current.append((x, y))
        elif cmd == "H":
            x = num()
            current.append((x, y))
        elif cmd == "V":
            y = num()
            current.append((x, y))
        elif cmd == "Z":
            if current[-1] == current[0]:
                current.pop()
            polys.append(current)
            current = []
    if current:
        raise ValueError(f"open subpath in {d!r}: only closed outlines are supported")
    return polys


def signed_area(poly):
    return sum(ax * by - bx * ay for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1])) / 2


def offset_miter(poly, dist):
    """Moves every edge of a closed polygon outwards by dist (inwards for a
    negative dist) and joins them with miters, as a miter-joined stroke does."""
    if signed_area(poly) < 0:  # make it counter-clockwise in y-down space
        poly = poly[::-1]
    n = len(poly)
    lines = []
    for k in range(n):
        (ax, ay), (bx, by) = poly[k], poly[(k + 1) % n]
        length = math.hypot(bx - ax, by - ay)
        # Outward normal of a counter-clockwise outline (y grows downwards).
        nx, ny = (by - ay) / length, -(bx - ax) / length
        lines.append(((ax + nx * dist, ay + ny * dist), (bx - ax, by - ay)))
    out = []
    for k in range(n):
        (p, r), (q, s) = lines[k - 1], lines[k]
        cross = r[0] * s[1] - r[1] * s[0]
        if abs(cross) < 1e-9:
            out.append(q)
            continue
        t = ((q[0] - p[0]) * s[1] - (q[1] - p[1]) * s[0]) / cross
        out.append((p[0] + r[0] * t, p[1] + r[1] * t))
    return out


def read_mono_mark(svg_path):
    """The shapes of the one-colour mark: (viewBox, stroked outlines, discs)."""
    root = ET.parse(svg_path).getroot()
    ns = {"svg": "http://www.w3.org/2000/svg"}
    view_box = tuple(float(v) for v in root.get("viewBox").split())
    strokes, discs = [], []
    for path in root.findall("svg:path", ns):
        if path.get("fill", "black") != "none":
            raise ValueError("filled paths are not supported in the tray mark")
        if path.get("stroke-linejoin", "miter") != "miter":
            raise ValueError("only miter joins are supported in the tray mark")
        width = float(path.get("stroke-width"))
        for poly in parse_path(path.get("d")):
            strokes.append((poly, width))
    for circle in root.findall("svg:circle", ns):
        discs.append((float(circle.get("cx")), float(circle.get("cy")), float(circle.get("r"))))
    unknown = [c.tag for c in root if c.tag not in (f"{{{ns['svg']}}}path", f"{{{ns['svg']}}}circle")]
    if unknown or not strokes:
        raise ValueError(f"unexpected mark structure in {svg_path}: {unknown}")
    return view_box, strokes, discs


def mark_mask(geometry, size, scale):
    """Coverage mask of the mark at size x size, drawn scale times larger."""
    (vx, vy, vw, vh), strokes, discs = geometry
    big = size * scale
    k = big / max(vw, vh)
    ox, oy = (big - vw * k) / 2, (big - vh * k) / 2

    def tr(pt):
        return (ox + (pt[0] - vx) * k, oy + (pt[1] - vy) * k)

    mask = Image.new("L", (big, big), 0)
    for poly, width in strokes:
        outer = Image.new("L", (big, big), 0)
        ImageDraw.Draw(outer).polygon([tr(p) for p in offset_miter(poly, width / 2)], fill=255)
        inner = Image.new("L", (big, big), 0)
        ImageDraw.Draw(inner).polygon([tr(p) for p in offset_miter(poly, -width / 2)], fill=255)
        mask = ImageChops.lighter(mask, ImageChops.subtract(outer, inner))
    draw = ImageDraw.Draw(mask)
    for cx, cy, r in discs:
        (x, y), rr = tr((cx, cy)), r * k
        draw.ellipse((x - rr, y - rr, x + rr, y + rr), fill=255)
    return mask


# ---------------------------------------------------------------- tray


def tray_frame(geometry, size, mark_rgb, dot_rgb):
    """One frame of a tray icon. The mark keeps one colour; the state is a dot
    of 40 % of the size in the bottom-right corner, and the mark is cut back
    around it by a pixel per 16 px so the two do not merge."""
    s = SUPERSAMPLE
    big = size * s
    mark = mark_mask(geometry, size, s)
    dot = Image.new("L", (big, big), 0)
    if dot_rgb is not None:
        x0 = y0 = big - 0.4 * big
        gap = max(1.0, size / 16) * s
        hole = Image.new("L", (big, big), 0)
        ImageDraw.Draw(hole).ellipse((x0 - gap, y0 - gap, big + gap, big + gap), fill=255)
        mark = ImageChops.subtract(mark, hole)
        ImageDraw.Draw(dot).ellipse((x0, y0, big, big), fill=255)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.alpha_composite(solid(mark_rgb, mark.reduce(s)))
    if dot_rgb is not None:
        img.alpha_composite(solid(dot_rgb, dot.reduce(s)))
    return img


def solid(rgb, mask):
    layer = Image.new("RGBA", mask.size, rgb + (0,))
    layer.putalpha(mask)
    return layer


def tray_icons(brand, tokens):
    """<state>.ico for a dark taskbar and <state>-light.ico for a light one;
    the runner picks by the Windows mode (flutter_window.cpp). The mark takes
    pa-ink of the theme, as the brand draws it on the product icon; off dims it
    to pa-dim, the brand's colour for what is switched off; the dot takes the
    theme's status colour."""
    geometry = read_mono_mark(brand / "icons" / "products" / f"{PRODUCT}-mono.svg")
    folder = APP / "assets" / "tray"
    folder.mkdir(parents=True, exist_ok=True)
    sheets = {}
    for theme, suffix in [("dark", ""), ("light", "-light")]:
        colours = tokens[theme]
        frames_by_state = {}
        for name, token in TRAY_STATES.items():
            dot = hex_rgb(colours[token]) if token else None
            mark = hex_rgb(colours["ink"] if token else colours["dim"])
            frames = [tray_frame(geometry, s, mark, dot) for s in TRAY_SIZES]
            frames[-1].save(folder / f"{name}{suffix}.ico", sizes=[(s, s) for s in TRAY_SIZES],
                            append_images=frames[:-1])
            frames_by_state[name] = frames
        sheets[theme] = frames_by_state
    return sheets


def tray_preview(sheets, out):
    """Every tray frame on the taskbar it is drawn for, at 1x and enlarged 4x
    without smoothing, for a visual check (not shipped)."""
    pad, zoom = 8, 4
    width = sum(s + s * zoom + 2 * pad for s in TRAY_SIZES) + pad
    row = max(TRAY_SIZES) * zoom + pad
    rows = sum(len(states) for states in sheets.values())
    sheet = Image.new("RGB", (width, row * rows + pad), (255, 255, 255))
    y = pad // 2
    for theme, states in sheets.items():
        taskbar = (32, 32, 32) if theme == "dark" else (243, 243, 243)
        for frames in states.values():
            sheet.paste(Image.new("RGB", (width, row), taskbar), (0, y))
            x = pad
            for s, frame in zip(TRAY_SIZES, frames):
                tile = Image.new("RGBA", frame.size, taskbar + (255,))
                tile.alpha_composite(frame)
                tile = tile.convert("RGB")
                sheet.paste(tile, (x, y + pad // 2))
                x += s + pad
                sheet.paste(tile.resize((s * zoom, s * zoom), Image.NEAREST), (x, y + pad // 2))
                x += s * zoom + pad
            y += row
    sheet.save(out)


# ---------------------------------------------------------------- copies


def copy_windows(platform):
    shutil.copyfile(platform / f"{PRODUCT}.ico", HERE / f"{PRODUCT}.ico")
    shutil.copyfile(platform / f"{PRODUCT}.ico", APP / "windows" / "runner" / "resources" / "app_icon.ico")
    shutil.copyfile(platform / "png" / f"{PRODUCT}-512.png", HERE / f"{PRODUCT}-512.png")


def in_app_mark(platform):
    """The product icon for the sidebar and the first start, 40 px at 1x/2x/3x:
    the brand's own PNG where it has the size, else resampled from 1024 px."""
    brand_dir = APP / "assets" / "brand"
    master = Image.open(platform / "png" / f"{PRODUCT}-1024.png").convert("RGBA")
    for scale, folder in [(1, brand_dir), (2, brand_dir / "2.0x"), (3, brand_dir / "3.0x")]:
        folder.mkdir(parents=True, exist_ok=True)
        px = 40 * scale
        own = platform / "png" / f"{PRODUCT}-{px}.png"
        if own.exists():
            shutil.copyfile(own, folder / "mark.png")
        else:
            master.resize((px, px), Image.LANCZOS).save(folder / "mark.png", optimize=True)


def android(brand, platform, brand_version):
    """The adaptive icon (Android 8+) as the brand generates it, the legacy
    PNGs for Android 7, and the notification icon from the one-colour mark."""
    src = platform / "android"
    for rel in [
        "mipmap-anydpi-v26/ic_launcher.xml",
        "mipmap-anydpi-v26/ic_launcher_round.xml",
        "values/ic_launcher_background.xml",
        "drawable/ic_launcher_foreground.xml",
        "drawable/ic_launcher_monochrome.xml",
    ]:
        text = (src / rel).read_text(encoding="utf-8")
        if "NaN" in text:
            text = fix_safe_zone_scale(text)
        dst = ANDROID_RES / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_text(text, encoding="utf-8", newline="\n")
    master = Image.open(platform / "png" / f"{PRODUCT}-1024.png").convert("RGBA")
    for density, px in LEGACY_MIPMAPS.items():
        folder = ANDROID_RES / f"mipmap-{density}"
        folder.mkdir(parents=True, exist_ok=True)
        master.resize((px, px), Image.LANCZOS).save(folder / "ic_launcher.png", optimize=True)
    notification_icon(brand, brand_version)


# The brand's build-raster.mjs scales the adaptive icon's glyph to fit 97 % of
# the 66 dp safe circle: s = min(1, 512 * (66 / 108) * 0.97 / reach), where
# reach is how far the glyph paints from the centre. For the bridge glyph its
# reach() gets no core radius and the files carry scale="NaN", which Android
# cannot draw. Until the brand is rebuilt, the same formula is applied here
# with the core radius the brand draws (56).
def fix_safe_zone_scale(text):
    strokes = re.findall(r'android:pathData="(M [^"]*Z)" android:strokeColor="[^"]+" android:strokeWidth="(\d+(?:\.\d+)?)"', text)
    cores = re.findall(r'android:pathData="M (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) A (\d+(?:\.\d+)?) ', text)
    assert strokes and len(cores) == 1, "unexpected adaptive icon structure"
    reach = 0.0
    for d, width in strokes:
        for poly in parse_path(d):
            for x, y in poly:
                reach = max(reach, math.hypot(x - 512, y - 512) + float(width) / 2 * math.sqrt(2))
    x0, y0, r = (float(v) for v in cores[0])
    reach = max(reach, math.hypot(x0 + r - 512, y0 - 512) + r)
    scale = min(1.0, 512 * (66 / 108) * 0.97 / reach)
    assert text.count('android:scaleX="NaN"') == 1 and text.count('android:scaleY="NaN"') == 1
    text = text.replace('android:scaleX="NaN"', f'android:scaleX="{scale:.4f}"')
    text = text.replace('android:scaleY="NaN"', f'android:scaleY="{scale:.4f}"')
    return text.replace(
        "Safe-zone scale NaN. -->",
        f"Safe-zone scale NaN. -->\n<!-- Scale {scale:.3f} filled in by packaging/windows/assets/make_assets.py"
        " with the brand's own formula: the brand build wrote NaN. -->",
    )


def notification_icon(brand, brand_version):
    """White-on-transparent vector of the one-colour mark for the status bar.
    The mark's viewBox becomes the 24 dp viewport; the shapes are copied."""
    svg = brand / "icons" / "products" / f"{PRODUCT}-mono.svg"
    (vx, vy, vw, vh), strokes, discs = read_mono_mark(svg)
    root = ET.parse(svg).getroot()
    ns = {"svg": "http://www.w3.org/2000/svg"}
    parts = []
    for path in root.findall("svg:path", ns):
        parts.append(
            f'        <path android:pathData="{path.get("d")}" android:strokeColor="#FFFFFFFF"'
            f' android:strokeWidth="{path.get("stroke-width")}" android:strokeLineJoin="miter"'
            f' android:strokeMiterLimit="{path.get("stroke-miterlimit", "4")}" android:strokeLineCap="butt" />'
        )
    for cx, cy, r in discs:
        parts.append(
            f'        <path android:pathData="M {cx - r:g} {cy:g} A {r:g} {r:g} 0 1 0 {cx + r:g} {cy:g}'
            f' A {r:g} {r:g} 0 1 0 {cx - r:g} {cy:g} Z" android:fillColor="#FFFFFFFF" />'
        )
    body = "\n".join(parts)
    text = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Notification icon: the one-colour Nearspan mark ({PRODUCT}-mono.svg, ProAnima Brand {brand_version}).
     Written by packaging/windows/assets/make_assets.py; do not edit. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp"
    android:viewportWidth="{vw:g}" android:viewportHeight="{vh:g}">
    <group android:translateX="{-vx:g}" android:translateY="{-vy:g}">
{body}
    </group>
</vector>
"""
    (ANDROID_RES / "drawable" / "ic_stat_nearspan.xml").write_text(text, encoding="utf-8", newline="\n")


def main():
    args = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    args.add_argument("brand", nargs="?", type=Path, default=ROOT.parent / "proanima-brand")
    args.add_argument("--preview", type=Path, help="also write a PNG sheet of the tray icons here")
    opts = args.parse_args()
    brand = opts.brand.resolve()
    tokens = json.loads((brand / "dist" / "json" / "brand.json").read_text(encoding="utf-8"))
    platform = brand / "icons" / "platform" / PRODUCT
    if not platform.is_dir():
        sys.exit(f"no brand icons at {platform}")
    copy_windows(platform)
    in_app_mark(platform)
    android(brand, platform, tokens["meta"]["version"])
    sheets = tray_icons(brand, tokens)
    if opts.preview:
        tray_preview(sheets, opts.preview)
    print(f"assets written from ProAnima Brand {tokens['meta']['version']}")


if __name__ == "__main__":
    main()
