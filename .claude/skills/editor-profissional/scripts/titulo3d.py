"""Título ou logo em 3D, com luz de estúdio, entrada animada e fundo transparente ou de cor. Serve também de ponto de partida para outras cenas.

blender -b --factory-startup -P titulo3d.py -- --texto "MARCA" --saida quadros/ [--quadro 1920x1080] [--fps 30] [--dur 3]
    [--cor 0.9,0.35,0.05] [--fundo 0.02,0.02,0.03] [--fonte arquivo.ttf] [--svg logo.svg] [--amostras 48] [--so 45]

--so N desenha só o quadro N: use antes de mandar tudo. Sem --fundo, o PNG sai transparente.
"""
import argparse
import math
import os
import sys

import bpy

x = argparse.ArgumentParser(prog="titulo3d.py")
x.add_argument("--texto", default="TÍTULO")
x.add_argument("--svg")
x.add_argument("--fonte")
x.add_argument("--saida", required=True)
x.add_argument("--quadro", default="1920x1080")
x.add_argument("--fps", type=int, default=30)
x.add_argument("--dur", type=float, default=3)
x.add_argument("--cor", default="0.9,0.35,0.05")
x.add_argument("--fundo")
x.add_argument("--amostras", type=int, default=48)
x.add_argument("--so", type=int)
a = x.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
cor = lambda t: tuple(float(v) for v in t.split(","))

bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
larg, alt = (int(v) for v in a.quadro.split("x"))
ultimo = max(2, round(a.dur * a.fps))

# peça: texto ou contorno de um SVG, com espessura e canto chanfrado (é o canto que pega a luz)
if a.svg:
    bpy.ops.import_curve.svg(filepath=os.path.abspath(a.svg))
    curvas = [o for o in bpy.context.selected_objects if o.type == "CURVE"]
else:
    dado = bpy.data.curves.new("titulo", "FONT")
    dado.body, dado.align_x, dado.align_y = a.texto, "CENTER", "CENTER"
    if a.fonte:
        dado.font = bpy.data.fonts.load(os.path.abspath(a.fonte))
    peca = bpy.data.objects.new("titulo", dado)
    cena.collection.objects.link(peca)
    curvas = [peca]
if not curvas:
    sys.exit("ERRADO: nada para desenhar")
metal = bpy.data.materials.new("metal")
metal.use_nodes = True
no = metal.node_tree.nodes["Principled BSDF"]
for nome, valor in (("Base Color", (*cor(a.cor), 1)), ("Metallic", 0.85), ("Roughness", 0.28)):
    no.inputs[nome].default_value = valor

raiz = bpy.data.objects.new("raiz", None)
cena.collection.objects.link(raiz)
bpy.context.view_layer.update()
cantos = [o.matrix_world @ v.co if hasattr(v, "co") else o.matrix_world @ __import__("mathutils").Vector(v) for o in curvas for v in o.bound_box]
meio = [(min(c[i] for c in cantos) + max(c[i] for c in cantos)) / 2 for i in range(3)]
largura, altura = (max(max(c[i] for c in cantos) - min(c[i] for c in cantos), 1e-6) for i in (0, 1))
escala = 4.0 / largura if largura / altura > larg / alt else 4.0 * alt / larg / altura
for o in curvas:
    o.data.extrude, o.data.bevel_depth, o.data.bevel_resolution = 0.12 / escala, 0.018 / escala, 4
    o.data.materials.clear()
    o.data.materials.append(metal)
    o.location = [(o.location[i] - meio[i]) * escala for i in range(3)]
    o.scale = [s * escala for s in o.scale]
    o.parent = raiz
raiz.rotation_euler = (math.radians(90), 0, 0)

# câmera: enquadra 4 unidades de largura com 20% de folga
cam = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
cam.data.lens, cam.data.sensor_fit = 50, "HORIZONTAL"
cam.location = (0, -4.0 * 1.2 * 50 / 36, 0)
cam.rotation_euler = (math.radians(90), 0, 0)
cena.collection.objects.link(cam)
cena.camera = cam

# luz de estúdio: principal, preenchimento e contorno, mais um céu fraco para o metal ter o que refletir
for nome, lugar, forca, tam in (("principal", (-3, -4, 3.5), 420, 2.0), ("preenchimento", (4, -3, 0.5), 130, 3.0), ("contorno", (0.5, 3.5, 3), 500, 1.5)):
    luz = bpy.data.lights.new(nome, "AREA")
    luz.energy, luz.size = forca, tam
    o = bpy.data.objects.new(nome, luz)
    o.location = lugar
    alvo = o.constraints.new("TRACK_TO")
    alvo.target, alvo.track_axis, alvo.up_axis = raiz, "TRACK_NEGATIVE_Z", "UP_Y"
    cena.collection.objects.link(o)
mundo = bpy.data.worlds.new("mundo")
mundo.use_nodes = True
mundo.node_tree.nodes["Background"].inputs[0].default_value = (*(cor(a.fundo) if a.fundo else (0.55, 0.6, 0.7)), 1)
mundo.node_tree.nodes["Background"].inputs[1].default_value = 1.0 if a.fundo else 0.35
cena.world = mundo

# entrada: gira e cresce até assentar, depois deriva devagar para não parar de vez
assenta = max(2, round(ultimo * 0.4))
for quadro, giro, tam in ((1, -70, 0.55), (assenta, 0, 1.0), (ultimo, 9, 1.03)):
    raiz.rotation_euler[2] = math.radians(giro)
    raiz.scale = (tam, tam, tam)
    raiz.keyframe_insert("rotation_euler", index=2, frame=quadro)
    raiz.keyframe_insert("scale", frame=quadro)
for curva in raiz.animation_data.action.fcurves:
    for p in curva.keyframe_points:
        p.interpolation, p.easing = "CUBIC", "EASE_OUT"

r = cena.render
r.engine = "CYCLES"                       # o EEVEE precisa de placa de vídeo ou tela; o Cycles roda na CPU
cena.cycles.device, cena.cycles.samples = "CPU", a.amostras
cena.cycles.use_denoising = bool(getattr(bpy.app.build_options, "openimagedenoise", False))
cena.cycles.seed, cena.cycles.use_animated_seed = 1, True
r.resolution_x, r.resolution_y, r.resolution_percentage, r.fps = larg, alt, 100, a.fps
r.film_transparent = not a.fundo
r.use_motion_blur = True
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGB" if a.fundo else "RGBA"
cena.view_settings.view_transform = "AgX" if "AgX" in cena.view_settings.bl_rna.properties["view_transform"].enum_items.keys() else cena.view_settings.view_transform
cena.frame_start, cena.frame_end = 1, ultimo
os.makedirs(a.saida, exist_ok=True)
r.filepath = os.path.join(os.path.abspath(a.saida), "q_####")
if a.so:
    cena.frame_set(a.so)
    r.filepath = os.path.join(os.path.abspath(a.saida), f"prova_{a.so:04d}")
    bpy.ops.render.render(write_still=True)
else:
    bpy.ops.render.render(animation=True)
feitos = len([n for n in os.listdir(a.saida) if n.startswith("prova_" if a.so else "q_")])
print(f"{'CERTO' if feitos >= (1 if a.so else ultimo) else 'ERRADO'}: {feitos} quadro(s) em {a.saida}, {larg}x{alt}, limpeza de ruído {'ligada' if cena.cycles.use_denoising else 'indisponível nesta versão'}")
