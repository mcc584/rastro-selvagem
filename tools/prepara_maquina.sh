#!/bin/bash
# Deixa um computador Linux novo pronto para testar o jogo; com --exporta, pronto também para gerar o .exe. Pode rodar de novo sem problema.
# Uso: tools/prepara_maquina.sh [--exporta]
set -e; V=4.6.3; D=${GODOT_DIR:-/opt/gd}; T="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$V.stable"; U=https://github.com/godotengine/godot/releases/download/$V-stable
S=""; [ "$(id -u)" = 0 ] || S=sudo; RAIZ=$(cd "$(dirname "$0")/.." && pwd); TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
baixa() { curl -fsSL --retry 4 --retry-delay 3 -o "$TMP/$1" "$U/$1"; [ -f "$TMP/somas" ] || curl -fsSL --retry 4 -o "$TMP/somas" "$U/SHA512-SUMS.txt"; (cd "$TMP" && grep " \*\?$1\$" somas | sha512sum -c --quiet -) || { echo "arquivo baixado com defeito: $1"; exit 1; }; }
falta=""; for p in mesa-vulkan-drivers xvfb ffmpeg imagemagick; do dpkg -s $p >/dev/null 2>&1 || falta="$falta $p"; done
[ -n "$falta" ] && { $S apt-get update -qq; DEBIAN_FRONTEND=noninteractive $S apt-get install -y -qq $falta >/dev/null; }
if [ "$("${GODOT_BIN:-godot}" --version 2>/dev/null | cut -d. -f1-3)" != "$V" ]; then
	baixa "Godot_v$V-stable_linux.x86_64.zip"; $S mkdir -p "$D"; $S python3 -c "import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$TMP/Godot_v$V-stable_linux.x86_64.zip" "$D"
	$S chmod +x "$D/Godot_v$V-stable_linux.x86_64"; $S ln -sf "$D/Godot_v$V-stable_linux.x86_64" "${GODOT_LINK:-/usr/local/bin/godot}"
fi
if [ "$1" = --exporta ] && [ ! -f "$T/windows_release_x86_64.exe" ]; then
	baixa "Godot_v$V-stable_export_templates.tpz"; mkdir -p "$T"
	python3 - "$TMP/Godot_v$V-stable_export_templates.tpz" "$T" <<'P'
import sys, zipfile, os
z = zipfile.ZipFile(sys.argv[1])
for n in z.namelist():
    b = os.path.basename(n)
    if b == "version.txt" or b.startswith("windows_") and "x86_64" in b: open(os.path.join(sys.argv[2], b), "wb").write(z.read(n))
P
fi
[ -d "$RAIZ/.godot/imported" ] || { echo "Importando os arquivos do jogo (alguns minutos)..."; "${GODOT_LINK:-godot}" --headless --path "$RAIZ" --import >/dev/null 2>&1 || true; }
echo "pronto: Godot $("${GODOT_LINK:-godot}" --version)$([ -f "$T/windows_release_x86_64.exe" ] && echo ", com o necessário para gerar o .exe")"
