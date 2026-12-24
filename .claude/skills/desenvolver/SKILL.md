---
name: desenvolver
description: "Desenvolve uma funcionalidade no Rastro Selvagem do pedido até o teste: tarefa escrita, código, revisão e portão. Use quando o dono pedir algo novo ou uma mudança no jogo."
argument-hint: "o que você quer no jogo"
---

# Desenvolver

Pedido do dono, com as palavras dele: $ARGUMENTS

Você conduz e só para quando estiver pronto, ou quando faltar algo que só o dono pode dar. Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.

1. Se o pedido veio vazio, pergunte o que ele quer. Se veio, comece: não peça confirmação do que já está dito.
2. Procure antes no jogo: talvez já exista e só precise ser ligado ou melhorado. `node tools/equipe/fila.mjs lista` mostra se já foi pedido.
3. `prompts` escreve a tarefa. Se tocar mais de uma área, `coordenador` divide em tarefas com dependências e arquivos reservados. Pedido pequeno, de um arquivo só, vai direto ao dono da área em `equipe/areas.json`.
4. `node tools/equipe/versao.mjs ponto "antes de <pedido>"`.
5. `fila.mjs proximas --max 2`: chame juntos os que podem começar, cada um com o número da tarefa.
6. Revise cada entrega contra o pedido, lendo a diferença. `testes` tenta quebrar. Entrega que não bate é recusada com o motivo e o mesmo agente refaz.
7. `equipe/portao.sh tudo "o que mudou"`. Só aprovado conta como pronto.
8. Aprove as tarefas, faça os commits e envie, como no passo 7 da skill `rodada`.
9. Conte: o que mudou para quem joga, os arquivos, os testes com o resultado e o que não deu para verificar. Se ele quiser jogar já, siga `/publicar`.
