"""The letterform style of the title: carved roman, bracketed wedge serifs, octagonal cuts."""

STYLE_A = dict(
    t=lambda h: max(3, round(h * 0.27)),
    tb=lambda h: max(2, round(h * 0.19)),
    sf=lambda h: 1 if h < 18 else 2,
    sh=lambda h: max(2, round(h * 0.13)),
    bs=lambda h: 1 if h < 18 else 2,
    round=lambda h: max(1, h // 5),
    kout=lambda h: (3, 3, 3, 3) if h >= 16 else (2, 2, 2, 2),
    kin=lambda h: 3 if h >= 18 else 2,
    wr={'*': 0.9, 'E': 0.7, 'L': 0.68, 'K': 0.86, 'R': 0.84, 'O': 0.98, 'G': 0.94,
        'D': 0.94, 'N': 0.96, 'U': 0.92},
    ndiag=lambda h: max(4, round(h * 0.3)),
    kdiag=lambda h: max(3, round(h * 0.3)),
    rdiag=lambda h: max(3, round(h * 0.29)),
)
