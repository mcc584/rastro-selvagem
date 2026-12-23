#!/bin/bash
# Fotografa o jogo rodando. Uma foto por vez: usa perto de 7,5 GB de memória e demora um ou dois minutos.
# Uso: foto.sh serra "campo;pos=300:262:320:0;hora=8|noite;pos=300:262:320:0;hora=22"
#   Cada cena: nome;chave=valor;...  separadas por |
#   pos=x:z:giro:inclinação   casa=k:x:z:giro:inclinação   torre=k:x:z:giro:inclinação   hora   clima   hud=0
#   arma=nome   segura=mirar   bino=1   veic=jipe|quadriciclo   bicho=espécie:distância:lado:giro   post=0|1|2
#   As fotos saem em /tmp/rastro_fotos/<nome>.jpg     RES=960x540  QUAL=0..3  LIMITE=segundos
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"; M=${1:-serra}; S=$2
[ -z "$S" ] && { sed -n 2,9p "$0"; exit 2; }
export DISPLAY=${TELA:-:78}
if ! xdpyinfo >/dev/null 2>&1 && [ ! -e "/tmp/.X11-unix/X${DISPLAY#:}" ]; then rm -f "/tmp/.X${DISPLAY#:}-lock"; setsid nohup Xvfb "$DISPLAY" -screen 0 3840x2160x24 +extension GLX >/dev/null 2>&1 & sleep 2; fi
mkdir -p /tmp/rastro_fotos; exec 9>/tmp/foto.lock; flock 9
timeout -k 3 "${LIMITE:-400}" godot --path "$RAIZ" --windowed --audio-driver Dummy --rendering-driver vulkan -s "$AQUI/serie.gd" -- --janela --teste --perfil=foto --mapa="$M" --clima=nuvens --rico=1 --res="${RES:-960x540}" --qual="${QUAL:-2}" --prep=1 --q=2 "--serie=$S" 2>&1 | grep -E "foto |SCRIPT ERROR|sem "
