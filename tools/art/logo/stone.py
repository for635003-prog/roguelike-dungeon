"""Pixel stone renderer: face tones, bevel, depth, outline, texture, moss, soft shadow; glow helpers."""
import numpy as np
from PIL import Image, ImageFilter

BAYER = np.array([[0, 2], [3, 1]]) / 4.0


def sh(m, dy, dx):
    """Shift a bool mask (fill False)."""
    h, w = m.shape
    o = np.zeros_like(m)
    ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
    xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
    o[yd, xd] = m[ys, xs]
    return o


def dil(m, r=1, diag=True):
    o = m.copy()
    for _ in range(r):
        n = o.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)) + (((1, 1), (1, -1), (-1, 1), (-1, -1)) if diag else ()):
            n |= sh(o, dy, dx)
        o = n
    return o


def ero(m, r=1):
    return ~dil(~m, r, diag=False)


def lowfreq(shape, rng, cell=4):
    h, w = shape
    g = rng.random((h // cell + 3, w // cell + 3))
    im = Image.fromarray((g * 255).astype(np.uint8)).resize(((w // cell + 3) * cell, (h // cell + 3) * cell), Image.BILINEAR)
    return np.array(im)[:h, :w] / 255.0


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), float)
        self.a = np.zeros((h, w), float)
        self.solid = np.zeros((h, w), bool)
        self.glow = np.zeros((h, w, 4), float)

    def put(self, m, col, a=255):
        self.rgb[m] = col
        self.a[m] = a
        self.solid |= m

    def layer(self, elems, pal, rng, depth=2, texture=0.10, moss=0.0, cracks=0, rel_mode='elem'):
        """elems: list of bool masks (full canvas). Draw them as one stone layer."""
        face = np.zeros((self.h, self.w), bool)
        rel = np.zeros((self.h, self.w), float)
        for m in elems:
            face |= m
            ys = np.where(m.any(1))[0]
            if len(ys) == 0:
                continue
            y0, y1 = ys.min(), ys.max()
            r = (np.arange(self.h) - y0) / max(1, (y1 - y0))
            rel[m] = np.broadcast_to(r[:, None], m.shape)[m]
        side = np.zeros_like(face)
        side1 = sh(face, 1, 0) & ~face
        for k in range(1, depth + 1):
            side |= sh(face, k, 0)
        side &= ~face
        solid = face | side
        outline = dil(solid) & ~solid
        self.put(outline, pal['outline'])
        if depth:
            self.put(side, pal['side'][1])
            self.put(side1 & side, pal['side'][0])
        tones = pal['face']
        n = len(tones)
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        th = BAYER[yy % 2, xx % 2]
        idx = np.clip((rel * (n - 0.01) + (th - 0.5) * 0.9).astype(int), 0, n - 1)
        # texture patches: one tone darker
        lf = lowfreq(face.shape, rng, 3)
        idx = np.where(lf > 1 - texture * 3, np.minimum(idx + 1, n - 1), idx)
        spk = rng.random(face.shape)
        idx = np.where(spk < texture * 0.5, np.minimum(idx + 1, n - 1), idx)
        idx = np.where(spk > 1 - texture * 0.35, np.maximum(idx - 1, 0), idx)
        col = np.array(tones)[idx]
        self.rgb[face] = col[face]
        self.a[face] = 255
        self.solid |= face
        up = face & ~sh(face, 1, 0)
        left = face & ~sh(face, 0, 1)
        down = face & ~sh(face, -1, 0)
        right = face & ~sh(face, 0, -1)
        self.put(right & ~up, pal['edge_dark'])
        self.put(down & ~left, pal['edge_dark'])
        self.put(left & ~down, pal['face'][0])
        self.put(up, pal['hl'])
        inner = ero(face, 1)
        # cracks: short dark walks with a light lip
        for _ in range(cracks):
            ys, xs = np.where(inner)
            if len(ys) == 0:
                break
            i = rng.integers(len(ys))
            y, x = ys[i], xs[i]
            dx = rng.choice([-1, 1])
            for _ in range(rng.integers(2, 6)):
                if not inner[y, x]:
                    break
                self.rgb[y, x] = pal['crack']
                if y + 1 < self.h and inner[y + 1, x] and rng.random() < 0.5:
                    self.rgb[y + 1, x] = pal['face'][1]
                y += 1 if rng.random() < 0.6 else 0
                x += dx if rng.random() < 0.6 else 0
        if moss > 0:
            mf = lowfreq(face.shape, rng, 3)
            nearb = face & (dil(down, 2) | dil(side, 1))
            mm = nearb & (mf > 1 - moss) & (rng.random(face.shape) < 0.75)
            mi = rng.integers(0, len(pal['moss']), face.shape)
            mc = np.array(pal['moss'])[mi]
            self.rgb[mm] = mc[mm]
        return dict(face=face, side=side, solid=solid, outline=outline, inner=inner, down=down, up=up)

    def pebbles(self, n, rng, pal, near, avoid):
        """Loose stone chips: 1-2 px with outline, placed near `near` and not on `avoid`."""
        cand = dil(near, 4) & ~dil(self.solid, 1) & ~avoid
        ys, xs = np.where(cand)
        placed = 0
        tries = 0
        while placed < n and tries < 500 and len(ys):
            tries += 1
            i = rng.integers(len(ys))
            y, x = ys[i], xs[i]
            sz = rng.integers(1, 3)
            m = np.zeros_like(self.solid)
            m[y:y + sz, x:x + sz] = True
            if (dil(m, 1) & self.solid).any() or y + sz + 1 >= self.h or x + sz + 1 >= self.w or x < 1 or y < 1:
                continue
            o = dil(m) & ~m
            self.put(o, pal['outline'])
            self.put(m, pal['face'][rng.integers(1, len(pal['face']))])
            if sz == 2:
                self.put(m & ~sh(m, 1, 0), pal['hl'])
            placed += 1

    def shadow(self, strength=215, radius=1.6):
        s = dil(self.solid, 1)
        im = Image.fromarray((s * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
        b = np.array(im) / 255.0
        sa = np.clip(b * strength * 1.15, 0, strength)
        sa = np.round(sa / 8) * 8
        free = self.a == 0
        self.rgb[free] = 0
        self.a[free] = sa[free]

    # ---- glow layer ----
    def gpix(self, m, col, a=255):
        self.glow[m, :3] = col
        self.glow[m, 3] = np.maximum(self.glow[m, 3], a)

    def glow_lines(self, core, gpal, rng, bright_p=0.25, halo_on=None):
        halo = dil(core, 1, diag=False) & ~core
        if halo_on is not None:
            halo &= halo_on
        hm = halo & (self.glow[:, :, 3] == 0)
        self.glow[hm, :3] = gpal['halo'][:3]
        self.glow[hm, 3] = gpal['halo'][3]
        self.gpix(core, gpal['core'])
        br = core & (rng.random(core.shape) < bright_p)
        self.gpix(br, gpal['bright'])

    def image(self):
        out = np.dstack([self.rgb, self.a]).clip(0, 255).astype(np.uint8)
        return Image.fromarray(out, 'RGBA')

    def glow_image(self):
        return Image.fromarray(self.glow.clip(0, 255).astype(np.uint8), 'RGBA')


def vein(inner, rng, start=None, steps=None, dir_y=1, wander=0.35):
    """A crack that runs mostly along y through `inner`."""
    m = np.zeros_like(inner)
    ys, xs = np.where(inner)
    if len(ys) == 0:
        return m
    if start is None:
        top = ys.min() if dir_y > 0 else ys.max()
        sel = np.where(np.abs(ys - top) <= 2)[0]
        i = sel[rng.integers(len(sel))]
        y, x = ys[i], xs[i]
    else:
        y, x = start
    steps = steps or (ys.max() - ys.min())
    for _ in range(steps):
        if not inner[y, x]:
            break
        m[y, x] = True
        r = rng.random()
        nx = x + (rng.choice([-1, 1]) if r < wander else 0)
        if 0 <= nx < inner.shape[1] and inner[y, nx] and r < wander * 0.5:
            x = nx
            m[y, x] = True
            continue
        ny = y + dir_y
        if 0 <= ny < inner.shape[0] and 0 <= nx < inner.shape[1] and inner[ny, nx]:
            y, x = ny, nx
        elif 0 <= ny < inner.shape[0] and inner[ny, x]:
            y = ny
        else:
            break
    return m


def stem_vein(lm, rng, wander=0.3, branch=0.12, min_len=4):
    """A crack down the letter's longest stem: always long, stays inside, jitters by a pixel."""
    inner = ero(lm, 1)
    h, w = inner.shape
    best = []
    for x in np.where(inner.any(0))[0]:
        col = inner[:, x]
        y, run, start = 0, 0, 0
        while y < h:
            if col[y]:
                s = y
                while y < h and col[y]:
                    y += 1
                best.append((y - s, x, s, y))
            else:
                y += 1
    m = np.zeros_like(inner)
    if not best:
        return m
    best.sort(reverse=True)
    pick = best[rng.integers(min(3, len(best)))]
    ln, x, y0, y1 = pick
    if ln < min_len:
        return m
    y0 += rng.integers(0, 2)
    y1 -= rng.integers(0, 3)
    for y in range(y0, y1):
        m[y, x] = True
        if rng.random() < wander:
            nx = x + rng.choice([-1, 1])
            if 0 <= nx < w and inner[y, nx] and (y + 1 >= h or inner[y + 1, nx]):
                x = nx
                m[y, x] = True
        if rng.random() < branch:
            bx, by, d = x, y, rng.choice([-1, 1])
            for _ in range(rng.integers(2, 4)):
                bx += d; by += 1
                if 0 <= bx < w and 0 <= by < h and inner[by, bx]:
                    m[by, bx] = True
                else:
                    break
    return m
