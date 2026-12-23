#!/usr/bin/env python3
"""Procura quadros que piscam em uma gravação: um quadro muito diferente dos dois vizinhos, que são parecidos entre si.
Uso: pisca.py pasta primeiro ultimo"""
import sys, os
import numpy as np
from PIL import Image
d, a, b = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
def le(n):
    p = os.path.join(d, "q%08d.png" % n)
    return np.asarray(Image.open(p).convert("RGB").reduce(8), np.float32) if os.path.exists(p) else None
v = [le(a), le(a + 1)]; achou = 0; m = []
for n in range(a + 2, b + 1):
    q = le(n)
    if q is None: break
    x, y = v; e1 = np.abs(y - x); e2 = np.abs(q - y); viz = np.abs(q - x); m.append(float(e2.mean()))
    # por região de 25x28 pontos: pega também um pisca pequeno, como uma árvore que some
    pior = np.minimum(e1, e2).mean(2) - viz.mean(2); h, w = pior.shape; g = pior[:h // 7 * 7, :w // 8 * 8].reshape(h // 7, 7, w // 8, 8).mean((1, 3)); r = float(g.max())
    if r > 9.0:
        i, j = np.unravel_index(g.argmax(), g.shape); achou += 1; print("quadro %d pisca: %.1f em x=%d y=%d; quadro todo %.1f" % (n - 1, r, (j * 8 + 4) * 8, (i * 7 + 3) * 8, float((np.minimum(e1, e2) - viz).mean())))
    v = [y, q]
print("%d quadros vistos, %d com pisca, mudança média %.2f, maior %.1f" % (len(m) + 2, achou, np.mean(m), max(m)))
