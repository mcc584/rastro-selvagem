#!/bin/bash
# Compila todos os scripts com os avisos do Godot ligados e acusa variável, sinal ou código que ninguém usa, valor nunca definido
# e função de uma linha que altera a cópia de uma variável. Roda em uma cópia temporária feita de atalhos; o projeto não muda.
RAIZ=$(cd "$(dirname "$0")/../.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
for f in .godot assets shaders scenes scripts tools icon.png icon.png.import; do ln -s "$RAIZ/$f" "$D/$f"; done
{ cat "$RAIZ/project.godot"; printf '\n[debug]\n\ngdscript/warnings/enable=true\ngdscript/warnings/directory_rules={}\n'
for a in unused_variable unused_private_class_variable unused_signal unassigned_variable unassigned_variable_op_assign unreachable_code unreachable_pattern standalone_expression incompatible_ternary confusable_capture_reassignment confusable_local_usage enum_variable_without_default assert_always_false native_method_override; do echo "gdscript/warnings/$a=2"; done; } > "$D/project.godot"
timeout -k 2 60 godot --headless --path "$D" -s tools/testes/todos.gd > "$D/saida.txt" 2>&1
grep -q "scripts com problema" "$D/saida.txt" || { echo "FALHOU avisos: a conferência não terminou"; tail -3 "$D/saida.txt"; exit 1; }
n=$(grep -c "treated as error" "$D/saida.txt")
[ "$n" = 0 ] && { echo "PASSOU avisos (nenhuma sobra nem variável trocada nos scripts)"; exit 0; }
echo "FALHOU avisos: $n"; grep -A2 "treated as error" "$D/saida.txt" | grep -oE "Parse Error: .*|res://scripts/[^)]*" | sed 's/Parse Error: //; s/ (Warning treated as error.)//' ; exit 1
