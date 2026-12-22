"""Glyphs Terminus doesn't have, drawn for each of Ed's font sizes from
the Terminus glyphs of that size: what DB48x writes in RPL programs (the
superscript and subscript digits of numbers, the exponent mark, the
imaginary unit, double-struck sets, angles, circled letters...).

synth(ch, w, h, gf) -> rows of the glyph for a w x h cell (bit w-1-x is
pixel x), or None if this module doesn't draw it. gf(c) gives the rows of
a Terminus glyph of the same size.
"""

SUPER = {'\u2070': '0', '\u2074': '4', '\u2075': '5', '\u2076': '6',
         '\u2077': '7', '\u2078': '8', '\u2079': '9'}
SUB = {chr(0x2080 + d): str(d) for d in range(10)}
DOUBLE = {'\u2102': 'C', '\u211a': 'Q', '\u211d': 'R', '\u2148': 'i',
          '\u2149': 'j'}
CHARS = (''.join(SUPER) + '\u207b\u2073' + ''.join(SUB) + ''.join(DOUBLE)
         + '\u212e\u2202\u221b\u2220\u2221\u22bf\u24b9\u24e7')


def bbox(rows, w):
    ys = [y for y, r in enumerate(rows) if r]
    xs = [x for x in range(w) if any(r >> (w - 1 - x) & 1 for r in rows)]
    return min(xs), min(ys), max(xs), max(ys)


def pix(rows, w, x, y):
    return 0 <= x < w and 0 <= y < len(rows) and rows[y] >> (w - 1 - x) & 1


def setpx(rows, w, x, y):
    if 0 <= x < w - 1 and 0 <= y < len(rows):
        rows[y] |= 1 << (w - 1 - x)


def shrink(src, w, tw, th, cut=0.34):
    """A glyph's ink, scaled into a tw x th box -> [[0/1] * tw] * th"""
    x0, y0, x1, y1 = bbox(src, w)
    sw, sh = x1 - x0 + 1, y1 - y0 + 1
    out = []
    for j in range(th):
        row = []
        for i in range(tw):
            fx0, fx1 = x0 + i * sw / tw, x0 + (i + 1) * sw / tw
            fy0, fy1 = y0 + j * sh / th, y0 + (j + 1) * sh / th
            ink = area = 0.0
            y = int(fy0)
            while y < fy1:
                ya = min(fy1, y + 1) - max(fy0, y)
                x = int(fx0)
                while x < fx1:
                    xa = min(fx1, x + 1) - max(fx0, x)
                    ink += xa * ya * pix(src, w, x, y)
                    area += xa * ya
                    x += 1
                y += 1
            row.append(1 if area and ink / area >= cut else 0)
        out.append(row)
    return out


# Digits for the smaller sizes, where shrinking blurs them: 4 x 5, and a
# 6th row (the middle one doubled) for 4 x 6
TINY = {'0': '6999 6', '1': '2622 7', '2': 'E168 F', '3': 'E161 E',
        '4': '99F1 1', '5': 'F8E1 E', '6': '68E9 6', '7': 'F124 4',
        '8': '6969 6', '9': '6971 6'}


def tiny(d, th):
    rows = [int(c, 16) for c in TINY[d].replace(' ', '')]
    if th >= 6:
        rows.insert(2 if d in '0147' else 3, rows[2 if d in '0147' else 2])
    return [[r >> (3 - i) & 1 for i in range(4)] for r in rows[:th]]


def paste(rows, w, small, x, y):
    for j, r in enumerate(small):
        for i, v in enumerate(r):
            if v:
                setpx(rows, w, x + i, y + j)


def line(rows, w, x0, y0, x1, y1, thick=1):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for k in range(n + 1):
        x = round(x0 + (x1 - x0) * k / n)
        y = round(y0 + (y1 - y0) * k / n)
        for t in range(thick):
            setpx(rows, w, x + t, y)


def synth(ch, w, h, gf):
    if ch not in CHARS:
        return None
    rows = [0] * h
    cap = gf('X')
    _, top, _, base = bbox(cap, w)           # capitals' rows
    two = gf('\xb2')                          # Terminus's superscript 2:
    sx0, sy0, sx1, sy1 = bbox(two, w)         # the superscripts' box
    tw, th = sx1 - sx0 + 1, sy1 - sy0 + 1
    thick = 2 if w >= 14 else 1               # (strokes, the bigger sizes)
    if ch in SUPER or ch in SUB:
        d = SUPER.get(ch) or SUB[ch]
        small = (tiny(d, th) if th <= 6 else
                 shrink(gf(d), w, tw, th))
        y = sy0 if ch in SUPER else min(h - th, base + 1 - th // 2)
        paste(rows, w, small, sx0, y)
    elif ch == '\u207b':                      # superscript minus
        y = sy0 + th // 2
        for t in range(thick):
            line(rows, w, sx0, y + t, sx1 - 1, y + t)
    elif ch == '\u2073':                      # DB48x's exponent mark: a
        ew = max(3, tw - 1)                   # small E
        for t in range(thick):
            line(rows, w, sx0 + t, sy0, sx0 + t, sy0 + th - 1)
            line(rows, w, sx0, sy0 + t, sx0 + ew - 1, sy0 + t)
            line(rows, w, sx0, sy0 + th - 1 - t, sx0 + ew - 1,
                 sy0 + th - 1 - t)
        line(rows, w, sx0, sy0 + th // 2, sx0 + ew - 2, sy0 + th // 2)
    elif ch in DOUBLE:                        # double-struck: the stem in
        rows = gf(DOUBLE[ch])[:]              # two lines
        x0, y0, x1, y1 = bbox(rows, w)
        for y in range(h):
            r = rows[y]
            if not r:
                continue
            left = next(x for x in range(w) if pix(rows, w, x, y))
            if left == x0 and pix(rows, w, left + 1, y):
                rows[y] &= ~(1 << (w - 1 - (left + 1)))
                setpx(rows, w, left + 2, y)
        if ch in '\u2148\u2149':              # (i, j: their dot too)
            pass
    elif ch == '\u212e':                      # estimated: an e
        rows = gf('e')[:]
    elif ch == '\u2202':                      # partial: Terminus's eth
        rows = gf('\xf0')[:]
    elif ch == '\u221b':                      # cube root: a small 3 by a
        r = gf('\u221a') if any(gf('\u221a')) else None
        rows = r[:] if r else [0] * h
        if not any(rows):                     # (√ is drawn: as gendata)
            mid = (top + base) / 2
            xs, xm = w - 2, max(1, (w - 2) // 3)
            line(rows, w, 0, round(mid), xm, base)
            line(rows, w, xm, base, xs - 1, top)
            line(rows, w, xs - 1, top, xs, top)
        small = shrink(gf('3'), w, max(3, tw - 2), max(4, th - 1))
        paste(rows, w, small, 0, max(0, top - 2))
    elif ch in '\u2220\u2221':                # angle: a base and a slope
        xr = w - 2
        for t in range(thick):
            line(rows, w, 0, base - t, xr, base - t)
        line(rows, w, 0, base, xr - 1, top + (base - top) // 4, thick)
        if ch == '\u2221':                    # measured: an arc
            r = (w - 2) * 0.6
            for k in range(13):
                import math
                a = math.radians(k * 50 / 12)
                setpx(rows, w, round(r * math.cos(a)),
                      round(base - r * math.sin(a)))
    elif ch == '\u22bf':                      # right triangle
        xr = w - 2
        for t in range(thick):
            line(rows, w, 0, base - t, xr, base - t)
            line(rows, w, xr - t, top, xr - t, base)
        line(rows, w, 0, base, xr, top, thick)
    elif ch in '\u24b9\u24e7':                # circled letters: a ring
        import math
        cx, cy = (w - 2) / 2, (top + base) / 2
        r = min((w - 1) / 2, (base - top + 3) / 2)
        for y in range(h):
            for x in range(w - 1):
                d = math.hypot(x - cx, y - cy)
                if r - thick <= d <= r + 0.3:
                    setpx(rows, w, x, y)
        inner = max(3, round(r * 1.05))
        small = shrink(gf('D' if ch == '\u24b9' else 'x'), w,
                       max(3, inner - 1), inner)
        paste(rows, w, small, round(cx - (inner - 1) / 2 + 0.5) - 0,
              round(cy - inner / 2 + 0.5))
    return rows
