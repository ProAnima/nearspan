"""Takes the Nearspan icons from ProAnima Brand and draws the turning tray arc.

    python packaging/windows/assets/make_assets.py [path to proanima-brand] [--preview sheet.png]

The brand (https://github.com/ProAnima/proanima-brand, by default the
checkout next to this repository) is the only source of the icons and
colours; nothing here is drawn by hand. The script:

- copies icons/platform/nearspan/nearspan.ico to nearspan.ico here and to
  app/windows/runner/resources/app_icon.ico, and png/nearspan-512.png to
  nearspan-512.png (the installer tile);
- writes the in-app mark app/assets/brand/mark.png at 40 px and 2x/3x;
- copies the Android adaptive icon and notification icon
  (icons/platform/nearspan/android) and writes the legacy launcher PNGs;
- copies the Windows tray icons the brand draws for the product
  (icons/platform/nearspan/tray/<state>-{dark,light}.ico) to
  app/assets/tray/<state>.ico and <state>-light.ico (for a light taskbar),
  for the states the app shows: live, working, error and offline. They
  follow the brand rule sys-state: a one-colour mark and, in the
  bottom-right corner, a state mark of 40 % of the size cut out of it,
  whose shape carries the meaning (dot, arc, cross, ring);
- draws the working arc turning, from the brand's own tray picture
  (icons/products/tray/nearspan/working-{dark,light}.svg): TURN_FRAMES
  frames app/assets/tray/working-<n>.ico and working-<n>-light.ico, a
  turn in the brand's working period (motion.core_states.working); the
  runner cycles them while the VPN connects;
- copies the taskbar overlays of the brand rule sys-overlay
  (icons/status/overlay/<state>.ico) to app/assets/tray/overlay/;
- copies the Linux tray marks the brand draws as SVG (status.tray.linux,
  icons/products/tray/nearspan/<state>-{dark,light}.svg) to
  app/assets/tray/linux/nearspan-<state>.svg and nearspan-<state>-light.svg
  (for a light panel), the working arc turning in TURN_FRAMES PNG frames
  (nearspan-working-<n>.png), and the app icon in the hicolor sizes to
  packaging/linux/icons/<size>.png for the packages;
- copies the iOS app icon (icons/platform/nearspan/ios), the macOS app
  icon (macos/macos-<size>.png) and the macOS menu bar marks
  (tray/macos/<state>Template.png) into the Xcode asset catalogs of
  app/ios and app/macos.

The app picks the state (app/lib/core/tray.dart), the runner shows the
files (app/windows/runner/flutter_window.cpp, app/linux/runner/tray.cc).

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
SUPERSAMPLE = 16

# The brand's tray states the app shows (TrayMark in app/lib/core/tray.dart).
TRAY_MARKS = ["live", "working", "error", "offline"]
# The taskbar overlays the app sets while its window is out of sight.
OVERLAY_MARKS = ["working", "error"]
# Frames of one turn of the working arc; the runner shows each for
# period / TURN_FRAMES (kTrayTurnFrames in flutter_window.cpp).
TURN_FRAMES = 8
# The taskbar themes of the brand's tray icons and the suffix of their files here.
TRAY_THEMES = [("dark", ""), ("light", "-light")]

# The size of the Linux tray's turning frames: panels draw 16 to 32 px, 2x on
# a HiDPI screen; the SVG marks scale by themselves.
LINUX_TRAY_PX = 64

# The hicolor sizes of the Linux app icon (packaging/linux/build.sh installs them).
LINUX_ICON_SIZES = [16, 24, 32, 48, 64, 128, 256, 512]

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


SVG_NS = "http://www.w3.org/2000/svg"


def stroked_shapes(parent, svg_path):
    """The stroked outlines and discs directly under parent, and the colours
    they are painted in: ([(polygon, width)], [(cx, cy, r)], {colour})."""
    strokes, discs, colours = [], [], set()
    for el in parent:
        tag = el.tag.removeprefix(f"{{{SVG_NS}}}")
        if tag == "path":
            if el.get("fill", "black") != "none":
                raise ValueError(f"filled paths are not supported in the mark ({svg_path})")
            if el.get("stroke-linejoin", "miter") != "miter":
                raise ValueError(f"only miter joins are supported in the mark ({svg_path})")
            width = float(el.get("stroke-width"))
            for poly in parse_path(el.get("d")):
                strokes.append((poly, width))
            colours.add(el.get("stroke"))
        elif tag == "circle":
            discs.append((float(el.get("cx")), float(el.get("cy")), float(el.get("r"))))
            colours.add(el.get("fill"))
        else:
            raise ValueError(f"unexpected <{tag}> in the mark of {svg_path}")
    if not strokes:
        raise ValueError(f"no outlines in the mark of {svg_path}")
    return strokes, discs, colours


def view_box_of(root):
    return tuple(float(v) for v in root.get("viewBox").split())


def read_mono_mark(svg_path):
    """The shapes of the one-colour mark: (viewBox, stroked outlines, discs)."""
    root = ET.parse(svg_path).getroot()
    strokes, discs, _ = stroked_shapes(root, svg_path)
    return view_box_of(root), strokes, discs


def read_working_tray(svg_path):
    """The brand's tray picture of the working state, as build-raster draws
    it: the mark (one colour) with a circle cut out of its bottom-right
    corner, and the state's arc in that circle. Returns the mark's geometry
    and colour, the cut circle (cx, cy, r) and the arc (cx, cy, r, width,
    start angle, span, colour); angles in degrees, clockwise from 3 o'clock."""
    root = ET.parse(svg_path).getroot()
    ns = {"svg": SVG_NS}
    view_box = view_box_of(root)
    cut = root.findall("svg:defs/svg:mask/svg:circle", ns)
    group = root.findall("svg:g", ns)
    arc = root.findall("svg:path", ns)
    if len(cut) != 1 or cut[0].get("fill") != "#000" or len(group) != 1 or len(arc) != 1 or len(root) != 3:
        raise ValueError(f"unexpected tray picture structure in {svg_path}")
    cut = tuple(float(cut[0].get(a)) for a in ("cx", "cy", "r"))
    strokes, discs, colours = stroked_shapes(group[0], svg_path)
    if len(colours) != 1:
        raise ValueError(f"the mark of {svg_path} is not one colour: {colours}")

    # "M x0 y0 A r r 0 large sweep x1 y1": a circular arc about the cut's centre.
    arc = arc[0]
    tokens = re.findall(r"[MA]|-?\d*\.?\d+", arc.get("d"))
    if len(tokens) != 11 or tokens[0] != "M" or tokens[3] != "A" or tokens[4] != tokens[5]:
        raise ValueError(f"the state mark of {svg_path} is not a circular arc: {arc.get('d')}")
    x0, y0, r, _, _, large, sweep, x1, y1 = (float(t) for t in tokens[1:3] + tokens[4:])
    cx, cy = cut[0], cut[1]
    for x, y in [(x0, y0), (x1, y1)]:
        if abs(math.hypot(x - cx, y - cy) - r) > 1e-6 * r:
            raise ValueError(f"the arc of {svg_path} is not centred in the state mark's place")
    start = math.degrees(math.atan2(y0 - cy, x0 - cx))
    span = (math.degrees(math.atan2(y1 - cy, x1 - cx)) - start) % 360
    if not sweep:  # drawn anticlockwise: the same arc, from its other end
        start, span = start - (360 - span), 360 - span
    if (span > 180) != bool(large):
        raise ValueError(f"unexpected arc flags in {svg_path}")
    width = float(arc.get("stroke-width"))
    return {
        "mark": ((view_box, strokes, discs), hex_rgb(colours.pop())),
        "cut": cut,
        "arc": (cx, cy, r, width, start, span, hex_rgb(arc.get("stroke"))),
    }


def view_transform(view_box, big):
    """The scale and the mapping of viewBox points onto a big x big canvas."""
    vx, vy, vw, vh = view_box
    k = big / max(vw, vh)
    ox, oy = (big - vw * k) / 2, (big - vh * k) / 2
    return k, lambda pt: (ox + (pt[0] - vx) * k, oy + (pt[1] - vy) * k)


def mark_mask(geometry, size, scale):
    """Coverage mask of the mark at size x size, drawn scale times larger."""
    view_box, strokes, discs = geometry
    big = size * scale
    k, tr = view_transform(view_box, big)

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


def working_frame(picture, size, turn):
    """One frame of the turning working icon: the brand's picture with the
    arc turned clockwise by turn degrees about the centre of the state mark."""
    s = SUPERSAMPLE
    big = size * s
    (geometry, mark_rgb) = picture["mark"]
    k, tr = view_transform(geometry[0], big)
    mark = mark_mask(geometry, size, s)
    hole = Image.new("L", (big, big), 0)
    (x, y), r = tr(picture["cut"][:2]), picture["cut"][2] * k
    ImageDraw.Draw(hole).ellipse((x - r, y - r, x + r, y + r), fill=255)
    mark = ImageChops.subtract(mark, hole)

    cx, cy, r, width, start, span, arc_rgb = picture["arc"]
    (x, y), outer, inner = tr((cx, cy)), (r + width / 2) * k, (r - width / 2) * k
    arc = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(arc)
    # A sector minus the inner disc: an arc with butt ends, as the SVG strokes it.
    draw.pieslice((x - outer, y - outer, x + outer, y + outer), start + turn, start + turn + span, fill=255)
    draw.ellipse((x - inner, y - inner, x + inner, y + inner), fill=0)

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.alpha_composite(solid(mark_rgb, mark.reduce(s)))
    img.alpha_composite(solid(arc_rgb, arc.reduce(s)))
    return img


def solid(rgb, mask):
    layer = Image.new("RGBA", mask.size, rgb + (0,))
    layer.putalpha(mask)
    return layer


def ico_frames(path, sizes):
    """The images of an .ico, smallest first, one per size in sizes."""
    with Image.open(path) as ico:
        have = ico.info.get("sizes", set())
        missing = [s for s in sizes if (s, s) not in have]
        if missing:
            raise ValueError(f"{path} has no {missing} px images")
        return [ico.ico.getimage((s, s)).convert("RGBA") for s in sizes]


def tray_icons(brand, tokens):
    """The tray icons and taskbar overlays in app/assets/tray. <mark>.ico is
    for a dark taskbar and <mark>-light.ico for a light one; the runner
    picks by the Windows mode (flutter_window.cpp). The folder holds only
    what this script writes. Returns the frames for the preview sheet."""
    sizes = tokens["status"]["tray"]["windows_px"]
    period = tokens["motion"]["core_states"]["working"]["period"]
    if period % TURN_FRAMES:
        sys.exit(f"the working period {period} ms does not split into {TURN_FRAMES} frames")
    icons = brand / "icons" / "platform" / PRODUCT / "tray"
    pictures = brand / "icons" / "products" / "tray" / PRODUCT
    overlays = brand / "icons" / "status" / "overlay"
    folder = APP / "assets" / "tray"
    for old in list(folder.glob("*.ico")) + list(folder.glob("overlay/*.ico")):
        old.unlink()
    (folder / "overlay").mkdir(parents=True, exist_ok=True)

    sheets = {}
    for theme, suffix in TRAY_THEMES:
        frames_by_name = {}
        for mark in TRAY_MARKS:
            shutil.copyfile(icons / f"{mark}-{theme}.ico", folder / f"{mark}{suffix}.ico")
            frames_by_name[mark] = ico_frames(folder / f"{mark}{suffix}.ico", sizes)
        picture = read_working_tray(pictures / f"working-{theme}.svg")
        for n in range(TURN_FRAMES):
            frames = [working_frame(picture, s, 360 * n / TURN_FRAMES) for s in sizes]
            frames[-1].save(folder / f"working-{n}{suffix}.ico", sizes=[(s, s) for s in sizes],
                            append_images=frames[:-1])
            frames_by_name[f"working-{n}"] = frames
        sheets[theme] = frames_by_name
    for mark in OVERLAY_MARKS:
        shutil.copyfile(overlays / f"{mark}.ico", folder / "overlay" / f"{mark}.ico")
    return sizes, sheets


def tray_preview(sizes, sheets, out):
    """Every tray frame on the taskbar it is drawn for, at 1x and enlarged 4x
    without smoothing, for a visual check (not shipped)."""
    pad, zoom = 8, 4
    width = sum(s + s * zoom + 2 * pad for s in sizes) + pad
    row = max(sizes) * zoom + pad
    rows = sum(len(states) for states in sheets.values())
    sheet = Image.new("RGB", (width, row * rows + pad), (255, 255, 255))
    y = pad // 2
    for theme, states in sheets.items():
        taskbar = (32, 32, 32) if theme == "dark" else (243, 243, 243)
        for frames in states.values():
            sheet.paste(Image.new("RGB", (width, row), taskbar), (0, y))
            x = pad
            for s, frame in zip(sizes, frames):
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


def linux(brand, platform):
    """The Linux tray marks and app icons. The folders hold only what this
    script writes."""
    if brand_tokens_tray(brand) != "svg":
        sys.exit("the brand no longer draws the Linux tray marks as SVG")
    pictures = brand / "icons" / "products" / "tray" / PRODUCT
    tray = APP / "assets" / "tray" / "linux"
    tray.mkdir(parents=True, exist_ok=True)
    for old in list(tray.glob("*.svg")) + list(tray.glob("*.png")):
        old.unlink()
    for theme, suffix in TRAY_THEMES:
        # The working arc turning, as on Windows: TURN_FRAMES pictures the
        # runner cycles (kTrayTurnFrames in linux/runner/tray.cc).
        picture = read_working_tray(pictures / f"working-{theme}.svg")
        for n in range(TURN_FRAMES):
            frame = working_frame(picture, LINUX_TRAY_PX, 360 * n / TURN_FRAMES)
            frame.save(tray / f"{PRODUCT}-working-{n}{suffix}.png", optimize=True)
        for mark in TRAY_MARKS:
            # Named after the product: the tray looks the name up in the
            # icon theme too, which has its own "error".
            shutil.copyfile(pictures / f"{mark}-{theme}.svg", tray / f"{PRODUCT}-{mark}{suffix}.svg")
    icons = ROOT / "packaging" / "linux" / "icons"
    icons.mkdir(parents=True, exist_ok=True)
    for old in icons.glob("*.png"):
        old.unlink()
    for size in LINUX_ICON_SIZES:
        shutil.copyfile(platform / "png" / f"{PRODUCT}-{size}.png", icons / f"{size}.png")


def brand_tokens_tray(brand):
    tokens = json.loads((brand / "dist" / "json" / "brand.json").read_text(encoding="utf-8"))
    return tokens["status"]["tray"].get("linux")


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


def android(platform):
    """The adaptive icon (Android 8+) and the notification icon as the brand
    generates them (rule sys-ntf-icon: drawable/ic_stat_notify.xml, a white
    silhouette of the mark), and the legacy PNGs for Android 7."""
    src = platform / "android"
    # Every file the brand makes for Android, not a list of names here: the
    # adaptive icon refers to drawables by name, and a newer brand may add one
    # (the background became a drawable of its own).
    for path in sorted(src.rglob("*.xml")):
        rel = path.relative_to(src).as_posix()
        text = path.read_text(encoding="utf-8")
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


IOS_ICONSET = APP / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
MACOS_ASSETS = APP / "macos" / "Runner" / "Assets.xcassets"
MACOS_ICON_SIZES = [16, 32, 64, 128, 256, 512, 1024]


def apple(platform):
    """The iOS app icon (one 1024 px picture without alpha, from which Xcode
    makes every size), the macOS app icon at each size the brand draws, and
    the macOS menu bar marks (rule sys-tray: <state>Template.png, 18 pt, for
    the states the app shows) as template images in the asset catalog."""
    for old in IOS_ICONSET.glob("*.png"):
        old.unlink()
    shutil.copyfile(platform / "ios" / "AppIcon-1024.png", IOS_ICONSET / "AppIcon-1024.png")
    ios = {
        "images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "make_assets.py", "version": 1},
    }
    (IOS_ICONSET / "Contents.json").write_text(json.dumps(ios, indent=2) + "\n", encoding="utf-8", newline="\n")
    for px in MACOS_ICON_SIZES:
        shutil.copyfile(platform / "macos" / f"macos-{px}.png", MACOS_ASSETS / "AppIcon.appiconset" / f"app_icon_{px}.png")
    for mark in TRAY_MARKS:
        folder = MACOS_ASSETS / f"{mark}Template.imageset"
        folder.mkdir(parents=True, exist_ok=True)
        images = []
        for suffix, scale in [("", "1x"), ("@2x", "2x")]:
            name = f"{mark}Template{suffix}.png"
            shutil.copyfile(platform / "tray" / "macos" / name, folder / name)
            images.append({"filename": name, "idiom": "mac", "scale": scale})
        contents = {
            "images": images,
            "info": {"author": "make_assets.py", "version": 1},
            "properties": {"template-rendering-intent": "template"},
        }
        (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8", newline="\n")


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
    android(platform)
    apple(platform)
    linux(brand, platform)
    sizes, sheets = tray_icons(brand, tokens)
    if opts.preview:
        tray_preview(sizes, sheets, opts.preview)
    print(f"assets written from ProAnima Brand {tokens['meta']['version']}")


if __name__ == "__main__":
    main()
