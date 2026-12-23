"""confere as estradas dos mapas: curva mínima, vai e volta em cima de si mesma, rampa, água sem ponte, repetição de estrada já existente"""
import json, os, sys, numpy as np
from scipy.spatial import cKDTree
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/maps/')
for m in sys.argv[1:] or ['serra', 'pantanal', 'savana']:
    d = json.load(open(R + m + '/mapa.json')); h = np.fromfile(R + m + '/altura.bin', '<f4'); n = int(len(h) ** .5); h = h.reshape(n, n); wl = np.fromfile(R + m + '/agua.bin', '<f4'); w = int(len(wl) ** .5); wl = wl.reshape(w, w)
    from PIL import Image
    fl = np.asarray(Image.open(R + m + '/correnteza.png'))[..., 3]
    H = lambda p: h[np.clip(((p[:, 1] + 2048) / 2).round().astype(int), 0, n - 1), np.clip(((p[:, 0] + 2048) / 2).round().astype(int), 0, n - 1)]
    iw = lambda p: (np.clip(((p[:, 1] + 2048) / 4).round().astype(int), 0, w - 1), np.clip(((p[:, 0] + 2048) / 4).round().astype(int), 0, w - 1))
    old = None
    for k, r in enumerate(d['roads']):
        p = np.array(r, float); q = p[np.r_[True, np.hypot(*np.diff(p, axis=0).T) > .4]]; s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; u = np.stack([np.interp(np.arange(0, s[-1], 3.), s, q[:, i]) for i in (0, 1)], 1); t = np.diff(u, axis=0); a = np.unwrap(np.arctan2(t[:, 1], t[:, 0]))
        c = np.abs(a[5:] - a[:-5]) / 15. if len(a) > 6 else np.zeros(1); rm = 1 / max(c.max(), 1e-4); im = int(np.argmax(c)) + 2
        T = cKDTree(u); vv = [(i, j) for i, j in T.query_pairs(4.) if abs(i - j) > 10]
        no = np.zeros(len(u), bool)
        for e in d['pontes']:
            A, B = np.array(e['a']), np.array(e['b']); L = np.hypot(*(B - A)); x = (B - A) / L; tt = (u - A) @ x; oo = np.abs((u - A) @ np.array([-x[1], x[0]])); no |= (tt > -4) & (tt < L + 4) & (oo < 3)
        jj, ii = iw(u); ag = (fl[jj, ii] > 128) & (wl[jj, ii] - H(u) > .25) & ~no; y = H(u); g = np.where(no[1:] | no[:-1], 0, np.abs(np.diff(y)) / 3.)
        rep = 0. if old is None else float((cKDTree(old).query(u)[0] < 5).mean())
        print('%s %d: %4.0f m, curva mínima %4.1f m em (%.0f,%.0f), volta sobre si %d, rampa %.2f, água sem ponte %d, já existia %.0f%%%s' % (m, k, s[-1], rm, u[im][0], u[im][1], len(vv), g.max(), ag.sum(), rep * 100, '   <<<' if rm < 8 or vv or ag.sum() or g.max() > .42 or rep > .15 else ''))
        old = u if old is None else np.vstack([old, u])
