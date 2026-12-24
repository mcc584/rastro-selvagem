---
name: rodada
description: "Uma rodada completa da equipe do Rastro Selvagem: vigia, escolha das tarefas, trabalho em paralelo, revisão, teste, portão e envio. Usada pela tarefa agendada e quando o dono disser para a equipe trabalhar."
argument-hint: "[pedido do dono, ou vazio para uma rodada normal]"
---

# Rodada da equipe

Você conduz a rodada. Chame cada agente pelo nome com a ferramenta de agentes; se o nome ainda não estiver na lista, use `general-purpose` e mande seguir o arquivo dele em `.claude/agents/`. Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.

Rodada agendada não tem ninguém para responder: não pare para perguntar. O que depende do dono vai para o resumo final.

Pedido desta rodada: $ARGUMENTS

## Passos
0. **Máquina.** Fique em `main` e traga o que houver de novo com `git pull --ff-only`. Depois, `tools/prepara_maquina.sh`: um ou dois minutos em computador novo, segundos em um já pronto.
1. **Retomar.** `node tools/equipe/fila.mjs recuperar` devolve à fila o que ficou interrompido. Leia as últimas 20 linhas de `equipe/diario.md`. Se veio um pedido, registre: `fila.mjs nova "título" --descricao "as palavras dele" --origem dono --prioridade alta`.
2. **Vigia.** `node tools/equipe/monitor.mjs passa` testa, lê os registros, mede e abre tarefa para cada problema. Falha de teste é a primeira tarefa da rodada.
3. **Escolha.** Chame `gerente` para escolher no máximo três tarefas. Quem faz é o agente do bloco, em `equipe/arquitetura.md`; função que atravessa vários blocos é do `programador`. Pedido que toca mais de uma área passa antes por `coordenador`, que divide, e por `prompts`, que escreve.
4. **Ponto.** `node tools/equipe/versao.mjs ponto "rodada de <data>"`.
5. **Trabalho.** `fila.mjs proximas --max 2` diz o que pode rodar junto. Entregue a cada agente o número da tarefa. No máximo dois juntos, e só um usando imagem. Terminou uma, peça as próximas de novo. Assim que começar, envie só a fila (`equipe/tarefas` e `equipe/fila.md`): outra sessão pode abrir uma rodada no meio e pegaria a mesma tarefa. Se o limite de uso do plano acabar, o agente para e o trabalho dele fica guardado: quando o limite voltar, mande uma mensagem para ele continuar em vez de chamar outro.
6. **Revisão.** Para cada entrega: leia a diferença, compare com o pedido e passe `fila.mjs testar T-0000`. Rede e progresso passam também por `seguranca`. O agente `testes` tenta quebrar o que mudou. Não bateu: `fila.mjs recusar T-0000 --motivo "..."`, e o mesmo agente refaz.
7. **Portão.** Sem ninguém editando, `equipe/portao.sh tudo "o que mudou"`.
   - Aprovado: `fila.mjs aprovar T-0000 --teste "portão tudo: N passaram"`, um commit por tarefa e um último com `equipe/` (fila, diário, testes e relatórios), `node tools/equipe/versao.mjs vazamentos` e `git push origin main`, sem pull request. Se alguém enviou antes, traga com `git pull --rebase`, rode `equipe/portao.sh rapido` e envie de novo; nunca force.
   - Recusado: descubra se a culpa é do jogo ou do teste (rode de novo, leia o registro, repita a situação). Teste que falha por sorteio é consertado, nunca ignorado. Na segunda recusa do mesmo agente, chame `gerente`. Na terceira, `versao.mjs volta <ponto>` e a tarefa passa para outro.
8. **Diário.** Uma linha por tarefa em `equipe/diario.md`: quem fez, o que mudou, resultado, quantas vezes foi recusada.
9. **Resumo para o dono.** O que ficou pronto, o que foi recusado e refeito, o que precisa da decisão dele. Se não houve nada a fazer e o vigia passou, uma frase basta.

## Limites
- O dono autorizou enviar para `main` deste repositório. Fora isso, não publique nada, não gaste créditos do Meshy, não apague arquivos dele e não crie repositório sem autorização.
- O jogo só é gerado de novo quando ele pedir ou quando uma mudança pedida por ele tiver passado no portão `tudo`; siga `/publicar`.
