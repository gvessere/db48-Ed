#!/usr/bin/env python3
"""Make TerminusNNb-extra.json: the glyphs of tools/gendata.py's EXTRA
characters outside Latin-1 (arrows, Greek, math signs RPL shows), taken
from Terminus 4.39's ter-uNNb.bdf. The other glyphs come from
TerminusNNb.json (ASCII and Latin-1).

  python3 bdf_extra.py path/to/terminus-font-4.39

Each file maps a code point (as a string) to a glyph in the format of
the other JSON files: DWIDTH, BBh, BBox, BBoy, BITS, BITMAP (rows as
integers, BITS wide).
"""
import json
import os
import sys

CODEPOINTS = [0x2192, 0x2193, 0x2194, 0x2264, 0x2265, 0x2260, 0x2248,
              0x03C0, 0x03A3, 0x0394, 0x03A9, 0x03B1, 0x03B2, 0x03B8,
              0x03BB, 0x03BC, 0x03C3, 0x221E, 0x2026, 0x2208, 0x2032,
              # More of what RPL shows (command names, numbers, units)
              0x03A0, 0x0393, 0x2212, 0x2229, 0x222A, 0x2033, 0x2039,
              0x203A, 0x210F, 0x03A6, 0x03C1, 0x03BD, 0x03B4, 0x2640,
              0x2642]
HERE = os.path.dirname(os.path.abspath(__file__))


def glyphs(path, wanted):
    out, cur, bitmap = {}, None, None
    for line in open(path, encoding='latin-1'):
        w = line.split()
        if not w:
            continue
        if w[0] == 'ENCODING':
            cur = {} if int(w[1]) in wanted else None
            code = int(w[1])
        elif cur is None:
            continue
        elif w[0] == 'DWIDTH':
            cur['DWIDTH'] = int(w[1])
        elif w[0] == 'BBX':
            cur['BBh'], cur['BBox'], cur['BBoy'] = int(w[2]), int(w[3]), \
                int(w[4])
        elif w[0] == 'BITMAP':
            bitmap = []
        elif w[0] == 'ENDCHAR':
            cur['BITS'] = 4 * len(bitmap_hex[0]) if bitmap_hex else 8
            cur['BITMAP'] = bitmap
            out[str(code)] = cur
            cur, bitmap = None, None
        elif bitmap is not None:
            if not bitmap:
                bitmap_hex = []
            bitmap_hex.append(w[0])
            bitmap.append(int(w[0], 16))
    return out


def main():
    src = sys.argv[1]
    for size in (16, 20, 24, 28):
        g = glyphs(os.path.join(src, f'ter-u{size}b.bdf'), set(CODEPOINTS))
        missing = [hex(c) for c in CODEPOINTS if str(c) not in g]
        assert not missing, (size, missing)
        with open(os.path.join(HERE, f'Terminus{size}b-extra.json'),
                  'w') as f:
            json.dump(g, f)
        print(f'Terminus{size}b-extra.json: {len(g)} glyphs')


if __name__ == '__main__':
    main()
