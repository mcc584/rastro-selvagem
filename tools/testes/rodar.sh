#!/bin/bash
# Bateria de testes do jogo, sem janela. Sai com 1 se qualquer teste falhar.
# Uso: rodar.sh [rapido|tudo|redes|nome_do_teste ...]     N=3 testes ao mesmo tempo, SAIDA=pasta dos resultados, SEM_REDE=1 pula os três jogadores
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"; export AQUI RAIZ SAIDA=${SAIDA:-/tmp/rastro_testes} LIMITE=${LIMITE:-280}; mkdir -p "$SAIDA"
export PERFIS="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Rastro Selvagem"      # cada teste começa com um perfil novo; com missões já feitas ele confere menos coisas
MAPAS="serra pantanal savana"
um() {
	t=$1; m=$2; s="$SAIDA/${t}_$m.txt"; ini=$(date +%s); fixo="--fixed-fps 60"; [ $t = trocas ] && fixo="--fixed-fps 30"; rm -f "$PERFIS/ci_${t}_$m"[._]*
	timeout -k 3 "$LIMITE" godot --headless $fixo --path "$RAIZ" -s "$AQUI/$t.gd" -- --janela --teste --perfil=ci_${t}_$m --mapa=$m > "$s" 2>&1
	r=$(grep -aE "[0-9]+ certos, [0-9]+ errados|scripts com problema" "$s" | tail -1); e=$(grep -ac "SCRIPT ERROR" "$s"); seg=$(( $(date +%s) - ini ))
	if [[ "$r" =~ (^|[^0-9])0\ errados || "$r" == *"problema: 0"* ]] && [ "$e" = 0 ]; then echo "PASSOU $t $m ($r, $seg s)"; else echo "FALHOU $t $m (${r:-sem resultado}, $e erros de script, $seg s): $s"; grep -a "FALHOU\|SCRIPT ERROR" "$s" | head -5; fi
}
rede() {      # três jogos conversando pela rede; precisa da máquina livre
	m=$1; rm -rf /tmp/mpx; mkdir -p /tmp/mpx; ini=$(date +%s); rm -f "$PERFIS"/ci_mp_*.json*
	for p in host a b; do timeout -k 3 200 godot --headless --path "$RAIZ" -s "$AQUI/mp.gd" -- --janela --teste --perfil=ci_mp_$p --papel=$p --mapa=$m > "$SAIDA/rede_${m}_$p.txt" 2>&1 & done; wait
	n=$(cat "$SAIDA"/rede_${m}_*.txt | grep -acE " 0 errados"); if [ "$n" = 3 ]; then echo "PASSOU rede $m (3 jogadores, $(( $(date +%s) - ini )) s)"; else echo "FALHOU rede $m"; grep -a "FALHOU\|SCRIPT ERROR" "$SAIDA"/rede_${m}_*.txt | head -5; fi
}
export -f um
case "${1:-rapido}" in
	rapido) L=$(for t in t1 t2 t8; do for m in $MAPAS; do echo "$t $m"; done; done; echo "t9 serra"; echo "vig serra"; echo "lente serra"; echo "trocas serra"; echo "ronco serra"; echo "partes serra"; echo "maos_veic serra"; echo "quedas serra"; echo "perfil serra"; echo "juntos savana");;
	tudo) L=$(for t in t1 t2 t3 t3b t4 t5 t6 t7 t8 t10 fauna juntos quedas perfil trocas; do for m in $MAPAS; do echo "$t $m"; done; done; for t in t9 vig sol lente ronco partes maos_veic; do echo "$t serra"; done);;
	redes) L="";;
	*) L=$(for t in "$@"; do for m in $MAPAS; do echo "$t $m"; done; done);;
esac
{
	(um todos serra) ; e=$(python3 "$AQUI/liga.py"); [ "${e##*total }" = 0 ] && echo "PASSOU estilo (nenhum senão preso ao se errado)" || { echo "FALHOU estilo: senão preso ao se de dentro"; echo "$e"; }
	"$AQUI/avisos.sh"
	[ -n "$L" ] && echo "$L" | xargs -P "${N:-3}" -L 1 bash -c 'um $0 $1'
	if [ "$1" = redes ] || { [ "$1" = tudo ] && [ -z "$SEM_REDE" ]; }; then for m in $MAPAS; do rede $m; done; fi
} | tee "$SAIDA/resumo.txt"
[ -z "$PORTAO" ] && command -v node > /dev/null && node "$RAIZ/tools/equipe/resultados.mjs" registra "$SAIDA/resumo.txt" "$(echo "${*:-rapido}" | tr ' ' '+')" > /dev/null 2>&1      # histórico para o painel; o portão registra o dele
! grep -q "^FALHOU" "$SAIDA/resumo.txt"
