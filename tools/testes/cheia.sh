#!/bin/bash
# Sala cheia: oito jogos de verdade nesta máquina, sem janela, e um nono que tenta entrar. Leva perto de um minuto e usa 11 GB de memória; por isso fica fora da bateria.
# Uso: cheia.sh [savana|serra|pantanal]     Rode quando a rede mudar. Se a memória livre passar do limite, ele encerra o que abriu e avisa.
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"; M=${1:-savana}; S=${SAIDA:-/tmp/rastro_cheia}; P=$(mktemp -d); mkdir -p "$S"
livre() { awk '/MemAvailable/ {print int($2 / 1024)}' /proc/meminfo; }
[ "$(livre)" -ge 12500 ] || { echo "PULOU cheia $M (precisa de 12,5 GB de memória livre; há $(livre) MB)"; exit 2; }
todos="host v1 v2 v3 v4 v5 v6 v7 nono"; pids=()
for p in $todos; do timeout -k 3 200 godot --headless --max-fps 30 --path "$RAIZ" -s "$AQUI/cheia.gd" -- --janela --teste --perfil=cheia_$p --papel=$p --pasta="$P/" --mapa="$M" > "$S/$p.txt" 2>&1 & pids+=($!); done
menor=99999
while kill -0 "${pids[@]}" 2>/dev/null || jobs -r | grep -q .; do m=$(livre); [ "$m" -lt "$menor" ] && menor=$m; [ "$m" -lt 1500 ] && { echo "FALHOU cheia $M (parei: só $m MB de memória livre)"; kill "${pids[@]}" 2>/dev/null; exit 1; }; sleep 0.5; done
ruim=0; for p in "${pids[@]}"; do wait "$p" || ruim=1; done; cd "$S" || exit 1; arq=(); for p in $todos; do arq+=("$p.txt"); done
certos=$(cat "${arq[@]}" | sed -n 's/^\([0-9]*\) certos.*/\1/p' | awk '{s += $1} END {print s}'); grep -ah "kbit\|o nono" "${arq[@]}"
if [ $ruim = 0 ] && ! grep -aq "SCRIPT ERROR\|FALHOU" "${arq[@]}"; then echo "PASSOU cheia $M (8 jogadores e um na porta, $certos certos, menor memória livre $menor MB)"; else echo "FALHOU cheia $M: veja $S"; grep -a "SCRIPT ERROR\|FALHOU" "${arq[@]}" | head -12; exit 1; fi
