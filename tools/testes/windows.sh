#!/bin/bash
# Abre o .exe de Windows no Wine, sem janela, nos três mapas, confere o progresso salvo de um dia para o outro e joga uma sala com dois deles e um terceiro jogador. Leva perto de um minuto e meio.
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
	aberto=$(grep -am1 "mapa aberto" "$L" | tr -d '\r'); leves=$(sed -n 's/.* \([0-9]*\) modelos com textura leve.*/\1/p' <<< "$aberto"); erros=$(grep -ac "SCRIPT ERROR" "$L")
}
confere() {
	for m in serra pantanal savana; do
		abre "$m" "$m" 6
		if [ -n "$aberto" ] && [ $vivo = sim ] && [ "$erros" = 0 ] && [ "${leves:-0}" -gt 0 ]; then echo "PASSOU windows $m ($aberto; $((t + 6)) s rodando)"; else echo "FALHOU windows $m (${aberto:-o mapa não abriu}; rodando: $vivo; $erros erros de script): $L"; grep -am3 "SCRIPT ERROR\|ERROR" "$L"; fi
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
# o programa abre uma sala, outro igual entra, e um terceiro jogador, fora do Wine, confere o que chega do primeiro
sala() {
	command -v godot > /dev/null || { echo "FALHOU windows sala (o terceiro jogador precisa do godot)"; return; }
	local A B t=0 cod
	"${LIMPO[@]}" "$W" "$X" --headless -- --janela --teste --perfil=win_sala --mapa=pantanal --hora=9 --clima=nuvens --sala --nome=Anfitriao > "$SAIDA/sala_a.txt" 2>&1 < /dev/null & A=$!
	while [ $t -lt 90 ] && ! grep -aq "mapa aberto" "$SAIDA/sala_a.txt"; do sleep 0.5; t=$((t + 1)); done
	"${LIMPO[@]}" "$W" "$X" --headless -- --janela --teste --perfil=win_visita --entrar=127.0.0.1 --nome=Visita > "$SAIDA/sala_b.txt" 2>&1 < /dev/null & B=$!
	while [ $t -lt 180 ] && ! grep -aq "mapa aberto" "$SAIDA/sala_b.txt"; do sleep 0.5; t=$((t + 1)); done
	timeout -k 3 100 godot --headless --path "$RAIZ" -s "$RAIZ/tools/testes/sala_exe.gd" -- --janela --teste --perfil=win_terceiro > "$SAIDA/sala.txt" 2>&1; cod=$?
	if [ $cod = 0 ] && kill -0 $A 2>/dev/null && kill -0 $B 2>/dev/null && ! grep -aq "SCRIPT ERROR" "$SAIDA/sala_a.txt" "$SAIDA/sala_b.txt" "$SAIDA/sala.txt"; then echo "PASSOU windows sala (dois programas e um terceiro jogador; $(grep -a "certos" "$SAIDA/sala.txt"))"; else echo "FALHOU windows sala: $SAIDA/sala.txt"; grep -ahm4 "FALHOU\|SCRIPT ERROR" "$SAIDA/sala.txt" "$SAIDA/sala_a.txt" "$SAIDA/sala_b.txt"; fi
	kill $A $B 2>/dev/null; wait $A $B 2>/dev/null
}
{ confere; sala; } | tee "$SAIDA/resumo.txt"; [ -n "$SRV" ] && "${LIMPO[@]}" "$SRV" -k
command -v node > /dev/null && node "$RAIZ/tools/equipe/resultados.mjs" registra "$SAIDA/resumo.txt" windows > /dev/null 2>&1      # histórico para o painel
! grep -q "^FALHOU" "$SAIDA/resumo.txt"
