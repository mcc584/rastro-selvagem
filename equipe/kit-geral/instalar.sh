#!/bin/bash
# Instala o kit na configuração global do Claude Code (~/.claude), guardando cópia do que mudar.
# Uso: EMPRESA="Nome" CEO="Nome" bash instalar.sh
set -euo pipefail
K="$(cd "$(dirname "$0")" && pwd)"
D="${CLAUDE_CONFIG_DIR:-${HOME:-/root}/.claude}"
EMPRESA="${EMPRESA:-Minha empresa}"; CEO="${CEO:-Dono}"
B="$D/backups/kit-geral-$(date +%Y%m%d-%H%M%S)-$$"
INI='<!-- kit-geral: início -->'; FIM='<!-- kit-geral: fim -->'
umask 022; mkdir -p "$D/agents" "$D/skills"

guarda(){ # copia para o backup, se existir
  [ -e "$D/$1" ] || return 0
  mkdir -p "$B/$(dirname "$1")"; cp -a "$D/$1" "$B/$1"; echo "cópia: $1"
}
poe(){ # origem, destino relativo
  cmp -s "$1" "$D/$2" && return 0
  guarda "$2"; mkdir -p "$(dirname "$D/$2")"; cp "$1" "$D/$2"
}
for f in "$K"/agents/*.md; do poe "$f" "agents/$(basename "$f")"; done
for s in "$K"/skills/*/SKILL.md; do poe "$s" "skills/$(basename "$(dirname "$s")")/SKILL.md"; done

# CLAUDE.md: só o bloco marcado é nosso; o resto do arquivo fica como está
novo="$(mktemp)"; trap 'rm -f "$novo"' EXIT
C="$D/CLAUDE.md"
if [ -f "$C" ]; then
  a=$(grep -cxF "$INI" "$C" || true); z=$(grep -cxF "$FIM" "$C" || true)
  [ "$a" = "$z" ] && [ "$a" -le 1 ] || { echo "Marcas do kit incompletas em $C; nada mudou nele." >&2; exit 1; }
  awk -v i="$INI" -v f="$FIM" '$0==i{p=1} !p{print} $0==f{p=0}' "$C" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' > "$novo"
  [ -s "$novo" ] && echo >> "$novo"
fi
modelo="$(cat "$K/CLAUDE.modelo.md")"
modelo="${modelo//'{{EMPRESA}}'/"$EMPRESA"}"; modelo="${modelo//'{{CEO}}'/"$CEO"}"
printf '%s\n%s\n%s\n' "$INI" "$modelo" "$FIM" >> "$novo"
poe "$novo" CLAUDE.md
echo "Instalado em $D: $(ls "$K"/agents/*.md | wc -l) agentes e $(ls -d "$K"/skills/*/ | wc -l) comandos."
[ -d "$B" ] && echo "Versões anteriores em $B" || true
