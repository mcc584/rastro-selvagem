#!/bin/bash
# Guarda uma cópia do código antes de mexer; volta uma cópia quando o trabalho é recusado.
# Uso: equipe/guarda.sh "motivo"      equipe/guarda.sh lista      equipe/guarda.sh volta <número>
cd "$(dirname "$0")/.." || exit 2
mkdir -p equipe/copias; oque="scripts shaders scenes project.godot export_presets.cfg tools/testes"
case "$1" in
	lista) for a in equipe/copias/*.tar.gz; do n=$(basename "$a" .tar.gz); echo "$n $(cat "equipe/copias/$n.txt" 2>/dev/null)"; done;;
	volta) a="equipe/copias/$2.tar.gz"; [ -f "$a" ] || { echo "não existe a cópia $2"; exit 1; }
		"$0" "antes de voltar para a cópia $2" >/dev/null; s="equipe/copias/sobras_$2"
		# arquivo criado depois da cópia sai do caminho, sem ser apagado
		comm -13 <(tar -tzf "$a" | grep -v "/$" | sort) <(find $oque -type f | sort) | while read -r f; do mkdir -p "$s/$(dirname "$f")"; mv "$f" "$s/$f"; echo "tirado do caminho: $f (está em $s)"; done
		tar -xzf "$a" && echo "código voltou para a cópia $2";;
	*) u=$(ls equipe/copias/*.tar.gz 2>/dev/null | sed 's#.*/##; s#\.tar\.gz##' | sort -n | tail -1); n=$(printf "%04d" $((10#${u:-0} + 1)))
		tar -czf "equipe/copias/$n.tar.gz" $oque && echo "$(date -u +"%Y-%m-%d %H:%M UTC") ${1:-sem motivo}" > "equipe/copias/$n.txt" && echo "cópia $n";;
esac
