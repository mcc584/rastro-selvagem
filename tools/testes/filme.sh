#!/bin/bash
# Grava uma caçada dentro do jogo, com som, e monta um mp4. O caçador é conduzido pelo roteiro filme.gd.
# Uso: filme.sh saida.mp4 [--pos=x:z:giro --dist=metros --hora=7.6 --clima=nuvens --semente=4]
#   Demora perto de meia hora sem placa de vídeo e usa 7,5 GB de memória: uma gravação ou foto por vez. Precisa do ffmpeg.
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"; O=$1; shift; [ -z "$O" ] && { sed -n 2,5p "$0"; exit 2; }
command -v ffmpeg >/dev/null || { echo "Falta o ffmpeg"; exit 2; }
export DISPLAY=${TELA:-:78}; if [ ! -e "/tmp/.X11-unix/X${DISPLAY#:}" ]; then rm -f "/tmp/.X${DISPLAY#:}-lock"; setsid nohup Xvfb "$DISPLAY" -screen 0 3840x2160x24 +extension GLX >/dev/null 2>&1 & sleep 2; fi
D=${PASTA:-/tmp/rastro_filme}; mkdir -p "$D"; rm -f "$D"/q*.png "$D/q.wav"; exec 9>/tmp/foto.lock; flock 9; F=30
timeout -k 3 "${LIMITE:-5400}" godot --path "$RAIZ" --windowed --resolution 1600x900 --rendering-driver vulkan --fixed-fps $F --write-movie "$D/q.png" --audio-driver Dummy -s "$AQUI/filme.gd" -- --janela --teste --perfil=filme --fps=$F "$@" 2>&1 | tee "$D/log.txt" | grep -E "corte|acabou|SCRIPT ERROR|feridas"
read -r A0 A1 <<< "$(sed -n 's/^corte a \([0-9]*\) \([0-9]*\).*/\1 \2/p' "$D/log.txt")"; read -r B0 B1 <<< "$(sed -n 's/^corte b \([0-9]*\) \([0-9]*\).*/\1 \2/p' "$D/log.txt")"
[ -z "$B1" ] && { echo "A caçada não chegou ao fim: $D/log.txt"; exit 1; }
"$AQUI/monta.sh" "$D" "$O" $((A0 + ${ANTES:-16})) "$A1" $((B0 + ${ANTES:-16})) "$B1"
