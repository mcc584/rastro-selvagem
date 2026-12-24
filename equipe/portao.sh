#!/bin/bash
# Portão de qualidade. Trabalho que não passa aqui é recusado e volta para quem fez.
# Uso: equipe/portao.sh [rapido|tudo] "o que mudou"
cd "$(dirname "$0")/.." || exit 2
nivel=${1:-rapido}; oque=${2:-sem descrição}; quando=$(date -u +"%Y-%m-%d %H:%M UTC"); mkdir -p equipe
exec 8>/tmp/rastro_portao.lock; flock 8
# o vigia do GitHub recusa o envio que a auditoria acusa: melhor saber aqui, antes da bateria
[ "$nivel" = tudo ] && command -v node > /dev/null && { node tools/equipe/auditoria.mjs > /tmp/rastro_auditoria.txt || { grep -v "^certo" /tmp/rastro_auditoria.txt; echo "RECUSADO: corrija o que a auditoria achou e rode de novo"; exit 1; }; }
novos=$(find assets -newer .godot/uid_cache.bin \( -name "*.png" -o -name "*.jpg" -o -name "*.glb" -o -name "*.wav" -o -name "*.ogg" -o -name "*.ttf" \) 2>/dev/null | head -1)
[ -n "$novos" ] && { echo "Importando arquivos novos..."; timeout 900 godot --headless --path . --import >/tmp/rastro_import.txt 2>&1; }
PORTAO=1 SAIDA=/tmp/rastro_testes tools/testes/rodar.sh "$nivel" | tee /tmp/rastro_portao.txt; r=${PIPESTATUS[0]}
passou=$(grep -c "^PASSOU" /tmp/rastro_portao.txt); falhou=$(grep -c "^FALHOU " /tmp/rastro_portao.txt)
if [ "$r" = 0 ] && [ "$passou" -gt 0 ]; then v="APROVADO"; else v="RECUSADO"; r=1; fi
echo "$v: $passou testes passaram, $falhou falharam"
{ echo "- $quando, $v ($nivel): $oque. $passou passaram, $falhou falharam."; grep "^FALHOU" /tmp/rastro_portao.txt | sed 's/^/  - /'; } >> equipe/diario.md
# histórico para o painel e uma tarefa para cada teste que falhou
command -v node > /dev/null && node tools/equipe/resultados.mjs registra /tmp/rastro_portao.txt "$nivel" --portao "$oque"
exit $r
