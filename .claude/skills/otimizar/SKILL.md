---
name: otimizar
description: "Mede e melhora o desempenho do Rastro Selvagem: custo por quadro, memória, tempo de abrir o mapa e tamanho do arquivo."
argument-hint: "[o que está pesado]"
---

# Otimizar

Alvo: $ARGUMENTS

1. Meça como está, com a máquina livre: `node tools/equipe/monitor.mjs mede` (custo por quadro, tempo de abrir e memória, nos três mapas). Para memória de vídeo, `tools/testes/vram.gd`, uma por vez.
2. Chame `otimizacao` com os números e uma tarefa: o maior custo primeiro. Se o caminho for baixar a qualidade da imagem, `graficos` decide junto.
3. Uma mudança por vez, medida três vezes antes e três depois.
4. `tools/testes/rodar.sh t10` e os testes do que mudou; depois `equipe/portao.sh tudo`.
5. Conte com os números de antes e depois. Ganho menor que a variação entre duas medidas iguais não é ganho. A taxa de quadros na placa de vídeo do dono não se mede aqui.

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
