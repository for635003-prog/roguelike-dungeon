"""Hand-built pixel letterforms for the "Roguelike Dungeon" title.

Every glyph is drawn from rectangles and per-row diagonal spans, then its convex corners are
cut and its concave corners filled (chamfer), so one description gives crisp pixel letters at
any cap height. A style (styles.py) sets the proportions, serifs and the cut of the corners.
"""
import numpy as np


def runs(m):
    """Consecutive filled run lengths (inclusive) in the four directions."""
    h, w = m.shape
    up = np.zeros((h, w), int); dn = np.zeros((h, w), int)
    lf = np.zeros((h, w), int); rt = np.zeros((h, w), int)
    mi = m.astype(int)
    for y in range(h):
        up[y] = mi[y] * ((up[y - 1] if y else 0) + 1)
    for y in range(h - 1, -1, -1):
        dn[y] = mi[y] * ((dn[y + 1] if y < h - 1 else 0) + 1)
    for x in range(w):
        lf[:, x] = mi[:, x] * ((lf[:, x - 1] if x else 0) + 1)
    for x in range(w - 1, -1, -1):
        rt[:, x] = mi[:, x] * ((rt[:, x + 1] if x < w - 1 else 0) + 1)
    return up, dn, lf, rt


def cut_corners(m, ktl, ktr, kbl, kbr):
    """Remove convex corner triangles. k = side + 1 (k<=1 does nothing)."""
    up, dn, lf, rt = runs(m)
    out = m.copy()
    if ktl > 1: out &= ~(m & (up + lf <= ktl))
    if ktr > 1: out &= ~(m & (up + rt <= ktr))
    if kbl > 1: out &= ~(m & (dn + lf <= kbl))
    if kbr > 1: out &= ~(m & (dn + rt <= kbr))
    return out


def chamfer(m, kout, kin):
    """kout: (tl,tr,bl,br) for convex corners; kin: fill size for concave corners/counters."""
    P = 6
    pm = np.pad(m, P)
    pm = cut_corners(pm, *kout)
    if kin > 1:
        comp = ~pm
        comp2 = cut_corners(comp, kin, kin, kin, kin)
        pm = pm | (comp & ~comp2)
    return pm[P:-P, P:-P]


class Pen:
    def __init__(self, w, h):
        self.m = np.zeros((h, w), bool)
        self.w, self.h = w, h

    def rect(self, x0, y0, x1, y1, on=True):
        x0, y0 = max(0, int(x0)), max(0, int(y0))
        x1, y1 = min(self.w, int(x1)), min(self.h, int(y1))
        if x1 > x0 and y1 > y0:
            self.m[y0:y1, x0:x1] = on

    def diag(self, xa, ya, xb, yb, th, on=True):
        """Per-row span of horizontal width th whose left edge runs from (xa,ya) to (xb,yb)."""
        if ya > yb:
            xa, ya, xb, yb = xb, yb, xa, ya
        for y in range(int(ya), int(yb) + 1):
            f = 0 if yb == ya else (y - ya) / (yb - ya)
            x = int(round(xa + (xb - xa) * f))
            self.rect(x, y, x + th, y + 1, on)


# style: dict(t=stem, tb=bar, sf=serif overhang, sh=serif height, bs=bar-end spur,
#             kout=(tl,tr,bl,br), kin, round=bowl corner cut, wr=width ratios per glyph)

def glyph(ch, h, st):
    t, tb, sf, sh, bs = st['t'], st['tb'], st['sf'], st['sh'], st['bs']
    rc = st['round']
    W = int(round(h * st['wr'].get(ch, st['wr']['*'])))
    if ch == 'I':
        W = t
    L = sf
    p = Pen(W + 2 * sf, h)
    my = (h - tb) // 2 + st.get('mid', 0)   # top of the middle bar

    def stem(x0, x1, top=(1, 1), bot=(1, 1)):
        p.rect(x0, 0, x1, h)
        if sf:
            p.rect(x0 - sf * top[0], 0, x1 + sf * top[1], sh)
            p.rect(x0 - sf * bot[0], h - sh, x1 + sf * bot[1], h)

    def ring(x0, y0, x1, y1, ktl, ktr, kbl, kbr, ti, tbi):
        o = Pen(p.w, p.h); o.rect(x0, y0, x1, y1)
        om = cut_corners(np.pad(o.m, 6), ktl, ktr, kbl, kbr)[6:-6, 6:-6]
        i = Pen(p.w, p.h); i.rect(x0 + ti, y0 + tbi, x1 - ti, y1 - tbi)
        sh_ = lambda k: max(1, k - max(1, ti // 2) - 1) if k > 1 else 1
        im = cut_corners(np.pad(i.m, 6), sh_(ktl), sh_(ktr), sh_(kbl), sh_(kbr))[6:-6, 6:-6]
        p.m |= om & ~im

    R = L + W
    if ch == 'I':
        stem(L, R)
    elif ch == 'L':
        stem(L, L + t, bot=(1, 0))
        p.rect(L, h - tb, R, h)
        if bs: p.rect(R - max(2, t - 1), h - tb - bs, R, h)
    elif ch == 'E':
        stem(L, L + t, top=(1, 0), bot=(1, 0))
        p.rect(L, 0, R, tb)
        p.rect(L, h - tb, R, h)
        mw = int(round(W * st.get('emid', 0.78)))
        p.rect(L, my, L + mw, my + tb)
        if bs:
            p.rect(R - max(2, t - 1), 0, R, tb + bs)
            p.rect(R - max(2, t - 1), h - tb - bs, R, h)
    elif ch == 'D':
        ring(L, 0, R, h, 1, rc + 2, 1, rc + 2, t, tb)
        if sf:
            p.rect(L - sf, 0, L, sh); p.rect(L - sf, h - sh, L, h)
    elif ch == 'O':
        ring(L, 0, R, h, rc + 2, rc + 2, rc + 2, rc + 2, t, tb)
    elif ch == 'G':
        ring(L, 0, R, h, rc + 2, rc + 2, rc + 2, rc + 2, t, tb)
        g0 = tb + (bs if h >= 20 else 0)
        gy = max(my + 1, g0 + 3) + st.get('gdrop', 0)
        p.rect(R - t, g0, R, gy, on=False)
        p.rect(L + W // 2, gy, R, gy + tb)
        p.rect(R - t, gy, R, h - 2)
    elif ch == 'U':
        ring(L, -h, R, h, 1, 1, rc + 2, rc + 2, t, tb)
        if sf:
            p.rect(L - sf, 0, L + t + sf, sh); p.rect(R - t - sf, 0, R + sf, sh)
    elif ch == 'N':
        ts = st.get('nstem', t)
        td = st.get('ndiag', t + 1)
        stem(L, L + ts, bot=(1, 1))
        stem(R - ts, R, top=(1, 1))
        p.diag(L, 0, R - td, h - 1, td)
    elif ch == 'K':
        td = st.get('kdiag', t + 1)
        stem(L, L + t, top=(1, 0), bot=(1, 0))
        ky = h // 2
        p.diag(L + t - 1, ky, R - td, 0, td)
        p.diag(L + t - 1, ky - 1, R - td, h - 1, td)
        if sf:
            p.rect(R - td - sf, 0, R + sf, sh)
            p.rect(R - td - sf, h - sh, R + sf, h)
    elif ch == 'R':
        td = st.get('rdiag', t + 1)
        stem(L, L + t, top=(1, 0), bot=(1, 1))
        ring(L, 0, R, my + tb, 1, rc + 2, 1, rc + 1, t, tb)
        p.diag(L + W // 2 - 1, my + tb - 1, R - td, h - 1, td)
        if sf:
            p.rect(R - td - sf, h - sh, R + sf, h)
    elif ch == ' ':
        return np.zeros((h, max(2, h // 3)), bool)
    m = chamfer(p.m, st['kout'], st['kin'])
    return m


def word(text, h, st, gap):
    gs = [glyph(c, h, st) for c in text]
    W = sum(g.shape[1] for g in gs) + gap * (len(gs) - 1)
    out = np.zeros((h, W), bool)
    x = 0
    boxes = []
    for g in gs:
        out[:, x:x + g.shape[1]] |= g
        boxes.append((x, g.shape[1]))
        x += g.shape[1] + gap
    return out, boxes


def scaled(base, h):
    """Style parameters scaled to a cap height."""
    st = dict(base)
    for k in ('t', 'tb', 'sf', 'sh', 'bs', 'round', 'nstem', 'ndiag', 'kdiag', 'rdiag', 'mid', 'gdrop'):
        if k in st and callable(st[k]):
            st[k] = st[k](h)
    if callable(st.get('kout')):
        st['kout'] = st['kout'](h)
    if callable(st.get('kin')):
        st['kin'] = st['kin'](h)
    st['kout'] = tuple(min(k, st['t']) for k in st['kout'])
    return st
