#!/bin/bash
# Deixa um computador Linux novo pronto para trabalhar no jogo. Pode rodar de novo sem problema. Não apaga nada: o que sobra vai para uma pasta em /tmp.
# Uso: tools/prepara_maquina.sh              testar (importa as texturas no modo rápido, com qualidade menor)
#      tools/prepara_maquina.sh --exporta    testar e gerar a atualização pequena, tools/empacota.py --so-exe
#      tools/prepara_maquina.sh --completo   tudo na qualidade final, para os três .zip e para julgar imagem (mais de meia hora)
#      tools/prepara_maquina.sh --arte       testar e refazer modelos, texturas, mapas e sons com tools/make_*.py
set -e; V=4.6.3; D=${GODOT_DIR:-/opt/gd}; T="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$V.stable"; U=https://github.com/godotengine/godot/releases/download/$V-stable
S=""; [ "$(id -u)" = 0 ] || S=sudo; RAIZ=$(cd "$(dirname "$0")/.." && pwd); G="$RAIZ/.godot"; I="$G/imported"; MARCA="$G/qualidade_importada"; TMP=$(mktemp -d /tmp/rastro_maquina.XXXXXX); RESTAURA=0
DADOS="assets/animals assets/hunter assets/props assets/audio assets/maps assets/plants assets/weapons assets/tex"      # o que vai nos dados-N.pck, igual a GRUPOS em empacota.py
restaura() { [ $RESTAURA = 0 ] || tar -xf "$TMP/originais.tar" -C "$RAIZ"; RESTAURA=0; }
trap restaura EXIT; trap 'exit 1' INT TERM
baixa() { curl -fsSL --retry 4 --retry-delay 3 -o "$TMP/$1" "$U/$1"; [ -f "$TMP/somas" ] || curl -fsSL --retry 4 -o "$TMP/somas" "$U/SHA512-SUMS.txt"; (cd "$TMP" && grep " \*\?$1\$" somas | sha512sum -c --quiet -) || { echo "arquivo baixado com defeito: $1"; exit 1; }; }
importa() { "${GODOT_LINK:-godot}" --headless --path "$RAIZ" --import >"$TMP/importa.txt" 2>&1 || { echo "a importação falhou:"; grep -E "ERROR" "$TMP/importa.txt" | head -5; exit 1; }; }
esquece() { for f in "$G"/editor/filesystem_cache*; do if [ -f "$f" ]; then mv "$f" "$TMP/"; fi; done; }      # o Godot confere de novo cada arquivo importado

falta=""; for p in mesa-vulkan-drivers xvfb ffmpeg imagemagick; do dpkg -s $p >/dev/null 2>&1 || falta="$falta $p"; done
if [ -n "$falta" ]; then $S apt-get update -qq; DEBIAN_FRONTEND=noninteractive $S apt-get install -y -qq $falta >/dev/null; fi
if [ "$("${GODOT_BIN:-godot}" --version 2>/dev/null | cut -d. -f1-3)" != "$V" ]; then
	baixa "Godot_v$V-stable_linux.x86_64.zip"; $S mkdir -p "$D"; $S python3 -c "import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$TMP/Godot_v$V-stable_linux.x86_64.zip" "$D"
	$S chmod +x "$D/Godot_v$V-stable_linux.x86_64"; $S ln -sf "$D/Godot_v$V-stable_linux.x86_64" "${GODOT_LINK:-/usr/local/bin/godot}"
fi
if [[ "$1" = --exporta || "$1" = --completo ]] && [ ! -f "$T/windows_release_x86_64.exe" ]; then
	baixa "Godot_v$V-stable_export_templates.tpz"; mkdir -p "$T"
	python3 - "$TMP/Godot_v$V-stable_export_templates.tpz" "$T" <<'P'
import sys, zipfile, os
z = zipfile.ZipFile(sys.argv[1])
for n in z.namelist():
    b = os.path.basename(n)
    if b == "version.txt" or b.startswith("windows_") and "x86_64" in b: open(os.path.join(sys.argv[2], b), "wb").write(z.read(n))
P
fi
if [ "$1" = --arte ]; then
	python3 -m pip install -q --break-system-packages numpy==2.5.3 scipy==1.18.1 numba==0.68.1 pillow==13.0.0.post1 trimesh==5.2.6 xatlas==0.0.11 fast-simplification==0.2.0 manifold3d==4.0.0 mapbox-earcut==2.1.0 scikit-image==0.26.0 shapely==2.2.0 embreex==4.4.0.post1
fi

cd "$RAIZ"; TEXTURAS="assets icon.png.import"; tem=$(cat "$MARCA" 2>/dev/null || echo final); [ -d "$I" ] || tem=nada
# Modo rápido: importa com a compressão simples e guarda com o nome que o projeto espera. Os .import do repositório voltam a ser os originais.
if [ $tem = nada ] && [ "$1" != --completo ]; then
	if [ "$1" = --exporta ]; then P="$DADOS"; tem=dados; else P="$TEXTURAS"; tem=tudo; fi      # o .exe leva a interface sempre na qualidade final
	echo "Importando os arquivos do jogo no modo rápido..."; find $P -name "*.import" -print0 | tar --null -cf "$TMP/originais.tar" -T -; RESTAURA=1
	find $P -name "*.import" -exec sed -i 's/^compress\/high_quality=true/compress\/high_quality=false/' {} +; importa; restaura
	for f in "$I"/*.s3tc.ctex; do mv "$f" "${f%.s3tc.ctex}.bptc.ctex"; done
	esquece; echo $tem > "$MARCA"
fi
# De rápido para final: tira a versão rápida do caminho e importa de novo só o que precisa.
troca() {
	mkdir -p "$TMP/rapidas"; { grep -rl '^compress/high_quality=true' "$@" --include="*.import" || true; } | while read -r f; do
		n=$(sed -n 's/^path\.bptc="res:\/\/\.godot\/imported\/\(.*\)\.bptc\.ctex"/\1/p' "$f"); if [ -n "$n" ]; then mv "$I/$n".* "$TMP/rapidas/"; fi
	done; esquece
}
if [ "$1" = --exporta ] && [ $tem = tudo ]; then echo "Interface na qualidade final..."; troca $(ls -d assets/* icon.png.import | grep -vxF "$(tr ' ' '\n' <<< "$DADOS")"); tem=dados; echo $tem > "$MARCA"; fi
if [ "$1" = --completo ] && [[ $tem = tudo || $tem = dados ]]; then echo "Tudo na qualidade final (mais de meia hora)..."; troca $TEXTURAS; tem=final; echo $tem > "$MARCA"; fi
importa
m="pronto: Godot $("${GODOT_LINK:-godot}" --version)"; [ ! -f "$T/windows_release_x86_64.exe" ] || m="$m, com o necessário para gerar o .exe"
case $tem in tudo) m="$m, texturas no modo rápido (só para testar)";; dados) m="$m, texturas do mapa no modo rápido (serve para testar e para empacota.py --so-exe)";; esac; echo "$m"
