#!/usr/bin/env python3
"""Gera o jogo pronto para enviar, dividido em três .zip de menos de 500 MB, e confere que nada se perdeu na divisão.

Uso: tools/empacota.py            exporta tudo, divide, confere e compacta em build/envio/
     tools/empacota.py --so-exe   só o programa (atualização pequena); os dados-N.pck que o jogador já tem continuam valendo

O .exe leva o programa, a interface e as fontes. Os dados-N.pck levam o resto. scripts/partes.gd acha cada um na hora de abrir."""
import collections, hashlib, json, os, re, shutil, struct, subprocess, sys, tempfile, time, zipfile
from concurrent.futures import ThreadPoolExecutor
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); B = os.path.join(RAIZ, "build"); P = os.path.join(B, "partes"); E = os.path.join(B, "envio")
GRUPOS = [["animals", "hunter"], ["props", "audio"], ["maps", "plants", "weapons", "tex"]]      # pastas de assets/ em cada dados-N.pck
LIMITE = 500 * 1024 * 1024

def roda(*a):
    r = subprocess.run(["godot", "--headless", "--path", RAIZ, *a], capture_output=True, text=True)
    ruim = [l for l in (r.stdout + r.stderr).splitlines() if re.match(r"(SCRIPT )?ERROR", l) and "still in use" not in l]
    if r.returncode or ruim: sys.exit("falhou: godot %s\n%s" % (" ".join(a), "\n".join(ruim[:10]) or r.stderr[-800:]))
    return r.stdout

def indice(p):
    """(nome, início, tamanho, md5) de cada arquivo do pacote, solto ou dentro do .exe"""
    with open(p, "rb") as f:
        f.seek(0, 2); fim = f.tell(); f.seek(0); ini = 0
        if f.read(4) != b"GDPC":
            f.seek(fim - 12); tam, m = struct.unpack("<Q4s", f.read(12)); assert m == b"GDPC", "sem pacote em " + p; ini = fim - 12 - tam
        f.seek(ini); m, ver, _, _, _, marca, base = struct.unpack("<4sIIIIIQ", f.read(32)); assert m == b"GDPC" and ver == 3, (m, ver)
        f.seek(ini + struct.unpack("<Q", f.read(8))[0]); base += ini if marca & 2 else 0; L = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode(); o, s = struct.unpack("<QQ", f.read(16)); L.append((n.removeprefix("res://"), base + o, s, f.read(16))); f.read(4)
    return L

def compacta(sai, itens):
    with zipfile.ZipFile(sai + ".parte", "w", zipfile.ZIP_DEFLATED, compresslevel=5, allowZip64=True) as z:
        for a in itens: z.write(a, "RastroSelvagem/" + os.path.basename(a))
    with zipfile.ZipFile(sai + ".parte") as z: ruim = z.testzip()
    assert ruim is None, "arquivo estragado no zip: %s" % ruim
    os.replace(sai + ".parte", sai); t = os.path.getsize(sai); assert t < LIMITE, "%s passou de 500 MB" % sai
    return "%s: %.0f MB" % (os.path.relpath(sai, RAIZ), t / 1e6)

SO_EXE = "--so-exe" in sys.argv; marca = os.path.join(RAIZ, ".godot", "qualidade_importada"); q = open(marca).read().strip() if os.path.exists(marca) else "final"
if q == "tudo" or q == "dados" and not SO_EXE: sys.exit("parou: nesta máquina as texturas foram importadas no modo rápido, com qualidade menor. Antes, rode tools/prepara_maquina.sh %s" % ("--exporta" if SO_EXE else "--completo"))
t0 = time.time(); os.makedirs(P, exist_ok=True); os.makedirs(E, exist_ok=True); exe = os.path.join(P, "RastroSelvagem.exe"); docs = [os.path.join(B, n) for n in ("LEIA-ME.txt", "LICENCAS.txt")]
lista = os.path.join(RAIZ, "assets", "partes.json")
if "--so-exe" in sys.argv:
    assert json.load(open(lista)), "rode uma vez sem --so-exe"
    roda("--export-release", "Partes", exe); print(compacta(os.path.join(E, "RastroSelvagem-atualizacao.zip"), [exe] + docs)); sys.exit(0)
with tempfile.TemporaryDirectory(dir=B) as D:
    open(lista, "w").write("[]\n"); tudo = os.path.join(D, "tudo.pck"); roda("--export-pack", "Windows", tudo); L = indice(tudo); f = open(tudo, "rb")
    def dado(x): f.seek(x[1]); return f.read(x[2])
    dono = {m: x[0] for x in L if x[0].endswith(".import") for m in re.findall(r"res://(\.godot/imported/[^\"]+)", dado(x).decode())}
    onde = {"assets/%s/" % g: k for k, G in enumerate(GRUPOS) for g in G}; partes = [[] for _ in GRUPOS]
    for x in L:
        n = dono.get(x[0], x[0]); k = next((v for g, v in onde.items() if n.startswith(g)), None)
        if k is not None: partes[k].append(x)
    info = []
    for k, G in enumerate(partes, 1):
        d = os.path.join(D, str(k)); lin = []; h = hashlib.md5()
        for i, x in enumerate(sorted(G)):
            c = os.path.join(d, str(i)); os.makedirs(d, exist_ok=True); open(c, "wb").write(dado(x)); lin.append("%s\t%s" % (x[0], c)); h.update(x[0].encode() + x[3])
        open(d + ".txt", "w").write("\n".join(lin)); print(roda("-s", "tools/partes.gd", "--", os.path.join(P, "dados-%d.pck" % k), d + ".txt").strip().splitlines()[-1]); shutil.rmtree(d)
        prova = min(x[0] for x in G if x[0].startswith("assets/") and not x[0].endswith(".import"))
        info.append({"arquivo": "dados-%d.pck" % k, "zip": "RastroSelvagem-%d.zip" % k, "tam": os.path.getsize(os.path.join(P, "dados-%d.pck" % k)), "prova": "res://" + prova, "conteudo": h.hexdigest()})
    f.close(); open(lista, "w").write(json.dumps(info, indent="\t", ensure_ascii=False) + "\n"); roda("--export-release", "Partes", exe)
    # o que está no .exe e nos dados, somado, tem de ser igual ao jogo inteiro, arquivo por arquivo
    soma = {}; rep = 0
    for p in [exe] + [os.path.join(P, q["arquivo"]) for q in info]:
        for n, _, _, m in indice(p): rep += n in soma; soma[n] = m
    todo = {x[0]: x[3] for x in L}; falta = sorted(set(todo) - set(soma)); troc = sorted(n for n in todo if n in soma and soma[n] != todo[n]); sobra = sorted(set(soma) - set(todo))
    print("divisão: %d arquivos no total, %d faltando, %d repetidos, diferentes %s, a mais %s" % (len(todo), len(falta), rep, troc, sobra)); assert not falta and not rep, falta[:5]
    assert all(n == "assets/partes.json" or n.startswith(".godot/") and "imported" not in n or n.endswith(".remap") for n in troc + sobra), (troc, sobra)
Z = [(os.path.join(E, "RastroSelvagem-%d.zip" % k), ([exe] + docs if k == 1 else []) + [os.path.join(P, "dados-%d.pck" % k)]) for k in range(1, len(GRUPOS) + 1)]
with ThreadPoolExecutor(3) as t: print("\n".join(t.map(lambda z: compacta(*z), Z)))
print("pronto em %.0f s; RastroSelvagem.exe tem %.0f MB, sha256 %s" % (time.time() - t0, os.path.getsize(exe) / 1e6, hashlib.sha256(open(exe, "rb").read()).hexdigest()))
