#!/bin/bash
# Abre o .exe de Windows no Wine, sem janela, nos três mapas, e confere o progresso salvo de um dia para o outro. Leva perto de um minuto.
# Uso: windows.sh [programa.exe]     sem argumento, usa build/partes/RastroSelvagem.exe, que precisa dos dados-N.pck ao lado
# Wine não é Windows: placa de vídeo, som, antivírus e controle só se confere em um computador de verdade.
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"; X="${1:-$RAIZ/build/partes/RastroSelvagem.exe}"; SAIDA="${SAIDA:-/tmp/rastro_windows}"; mkdir -p "$SAIDA"
W=$(command -v wine || ls /usr/lib/wine/wine64 /usr/lib/wine/wine 2>/dev/null | head -1); [ -n "$W" ] || { echo "FALHOU windows (o Wine não está instalado: apt-get install -y wine64)"; exit 2; }
[ -f "$X" ] || { echo "FALHOU windows ($X não existe: gere com python3 tools/empacota.py --so-exe)"; exit 2; }
SRV=$(command -v wineserver || ls /usr/lib/wine/wineserver64 /usr/lib/wine/wineserver 2>/dev/null | head -1); export WINEPREFIX="${WINEPREFIX:-$HOME/.rastro_wine}"
# um computador de verdade não tem as variáveis nem os programas desta máquina: o jogo começa com o ambiente limpo
LIMPO=(env -i PATH=/usr/bin:/bin HOME="$HOME" LANG=C.UTF-8 WINEPREFIX="$WINEPREFIX" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml,dinput8,winedbg.exe=")
abre() {      # abre <nome> <mapa> <segundos depois de abrir>
	L="$SAIDA/$1.txt"; "${LIMPO[@]}" "$W" "$X" --headless -- --janela --teste --perfil="win_$1" --mapa="$2" --hora=9 --clima=nuvens > "$L" 2>&1 < /dev/null & P=$!
	t=0; while [ $t -lt "${LIMITE:-90}" ] && ! grep -aq "mapa aberto" "$L" && kill -0 $P 2>/dev/null; do sleep 1; t=$((t+1)); done
	sleep "$3"; vivo=nao; kill -0 $P 2>/dev/null && vivo=sim; kill $P 2>/dev/null; wait $P 2>/dev/null
	aberto=$(grep -am1 "mapa aberto" "$L" | tr -d '\r'); erros=$(grep -ac "SCRIPT ERROR" "$L")
}
confere() {
	for m in serra pantanal savana; do
		abre "$m" "$m" 6
		if [ -n "$aberto" ] && [ $vivo = sim ] && [ "$erros" = 0 ]; then echo "PASSOU windows $m ($aberto; $((t + 6)) s rodando)"; else echo "FALHOU windows $m (${aberto:-o mapa não abriu}; rodando: $vivo; $erros erros de script): $L"; grep -am3 "SCRIPT ERROR\|ERROR" "$L"; fi
	done
	# o progresso: grava um valor conhecido, abre de novo e lê
	U=$(find "$WINEPREFIX/drive_c/users" -type d -path "*app_userdata/Rastro Selvagem" 2>/dev/null | head -1); f="$U/win_serra.json"
	[ -f "$f" ] || { echo "FALHOU windows progresso (o jogo não gravou nada em $WINEPREFIX)"; return; }
	python3 -I - "$f" <<'P'
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d["dinheiro"]=7654; json.dump(d,open(p,"w"))
P
	rm -f "$f.bak"; abre serra serra 12
	python3 -I - "$f" <<'P' && echo "PASSOU windows progresso (o dinheiro guardado continua depois de abrir de novo)" || echo "FALHOU windows progresso (veja $f)"
import json,sys
sys.exit(0 if json.load(open(sys.argv[1]))["dinheiro"]==7654 else 1)
P
}
confere | tee "$SAIDA/resumo.txt"; [ -n "$SRV" ] && "${LIMPO[@]}" "$SRV" -k
command -v node > /dev/null && node "$RAIZ/tools/equipe/resultados.mjs" registra "$SAIDA/resumo.txt" windows > /dev/null 2>&1      # histórico para o painel
! grep -q "^FALHOU" "$SAIDA/resumo.txt"
