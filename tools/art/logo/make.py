"""Draws this game's title logo (issue #115, docs/DECISIONS.md D8) into the original's banner sheet.

The letters are hand-built pixel forms (glyphs.py), rendered as green carved stone with glowing
veins (stone.py): no font file and no image generator. The four title rects of the original's
interfaces/banners.png (BannerSprites: TITLE_PORT, TITLE_GLOW_PORT, TITLE_LAND, TITLE_GLOW_LAND)
are replaced; every other pixel stays the original's. The sheet is written where
tools/assets/bake.py takes it in place of the original's file.

    python tools/art/logo/make.py [original assets dir] [output png]

Defaults: ../spd-reference/core/src/main/assets and assets/overrides/interfaces/banners.png, both
from the repository root. Needs numpy and Pillow. The seeds are fixed, so a rebuild gives the same
pixels.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glyphs import word, scaled  # noqa: E402
from styles import STYLE_A  # noqa: E402
from stone import Canvas, dil, ero, sh, stem_vein  # noqa: E402

SIZES = {'port': (139, 100), 'land': (240, 57)}
# where each image goes in banners.png: the left and top of BannerSprites' rects
RECTS = {'port': (0, 0), 'port_glow': (139, 0), 'land': (0, 100), 'land_glow': (240, 100)}
SEEDS = {'port': 11, 'land': 12}

PAL = dict(outline=(14, 18, 10), side=[(56, 62, 42), (38, 43, 29)],
           face=[(166, 176, 138), (148, 158, 121), (130, 140, 105), (113, 122, 90), (96, 104, 75)],
           hl=(214, 222, 190), edge_dark=(74, 81, 58), crack=(58, 64, 44),
           moss=[(62, 108, 46), (82, 134, 56), (108, 158, 68)])
GLOW = dict(core=(52, 160, 70), bright=(120, 205, 130), halo=(48, 150, 66, 51))


def place_word(W, H, text, h, st, gap, cx, y):
    m, boxes = word(text, h, scaled(st, h), gap)
    x0 = int(round(cx - m.shape[1] / 2))
    letters = []
    for bx, bw in boxes:
        lm = np.zeros((H, W), bool)
        part = m[:, bx:bx + bw]
        if not part.any():
            continue
        lm[y:y + h, x0 + bx:x0 + bx + bw] = part
        letters.append(lm)
    return letters, (x0, x0 + m.shape[1])


def fit(text, st, gap, maxw, hmax):
    for h in range(hmax, 6, -1):
        m, _ = word(text, h, scaled(st, h), gap)
        if m.shape[1] <= maxw:
            return h
    return 7


def diamond(W, H, cx, cy, r):
    yy, xx = np.mgrid[0:H, 0:W]
    return (np.abs(xx - cx) + np.abs(yy - cy)) <= r


def torch_zone(W, H, kind):
    """Where TitleScene's two torches burn over the logo: no pebbles there."""
    z = np.zeros((H, W), bool)
    if kind == 'land':
        z[0:22, 16:42] = True
        z[0:22, W - 42:W - 16] = True
    else:
        z[30:58, 4:28] = True
        z[30:58, W - 28:W - 4] = True
    return z


def spans(*lines):
    z = None
    for ls in lines:
        u = np.zeros_like(ls[0])
        for m in ls:
            u |= m
        ys, xs = np.where(u)
        r = np.zeros_like(u)
        r[max(0, ys.min() - 5):ys.max() + 4, max(0, xs.min() - 3):xs.max() + 4] = True
        z = r if z is None else (z | r)
    return z


def title(kind):
    """The title and its glow for 'port' or 'land': green carved stone, glowing veins."""
    rng = np.random.default_rng(SEEDS[kind])
    W, H = SIZES[kind]
    cv = Canvas(W, H)
    if kind == 'land':
        h2 = fit('DUNGEON', STYLE_A, 4, 204, 23)
        l2, _ = place_word(W, H, 'DUNGEON', h2, STYLE_A, 4, W / 2, 24)
        h1 = 13
        l1, (a1, b1) = place_word(W, H, 'ROGUELIKE', h1, STYLE_A, 2, W / 2, 4)
        cy = 4 + h1 // 2
        gems = [diamond(W, H, a1 - 9, cy, 3), diamond(W, H, b1 + 8, cy, 3)]
        bars = []
    else:
        h1 = fit('ROGUELIKE', STYLE_A, 2, 133, 18)
        l1, _ = place_word(W, H, 'ROGUELIKE', h1, STYLE_A, 2, W / 2, 17)
        h2 = fit('DUNGEON', STYLE_A, 3, 131, 27)
        l2, _ = place_word(W, H, 'DUNGEON', h2, STYLE_A, 3, W / 2, 65)
        cy = 51
        gems = [diamond(W, H, W // 2, cy, 6)]
        bars = []
        for side in (-1, 1):
            b = np.zeros((H, W), bool)
            for i in range(28):
                x = W // 2 + side * (9 + i)
                half = 1 if i < 20 else 0
                b[cy - half:cy + half + 1, x] = True
            b |= diamond(W, H, W // 2 + side * 41, cy, 1)
            bars.append(b)
    big = cv.layer(l2, PAL, rng, depth=2, texture=0.12, moss=0.30, cracks=6)
    small = cv.layer(l1, PAL, rng, depth=1, texture=0.10, moss=0.22, cracks=2)
    orn = cv.layer(bars + gems, PAL, rng, depth=1, texture=0.05, moss=0.0)
    # gem: dark socket on the face; glow fills it
    sockets = [ero(g, 1) for g in gems]
    for s in sockets:
        cv.put(s, (40, 70, 44))
        cv.put(s & ~sh(s, 1, 0), (70, 110, 70))
    allface = big['face'] | small['face'] | orn['face']
    cv.pebbles(0, rng, PAL, big['face'] | small['face'], torch_zone(W, H, kind) | spans(l1, l2))
    cv.shadow()
    # glow: veins down the stems of every letter
    core = np.zeros((H, W), bool)
    for i, lm in enumerate(l2):
        core |= stem_vein(lm, rng, wander=0.3, branch=0.15)
        if i % 2 == 1:
            core |= stem_vein(lm, rng, wander=0.3, branch=0.1)
    for lm in l1:
        core |= stem_vein(lm, rng, wander=0.2, branch=0.0)
    for s in sockets:
        core |= s
    for b in bars:
        core |= ero(b, 1) & ~dil(sockets[0], 1) if sockets else ero(b, 1)
    # carve the veins faintly so the cracks read even when the glow fades out
    darker = core & allface
    cv.rgb[darker] = cv.rgb[darker] * 0.82
    cv.glow_lines(core, GLOW, rng, bright_p=0.22, halo_on=allface)
    t, g = cv.image(), cv.glow_image()
    assert t.size == SIZES[kind] and g.size == SIZES[kind]
    return t, g


def main():
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
    src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, '..', 'spd-reference', 'core', 'src',
                                                             'main', 'assets')
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(root, 'assets', 'overrides', 'interfaces',
                                                             'banners.png')
    sheet = Image.open(os.path.join(src, 'interfaces', 'banners.png')).convert('RGBA')
    tp, gp = title('port')
    tl, gl = title('land')
    for key, im in (('port', tp), ('port_glow', gp), ('land', tl), ('land_glow', gl)):
        sheet.paste(im, RECTS[key])
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out)
    print('wrote', out)


if __name__ == '__main__':
    main()
