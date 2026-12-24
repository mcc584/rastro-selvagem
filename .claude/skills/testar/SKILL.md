---
name: testar
description: "Roda os testes do Rastro Selvagem e explica o resultado: bateria rápida, inteira, uma área ou um teste."
argument-hint: "[rapido | tudo | nome do teste | nome do agente | windows | ferramentas]"
---

# Testar

O que foi pedido: $ARGUMENTS

1. Escolha: vazio ou `rapido`, `tools/testes/rodar.sh rapido` (um a dois minutos); `tudo`, `tools/testes/rodar.sh tudo` (perto de dez minutos, deixe em segundo plano e acompanhe); nome de um agente, os testes da área dele em `equipe/areas.json`; nome de um teste, só ele; `ferramentas`, `node --test tools/equipe/testes/`; `windows`, `tools/testes/windows.sh`, que abre o `.exe` no Wine.
2. Máquina nova precisa antes de `tools/prepara_maquina.sh`.
3. Falhou? Rode aquele teste de novo, leia o registro indicado na linha `FALHOU` e diga se a culpa é do jogo, do teste ou de sorteio. Abra a tarefa: `node tools/equipe/fila.mjs nova "Teste X no mapa Y falhou" --chave teste:X:Y --agente bugs --descricao "o que o registro mostra"`.
4. Conte: quantos passaram, quais falharam e por quê, e o que não foi testado (taxa de quadros em placa de vídeo, som e Windows de verdade não se medem aqui).

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
