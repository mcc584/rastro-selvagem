"""Clareia as fotos escuras dos menus (assets/ui/itens e bichos), que aparecem pequenas sobre fundo escuro.
Cada foto é tratada uma vez só: o PNG leva a marca "claro". Uso: python3 clareia_fotos.py [nome ...]"""
import sys, glob, os, numpy as np
from PIL import Image, PngImagePlugin
AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'ui')
ALVO = {'itens': 112., 'bichos': 100.}
for pasta, alvo in ALVO.items():
    for f in sorted(glob.glob(os.path.join(AQUI, pasta, '*.png'))):
        n = os.path.basename(f)[:-4]; im = Image.open(f)
        if im.info.get('claro') or (len(sys.argv) > 1 and n not in sys.argv[1:]): continue
        a = np.asarray(im.convert('RGBA')).astype(np.float64) / 255.; m = a[..., 3] > .5; luz = lambda c: (c @ [.299, .587, .114])[m].mean() * 255.
        c = a[..., :3]; antes = luz(c); g = 1.
        while luz(c ** g) < alvo and g > .55: g -= .01
        o = c ** g; y = (o @ [.299, .587, .114])[..., None]; o = np.clip(y + (o - y) * (1. + (1. - g) * .5), 0, 1)      # a curva desbota um pouco; devolve a cor
        q = PngImagePlugin.PngInfo(); q.add_text('claro', '%.2f' % g); Image.fromarray((np.dstack([o, a[..., 3]]) * 255. + .5).astype(np.uint8)).save(f, pnginfo=q)
        print('%-14s %3d -> %3d (curva %.2f)' % (n, antes, luz(o), g))
