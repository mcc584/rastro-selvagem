#!/bin/bash
# Leva o volume ao alvo em duas passadas: mede tudo, depois aplica um ganho só, sem achatar a dinâmica. O vídeo passa sem recompressão.
# Uso: volume.sh entrada saida [LUFS=-14] [pico em dBTP=-1.5]
[ $# -lt 2 ] && { sed -n 2,3p "$0"; exit 2; }
E=$1; S=$2; I=${3:--14}; P=${4:--1.5}; [ "$(realpath -m "$E")" = "$(realpath -m "$S")" ] && { echo "a saída não pode ser o próprio original"; exit 2; }
M=$(ffmpeg -hide_banner -nostats -i "$E" -map 0:a:0 -af "loudnorm=I=$I:TP=$P:LRA=11:print_format=json" -f null - 2>&1 | sed -n '/^{/,/^}/p'); v() { sed -n "s/.*\"$1\" : \"\([^\"]*\)\".*/\1/p" <<<"$M"; }
[ -z "$(v input_i)" ] || [ "$(v input_i)" = "-inf" ] && { echo "não há áudio audível em $E"; exit 1; }
case ${S##*.} in wav) C=(-c:a pcm_s24le);; flac) C=(-c:a flac);; mp3) C=(-c:a libmp3lame -q:a 1);; ogg|opus) C=(-c:a libopus -b:a 160k);; *) C=(-c:a aac -b:a 256k);; esac
case ${S##*.} in mp4|m4v|mov|m4a) C+=(-movflags +faststart);; esac
ffmpeg -v error -y -i "$E" -map 0:v? -map 0:a:0 -c:v copy -af "loudnorm=I=$I:TP=$P:LRA=$(awk -v a="$(v input_lra)" 'BEGIN{print (a>11)?a:11}'):measured_I=$(v input_i):measured_TP=$(v input_tp):measured_LRA=$(v input_lra):measured_thresh=$(v input_thresh):offset=$(v target_offset):linear=true" -ar 48000 "${C[@]}" "$S" || exit 1
echo "volume: de $(v input_i) para $I LUFS em $S"
