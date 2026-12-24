#!/bin/bash
# Nome antigo dos pontos de restauração; quem faz o trabalho é tools/equipe/versao.mjs.
# Uso: equipe/guarda.sh "motivo"      equipe/guarda.sh lista      equipe/guarda.sh volta <número>
cd "$(dirname "$0")/.." || exit 2
case "$1" in
	lista) exec node tools/equipe/versao.mjs lista;;
	volta) exec node tools/equipe/versao.mjs volta "$2" --confirma;;
	*) exec node tools/equipe/versao.mjs ponto "${1:-sem motivo}";;
esac
