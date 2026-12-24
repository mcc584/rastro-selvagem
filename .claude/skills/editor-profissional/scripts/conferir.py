#!/usr/bin/env python3
"""Confere uma exportação lendo o arquivo inteiro. Sai com 1 se algo estiver errado e 2 se não der para conferir.

conferir.py video.mp4 --alvo vertical --dur 15 --originais exportados/originais.sha256
conferir.py capa.jpg --alvo capa
conferir.py locucao.wav --alvo voz

CERTO passou; ERRADO tem de ser corrigido; ATENÇÃO pede uma decisão (pode ser proposital).
Vídeo ganha uma folha de quadros ao lado, para olhar: <nome>_folha.jpg
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys

QUADRO = {"vertical": (1080, 1920), "feed": (1080, 1350), "quadrado": (1080, 1080), "youtube": (1920, 1080), "youtube4k": (3840, 2160), "capa": (1280, 720)}
VOLUME = {"voz": -16.0}                 # LUFS; os outros alvos usam -14
LIMITE_MB = {"capa": 2.0}
IMAGENS = {".jpg", ".jpeg", ".png", ".webp", ".tif", ".tiff", ".gif", ".avif"}
FOLGA_LUFS, PICO, PRETO, PARADO, SILENCIO = 1.0, -1.0, 0.5, 2.0, 1.5
erros = 0


def diz(nivel, texto):
    global erros
    erros += nivel == "ERRADO"
    print(f"{nivel:<8} {texto}")


def confere(ok, certo, errado, nivel="ERRADO"):
    diz("CERTO" if ok else nivel, certo if ok else errado)
    return ok


def roda(*c):
    return subprocess.run(c, capture_output=True, text=True, errors="replace")


def originais(lista):
    base = os.path.dirname(os.path.abspath(lista))
    n = 0
    for linha in open(lista, encoding="utf-8"):
        soma, nome = linha.rstrip("\n").split(None, 1)
        nome = nome.lstrip("*")
        p = next((q for q in (nome, os.path.join(base, nome), os.path.join(base, "..", nome)) if os.path.exists(q)), None)
        if not p:
            diz("ERRADO", f"original sumiu: {nome}")
            continue
        h = hashlib.sha256()
        with open(p, "rb") as f:
            for bloco in iter(lambda: f.read(1 << 20), b""):
                h.update(bloco)
        if h.hexdigest() == soma:
            n += 1
        else:
            diz("ERRADO", f"original alterado: {nome}")
    confere(n > 0, f"{n} original(is) intacto(s)", "a lista de originais não tem nenhum arquivo intacto")


def indice_na_frente(p):
    """O mp4 começa a tocar na internet antes de baixar inteiro quando moov vem antes de mdat."""
    with open(p, "rb") as f:
        while True:
            c = f.read(8)
            if len(c) < 8:
                return False
            tam, tipo = struct.unpack(">I4s", c)
            if tipo in (b"moov", b"mdat"):
                return tipo == b"moov"
            if tam == 1:
                tam = struct.unpack(">Q", f.read(8))[0] - 8
            if tam < 8:
                return False
            f.seek(tam - 8, 1)


def fracao(t):
    a, _, b = t.partition("/")
    return float(a) / float(b or 1) if float(b or 1) else 0.0


def som_e_imagem(p, a):
    r = roda("ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", p)
    try:
        info = json.loads(r.stdout or "{}")
    except ValueError:
        info = {}
    vid = next((s for s in info.get("streams", []) if s["codec_type"] == "video" and not s.get("disposition", {}).get("attached_pic")), None)
    aud = next((s for s in info.get("streams", []) if s["codec_type"] == "audio"), None)
    if not (vid or aud):
        diz("ERRADO", "o arquivo não abre: " + (r.stderr.strip().splitlines() or ["sem vídeo nem áudio"])[-1][:160])
        return
    dur = float(info["format"].get("duration", 0) or 0)

    # uma passada só: decodifica tudo e procura preto, imagem parada, silêncio e volume
    c = ["ffmpeg", "-hide_banner", "-nostats", "-loglevel", "repeat+level+info", "-progress", "pipe:1", "-i", p]
    if vid:
        c += ["-map", "0:v:0", "-vf", f"blackdetect=d={PRETO}:pix_th=0.08,freezedetect=n=-60dB:d={PARADO}"]
    if aud:
        c += ["-map", "0:a:0", "-af", f"silencedetect=n=-50dB:d={SILENCIO},ebur128=peak=true:framelog=quiet"]
    d = roda(*c, "-f", "null", "-")
    log = d.stderr
    ruins = [x for x in log.splitlines() if re.search(r"\[(error|fatal|panic)\]", x)]
    confere(d.returncode == 0 and not ruins, "leitura do começo ao fim sem erro", f"{max(len(ruins), 1)} erro(s) ao ler o arquivo: " + (re.sub(r"^\[.*?\] \[\w+\] ", "", ruins[0])[:140] if ruins else "o ffmpeg parou no meio"))

    if vid:
        w, h = int(vid["width"]), int(vid["height"])
        fps, media = fracao(vid.get("r_frame_rate", "0/1")), fracao(vid.get("avg_frame_rate", "0/1"))
        alvo = a.quadro or QUADRO.get(a.alvo)
        if alvo:
            confere((w, h) == alvo, f"quadro {w}×{h}", f"quadro {w}×{h}, e o alvo é {alvo[0]}×{alvo[1]}")
        else:
            confere(w % 2 == 0 and h % 2 == 0, f"quadro {w}×{h}", f"quadro {w}×{h} com lado ímpar", "ATENÇÃO")
        confere(vid.get("sample_aspect_ratio", "1:1") in ("1:1", "0:1", "N/A"), "pixels quadrados", f"pixels esticados ({vid.get('sample_aspect_ratio')})")
        if a.fps:
            confere(abs(media - a.fps) < 0.02, f"{media:.2f} quadros por segundo", f"{media:.2f} quadros por segundo, e o alvo é {a.fps:g}")
        confere(fps > 0 and abs(fps - media) / fps < 0.005, "ritmo de quadros constante", f"ritmo de quadros variável ({fps:.2f} e {media:.2f})", "ATENÇÃO")
        lidos = [int(x) for x in re.findall(r"^frame=\s*(\d+)", d.stdout, re.M)]
        vdur = float(vid.get("duration", dur) or dur)
        esperado = round(vdur * media)
        confere(bool(lidos) and abs(lidos[-1] - esperado) <= max(2, esperado * 0.01), f"{lidos[-1] if lidos else 0} quadros, como a duração pede", f"{lidos[-1] if lidos else 0} quadros lidos, e a duração pede {esperado}")
        if a.alvo in QUADRO:
            confere(vid["codec_name"] in ("h264", "hevc", "vp9", "av1"), f"codec {vid['codec_name']}", f"codec {vid['codec_name']} não é de entrega")
            confere(vid.get("pix_fmt") == "yuv420p", "cor yuv420p, que toda tela abre", f"cor {vid.get('pix_fmt')}: celulares e navegadores podem não abrir", "ATENÇÃO")
            confere(vid.get("color_transfer") == "bt709", "cor marcada como bt709", f"cor marcada como {vid.get('color_transfer', 'nada')}, e não bt709", "ATENÇÃO")
            if p.lower().endswith((".mp4", ".m4v", ".mov")):
                confere(indice_na_frente(p), "pronto para tocar enquanto baixa", "índice no fim do arquivo: exporte com -movflags +faststart", "ATENÇÃO")
        for nome, ini, fim in [("tela preta", *m) for m in re.findall(r"black_start:([\d.]+) black_end:([\d.]+)", log)]:
            diz("ATENÇÃO", f"{nome} de {float(ini):.1f} s a {float(fim):.1f} s")
        inicio = re.findall(r"freeze_start: ([\d.]+)", log)
        fim = re.findall(r"freeze_end: ([\d.]+)", log)
        for i, x in enumerate(inicio):
            diz("ATENÇÃO", f"imagem parada de {float(x):.1f} s a {float(fim[i]) if i < len(fim) else vdur:.1f} s")
        folha = os.path.splitext(p)[0] + "_folha.jpg"
        r = roda("ffmpeg", "-v", "error", "-y", "-i", p, "-vf", f"fps=12/{max(vdur, 0.1):.3f}:round=up,scale=320:-2,tile=4x3", "-frames:v", "1", "-q:v", "3", folha)
        diz("OLHE", folha) if r.returncode == 0 and os.path.exists(folha) else diz("ATENÇÃO", "a folha de quadros não saiu")

    if a.dur:
        confere(abs(dur - a.dur) <= a.folga, f"duração {dur:.2f} s", f"duração {dur:.2f} s, e o alvo é {a.dur:g} s")
    else:
        diz("CERTO" if dur > 0 else "ERRADO", f"duração {dur:.2f} s")

    if aud:
        if vid and vid.get("duration") and aud.get("duration"):
            dif = abs(float(vid["duration"]) - float(aud["duration"]))
            confere(dif <= 0.15, "som e imagem terminam juntos", f"som e imagem terminam com {dif:.2f} s de diferença", "ATENÇÃO")
        resumo = log[log.rfind("Summary:"):]
        lufs, pico = re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", resumo), re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", resumo)
        if lufs and pico and lufs[1] != "-inf" and float(lufs[1]) > -70:
            i, t, meta = float(lufs[1]), float(pico[1]), a.lufs if a.lufs is not None else VOLUME.get(a.alvo, -14.0)
            if a.alvo or a.lufs is not None:
                confere(abs(i - meta) <= FOLGA_LUFS, f"volume {i:.1f} LUFS", f"volume {i:.1f} LUFS, e o alvo é {meta:g}: use volume.sh")
            else:
                diz("CERTO", f"volume {i:.1f} LUFS")
            confere(t <= PICO + 0.05, f"pico {t:.1f} dBTP", f"pico {t:.1f} dBTP: acima de {PICO:g} pode distorcer")
        else:
            diz("ERRADO", "o áudio está mudo")
        for x in re.findall(r"silence_start: (-?[\d.]+)", log):
            diz("ATENÇÃO", f"silêncio a partir de {max(float(x), 0):.1f} s")
    elif vid and a.alvo in QUADRO:
        diz("ATENÇÃO", "o vídeo não tem áudio")


def imagem(p, a):
    im = ["magick"] if shutil.which("magick") else []
    r = roda(*(im + ["identify"] if im else ["identify"]), "-format", "%w %h %[colorspace] %z %m\n", p)
    if r.returncode or not r.stdout.strip():
        diz("ERRADO", "a imagem não abre: " + (r.stderr.strip().splitlines() or ["?"])[0][:140])
        return
    w, h, cor, bits, tipo = r.stdout.splitlines()[0].split()[:5]
    d = roda(*(im or ["convert"]), "-regard-warnings", p, "null:")
    confere(d.returncode == 0 and not d.stderr.strip(), f"{tipo} lida inteira sem erro", "arquivo danificado: " + (d.stderr.strip().splitlines() or ["?"])[0][:140])
    alvo = a.quadro or QUADRO.get(a.alvo)
    if alvo:
        confere((int(w), int(h)) == alvo, f"quadro {w}×{h}", f"quadro {w}×{h}, e o alvo é {alvo[0]}×{alvo[1]}")
    else:
        diz("CERTO", f"quadro {w}×{h}")
    confere(cor in ("sRGB", "Gray"), f"cor {cor}, {bits} bits", f"cor {cor}: para tela, converta para sRGB")
    mb, lim = os.path.getsize(p) / 1e6, a.mb or LIMITE_MB.get(a.alvo)
    if lim:
        confere(mb <= lim, f"{mb:.2f} MB", f"{mb:.2f} MB, e o limite é {lim:g} MB")
    diz("OLHE", p)


def main():
    x = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    x.add_argument("arquivo")
    x.add_argument("--alvo", choices=sorted({*QUADRO, *VOLUME, "musica"}))
    x.add_argument("--quadro", type=lambda t: tuple(int(n) for n in t.lower().split("x")), help="1080x1920, no lugar do alvo")
    x.add_argument("--fps", type=float)
    x.add_argument("--dur", type=float, help="segundos")
    x.add_argument("--folga", type=float, default=0.15, help="diferença aceita na duração, em segundos")
    x.add_argument("--lufs", type=float)
    x.add_argument("--mb", type=float, help="tamanho máximo")
    x.add_argument("--originais", help="lista feita com sha256sum antes de começar")
    a = x.parse_args()
    if not os.path.isfile(a.arquivo) or os.path.getsize(a.arquivo) == 0:
        print(f"ERRADO   {a.arquivo} não existe ou está vazio")
        return 1
    foto = os.path.splitext(a.arquivo)[1].lower() in IMAGENS
    falta = [t for t in (["identify"] if foto and not shutil.which("magick") else ["ffmpeg", "ffprobe"] if not foto else []) if not shutil.which(t)]
    if falta:
        print("não dá para conferir: falta " + ", ".join(falta) + ". Rode preparar.sh")
        return 2
    if a.originais:
        originais(a.originais)
    (imagem if foto else som_e_imagem)(a.arquivo, a)
    mb = os.path.getsize(a.arquivo) / 1e6
    if a.mb and not foto:
        confere(mb <= a.mb, f"{mb:.2f} MB", f"{mb:.2f} MB, e o limite é {a.mb:g} MB")
    print(f"{'REPROVADO: ' + str(erros) + ' erro(s)' if erros else 'APROVADO'}  {a.arquivo}")
    return 1 if erros else 0


if __name__ == "__main__":
    sys.exit(main())
