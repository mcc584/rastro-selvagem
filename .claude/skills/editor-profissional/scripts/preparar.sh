#!/bin/bash
# Diz quais ferramentas de edição existem aqui e a versão de cada uma. Sai com 1 se faltar alguma das pedidas.
# Uso: preparar.sh [--instalar] [ffmpeg imagemagick blender]     sem lista: ffmpeg e imagemagick
#   --instalar só funciona em Linux com apt e administrador, como o contêiner da nuvem.
INST=0; L=(); for a in "$@"; do case $a in --instalar) INST=1;; ffmpeg|imagemagick|blender) L+=("$a");; *) sed -n 2,4p "$0"; exit 2;; esac; done
[ ${#L[@]} = 0 ] && L=(ffmpeg imagemagick)
versao() { case $1 in
	ffmpeg) command -v ffprobe >/dev/null && ffmpeg -version 2>/dev/null | sed -n '1s/^ffmpeg version \([^ ]*\).*/\1/p';;
	imagemagick) for c in magick convert; do command -v $c >/dev/null && $c -version 2>/dev/null | sed -n "1s/^Version: ImageMagick \([^ ]*\).*/\1 (comando $c)/p" | grep . && break; done;;
	blender) blender --version 2>/dev/null | sed -n '1s/^Blender //p';;
esac; }
F=(); for t in "${L[@]}"; do v=$(versao $t); [ -n "$v" ] && echo "$t $v" || F+=("$t"); done
[ ${#F[@]} = 0 ] && exit 0
if [ $INST = 1 ] && command -v apt-get >/dev/null && [ "$(id -u)" = 0 ]; then
	export DEBIAN_FRONTEND=noninteractive; { apt-get update -qq && apt-get install -y -qq --no-install-recommends "${F[@]}"; } >/tmp/preparar_editor.log 2>&1 || { echo "não instalou: ${F[*]} (veja /tmp/preparar_editor.log)"; exit 1; }
	exec "$0" "${L[@]}"
fi
echo "falta: ${F[*]}"
echo "  Windows: winget install Gyan.FFmpeg ImageMagick.ImageMagick BlenderFoundation.Blender"
echo "  macOS: brew install ffmpeg imagemagick && brew install --cask blender"
echo "  Linux com apt: sudo apt-get install ${F[*]}"
exit 1
