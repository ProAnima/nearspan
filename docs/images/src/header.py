"""Builds docs/images/header.svg, the animated header of the README.

    python docs/images/src/header.py [--brand ../proanima-brand]

Everything comes from ProAnima Brand: the Nearspan icon (icons/products/nearspan.svg),
the product name in Sora as the brand outlines it (logo/src/wordmark-outlines.json), the
fonts (Inter, outlined here, so the picture needs no font), the Graphite dark palette and
the Nearspan accent. Lucide's monitor, laptop and server shapes (ISC licence) draw the
devices. The motion stops when the system asks for reduced motion.

Needs fontTools (pip install fonttools).
"""
import argparse
import json
import os
import re

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, '..', '..', '..'))
OUT = os.path.join(REPO, 'docs', 'images', 'header.svg')

W, H = 1280, 400
ACCENT = '#43D9FF'
MESH = '#B49CFF'  # "between devices" in the app
TEXT = '#F2F3F5'
MUTED = '#A9ADB8'
DIM = '#6E7380'

_fonts = {}


def font(brand, name, wght, opsz=None):
    key = (name, wght, opsz)
    if key not in _fonts:
        f = TTFont(os.path.join(brand, 'fonts', name))
        axes = {'wght': wght}
        if opsz is not None:
            axes['opsz'] = opsz
        _fonts[key] = instancer.instantiateVariableFont(f, axes)
    return _fonts[key]


def kern(f, left, right):
    if 'GPOS' not in f:
        return 0
    gpos = f['GPOS'].table
    for feat in gpos.FeatureList.FeatureRecord:
        if feat.FeatureTag != 'kern':
            continue
        for li in feat.Feature.LookupListIndex:
            lookup = gpos.LookupList.Lookup[li]
            subs = [s.ExtSubTable for s in lookup.SubTable] if lookup.LookupType == 9 else lookup.SubTable
            for st in subs:
                if not hasattr(st, 'Coverage') or left not in st.Coverage.glyphs:
                    continue
                if st.Format == 1 and hasattr(st, 'PairSet'):
                    for rec in st.PairSet[st.Coverage.glyphs.index(left)].PairValueRecord:
                        if rec.SecondGlyph == right and rec.Value1 is not None:
                            return getattr(rec.Value1, 'XAdvance', 0) or 0
                elif st.Format == 2 and hasattr(st, 'Class1Record'):
                    rec = st.Class1Record[st.ClassDef1.classDefs.get(left, 0)].Class2Record[st.ClassDef2.classDefs.get(right, 0)]
                    if rec.Value1 is not None and getattr(rec.Value1, 'XAdvance', 0):
                        return rec.Value1.XAdvance
        break
    return 0


def text(brand, s, size, x, y, fill, name='Inter-opsz-wght.ttf', wght=400, opsz=None, anchor='start', tracking=0):
    """The text as one path, baseline at y; returns (svg, width)."""
    f = font(brand, name, wght, opsz)
    upm = f['head'].unitsPerEm
    cmap, gs, hmtx = f.getBestCmap(), f.getGlyphSet(), f['hmtx']
    names = [cmap[ord(c)] for c in s]
    k = size / upm
    pen = SVGPathPen(gs)
    pos = 0
    for i, n in enumerate(names):
        gs[n].draw(TransformPen(pen, (1, 0, 0, -1, pos, 0)))
        pos += hmtx[n][0] + (kern(f, n, names[i + 1]) if i + 1 < len(names) else 0) + tracking * upm
    width = pos * k
    x0 = x - width if anchor == 'end' else x - width / 2 if anchor == 'middle' else x
    return f'<path transform="translate({x0:.1f} {y:.1f}) scale({k:.5f})" fill="{fill}" d="{pen.getCommands()}"/>', width


def wordmark(brand, key, x, y, height, fill):
    """A run of the brand's outlined wordmarks, cap height `height`, baseline at y."""
    with open(os.path.join(brand, 'logo', 'src', 'wordmark-outlines.json'), encoding='utf-8') as fh:
        run = json.load(fh)[key]
    k = height / run['capHeight']
    # The glyphs already sit at their x in the outlines.
    d = ''.join(f'<path d="{g["d"]}"/>' for g in run['glyphs'])
    return f'<g transform="translate({x:.1f} {y:.1f}) scale({k:.5f})" fill="{fill}">{d}</g>', run['width'] * k


def icon(brand, x, y, size):
    """The Nearspan app icon, its core pulsing."""
    with open(os.path.join(brand, 'icons', 'products', 'nearspan.svg'), encoding='utf-8') as fh:
        svg = fh.read()
    body = re.search(r'<svg[^>]*>(.*)</svg>', svg, re.S).group(1)
    body = body.replace('id="pa-nearspan-', 'id="hd-').replace('url(#pa-nearspan-', 'url(#hd-')
    # The core and its halo breathe; the ring around it sends a wave out.
    body = body.replace('<circle cx="512" cy="512" r="146" fill="url(#hd-h)"/>',
                        '<circle class="halo" cx="512" cy="512" r="146" fill="url(#hd-h)"/>')
    body = body.replace('<circle cx="512" cy="512" r="98" fill="none"',
                        '<circle cx="512" cy="512" r="98" class="wave" fill="none"')
    k = size / 1024
    return f'<g transform="translate({x} {y}) scale({k:.5f})">{body}</g>'


def pill(brand, x, y, label, dot):
    t, w = text(brand, label, 15, x + 30, y + 21, '#D6D9E0', wght=500, opsz=14)
    pw = w + 44
    return (f'<rect x="{x}" y="{y}" width="{pw:.1f}" height="32" rx="16" fill="#FFFFFF" fill-opacity=".04" '
            f'stroke="#FFFFFF" stroke-opacity=".10"/><circle cx="{x + 17}" cy="{y + 16}" r="4" fill="{dot}"/>{t}'), pw


def device(kind, cx, cy, color):
    """Lucide's monitor and laptop, and plain phone and tablet shapes, 40 px."""
    s = 40 / 24
    shapes = {
        'monitor': '<rect width="20" height="14" x="2" y="3" rx="2"/><path d="M8 21h8M12 17v4"/>',
        'laptop': '<path d="M18 5a2 2 0 0 1 2 2v8.526a2 2 0 0 0 .212.897l1.068 2.127a1 1 0 0 1-.9 1.45H3.62a1 1 0 0 1-.9-1.45l1.068-2.127A2 2 0 0 0 4 15.526V7a2 2 0 0 1 2-2z"/><path d="M20.054 15.987H3.946"/>',
        'phone': '<rect width="12" height="20" x="6" y="2" rx="2.5"/><path d="M11 18h2"/>',
        'tablet': '<rect width="16" height="20" x="4" y="2" rx="2.5"/><path d="M11 18h2"/>',
    }
    return (f'<g transform="translate({cx - 20} {cy - 20}) scale({s:.4f})" fill="none" stroke="{color}" '
            f'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">{shapes[kind]}</g>')


def build(brand):
    parts = []
    # The left side: icon, name, line, tagline, pills.
    parts.append(icon(brand, 72, 112, 176))
    name, name_w = wordmark(brand, 'name:nearspan', 292, 176, 66, TEXT)
    parts.append(name)
    by, by_w = text(brand, 'by', 20, 294, 214, MUTED, wght=500, opsz=14)
    pa, _ = wordmark(brand, 'proanima-light', 294 + by_w + 6, 214, 14.6, '#C9CCD4')
    parts += [by, pa]
    t1, _ = text(brand, 'Your devices in one private network.', 25, 292, 266, '#E4E6EB', wght=450, opsz=24)
    t2, _ = text(brand, 'Your traffic through your own relay.', 25, 292, 300, MUTED, wght=450, opsz=24)
    parts += [t1, t2]
    x = 292
    for label, dot in [('Free client', '#5BE49B'), ('Open source', ACCENT), ('Windows · Linux · Android', MESH)]:
        p, w = pill(brand, x, 328, label, dot)
        parts.append(p)
        x += w + 10

    # The right side: four devices, the relay between them, packets on the way.
    relay = (1046, 196)
    nodes = [('monitor', 'home-pc', 912, 104), ('laptop', 'laptop', 1180, 104),
             ('phone', 'phone', 912, 296), ('tablet', 'tablet', 1180, 296)]
    links, packets, labels, icons = [], [], [], []
    for i, (kind, label, nx, ny) in enumerate(nodes):
        # A gentle curve from the device to the relay.
        mx, my = (nx + relay[0]) / 2, (ny + relay[1]) / 2 + (-18 if ny < relay[1] else 18)
        d = f'M{nx} {ny} Q{mx} {my} {relay[0]} {relay[1]}'
        links.append(f'<path id="hd-l{i}" d="{d}" fill="none" stroke="{ACCENT}" stroke-opacity=".28" stroke-width="1.5" stroke-dasharray="3 6"/>')
        for j, (dur, begin, back) in enumerate([(2.6, i * 0.55, False), (2.6, i * 0.55 + 1.3, True)]):
            kp = '1;0' if back else '0;1'
            packets.append(
                f'<circle r="3.6" fill="{ACCENT}" opacity="0"><animateMotion dur="{dur}s" begin="{begin:.2f}s" '
                f'repeatCount="indefinite" keyPoints="{kp}" keyTimes="0;1" calcMode="linear"><mpath href="#hd-l{i}"/>'
                f'</animateMotion><animate attributeName="opacity" values="0;1;1;0" keyTimes="0;.15;.85;1" '
                f'dur="{dur}s" begin="{begin:.2f}s" repeatCount="indefinite"/></circle>')
        icons.append(f'<circle cx="{nx}" cy="{ny}" r="34" fill="#18181B" stroke="#FFFFFF" stroke-opacity=".10"/>')
        icons.append(device(kind, nx, ny, '#E4E6EB'))
        icons.append(f'<circle cx="{nx + 24}" cy="{ny + 24}" r="5" fill="#5BE49B" stroke="#121214" stroke-width="3"/>')
        lt, _ = text(brand, label, 14, nx, ny + 58 if ny > relay[1] else ny - 46, DIM, wght=500, opsz=14, anchor='middle')
        labels.append(lt)
    # Devices also reach each other directly: the private network.
    mesh = f'M{nodes[0][2]} {nodes[0][3] + 36} L{nodes[2][2]} {nodes[2][3] - 36}'
    links.append(f'<path id="hd-m" d="{mesh}" fill="none" stroke="{MESH}" stroke-opacity=".45" stroke-width="1.5" stroke-dasharray="2 5"/>')
    packets.append(
        f'<circle r="3.2" fill="{MESH}"><animateMotion dur="1.8s" repeatCount="indefinite" keyPoints="0;1;0" '
        f'keyTimes="0;.5;1" calcMode="linear"><mpath href="#hd-m"/></animateMotion></circle>')
    rx, ry = relay
    relay_svg = (
        f'<circle cx="{rx}" cy="{ry}" r="70" fill="url(#hd-relay-glow)"/>'
        f'<circle class="orbit" cx="{rx}" cy="{ry}" r="52" fill="none" stroke="{ACCENT}" stroke-opacity=".5" stroke-width="1.5" stroke-dasharray="24 14"/>'
        f'<rect x="{rx - 34}" y="{ry - 34}" width="68" height="68" rx="16" fill="#0F1A1F" stroke="{ACCENT}" stroke-opacity=".55" stroke-width="1.5"/>'
        f'<g transform="translate({rx - 17} {ry - 17}) scale({34 / 24:.4f})" fill="none" stroke="{ACCENT}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">'
        '<rect width="20" height="8" x="2" y="2" rx="2" ry="2"/><rect width="20" height="8" x="2" y="14" rx="2" ry="2"/>'
        '<path d="M6 6h.01M6 18h.01"/></g>')
    rl, _ = text(brand, 'your relay', 14, rx, ry + 80, ACCENT, wght=600, opsz=14, anchor='middle')

    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-labelledby="hd-title">
  <title id="hd-title">Nearspan by ProAnima. Your devices in one private network. Your traffic through your own relay.</title>
  <!-- Built by docs/images/src/header.py from ProAnima Brand: icons/products/nearspan.svg,
       logo/src/wordmark-outlines.json, fonts/Inter-opsz-wght.ttf (outlined), the Graphite dark
       palette and the Nearspan accent. Device shapes after Lucide (ISC licence,
       Copyright (c) Lucide Icons and Contributors). Do not edit by hand. -->
  <style>
    .halo {{ transform-box: fill-box; transform-origin: center; animation: hd-breathe 3.2s ease-in-out infinite; }}
    .wave {{ transform-box: fill-box; transform-origin: center; animation: hd-wave 3.2s ease-out infinite; }}
    .orbit {{ transform-box: fill-box; transform-origin: center; animation: hd-spin 14s linear infinite; }}
    @keyframes hd-breathe {{ 0%, 100% {{ opacity: .55; transform: scale(.92); }} 50% {{ opacity: 1; transform: scale(1.08); }} }}
    @keyframes hd-wave {{ 0% {{ opacity: .9; transform: scale(1); }} 70%, 100% {{ opacity: 0; transform: scale(1.9); }} }}
    @keyframes hd-spin {{ to {{ transform: rotate(360deg); }} }}
    @media (prefers-reduced-motion: reduce) {{
      .halo, .wave, .orbit {{ animation: none; }}
      .packets {{ display: none; }}
    }}
  </style>
  <defs>
    <clipPath id="hd-frame"><rect width="{W}" height="{H}" rx="20"/></clipPath>
    <radialGradient id="hd-bg" cx=".35" cy="0" r="1.1">
      <stop offset="0" stop-color="#18191C"/>
      <stop offset=".7" stop-color="#111113"/>
    </radialGradient>
    <pattern id="hd-grid" width="24" height="24" patternUnits="userSpaceOnUse">
      <path d="M 24 0 H 0 V 24" fill="none" stroke="#FFFFFF" stroke-opacity=".045" stroke-width="1"/>
    </pattern>
    <radialGradient id="hd-grid-fade" cx=".78" cy=".5" r=".55">
      <stop offset="0" stop-color="#FFFFFF"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
    </radialGradient>
    <mask id="hd-grid-mask"><rect width="{W}" height="{H}" fill="url(#hd-grid-fade)"/></mask>
    <radialGradient id="hd-aura" gradientUnits="userSpaceOnUse" cx="160" cy="200" r="230">
      <stop offset="0" stop-color="{ACCENT}" stop-opacity=".16"/>
      <stop offset="1" stop-color="{ACCENT}" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="hd-relay-glow">
      <stop offset="0" stop-color="{ACCENT}" stop-opacity=".22"/>
      <stop offset="1" stop-color="{ACCENT}" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <g clip-path="url(#hd-frame)">
    <rect width="{W}" height="{H}" fill="url(#hd-bg)"/>
    <rect width="{W}" height="{H}" fill="url(#hd-grid)" mask="url(#hd-grid-mask)"/>
    <rect width="{W}" height="{H}" fill="url(#hd-aura)"/>
    {''.join(links)}
    <g class="packets">{''.join(packets)}</g>
    {relay_svg}{rl}
    {''.join(icons)}{''.join(labels)}
    {''.join(parts)}
  </g>
  <rect x=".5" y=".5" width="{W - 1}" height="{H - 1}" rx="19.5" fill="none" stroke="#FFFFFF" stroke-opacity=".08"/>
</svg>
'''


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--brand', default=os.path.join(REPO, '..', 'proanima-brand'))
    args = ap.parse_args()
    svg = build(os.path.abspath(args.brand))
    with open(OUT, 'w', encoding='utf-8', newline='\n') as fh:
        fh.write(svg)
    print(f'{OUT}: {len(svg.encode()) / 1024:.0f} KB')


if __name__ == '__main__':
    main()
