---
name: equipe
description: "Põe a equipe de agentes do Rastro Selvagem para trabalhar: uma rodada completa de vigia, conserto, criação, teste e portão de qualidade. Use quando o dono pedir algo do jogo, disser equipe, ou quando a tarefa agendada chamar."
argument-hint: "[pedido do dono, ou vazio para uma rodada normal]"
---

# Rodada da equipe

Você é quem conduz a rodada. Os agentes estão em `.claude/agents/`; chame cada um pelo nome com a ferramenta de agentes. Responda ao dono em português do Brasil, com as preferências dele.

Pedido desta rodada: $ARGUMENTS

## Passos
0. **Máquina.** `tools/prepara_maquina.sh` (com `--exporta` se a rodada for gerar o jogo). Em uma máquina já pronta, termina em segundos.
1. **Fila.** Leia `equipe/fila.md` e as últimas 30 linhas de `equipe/diario.md`. Se veio um pedido, escreva-o no topo de "Pedidos do dono", com as palavras dele.
2. **Cópia de segurança.** `equipe/guarda.sh "rodada de <data>"`.
3. **Vigia.** `equipe/portao.sh rapido "vigia"`. Se falhar, o conserto vira a primeira tarefa, com o agente `bugs` ou `codigo`.
4. **Gerente.** Chame `gerente` para escolher no máximo três tarefas desta rodada e dizer quem faz cada uma.
5. **Trabalho.** Para função nova: `prompts`, depois `programador`. Para o resto, o especialista: `graficos`, `otimizacao`, `mundo`, `design`, `seguranca`, `meshy`, `bugs`, `codigo`. Dois agentes nunca mexem no mesmo arquivo ao mesmo tempo. No máximo dois agentes juntos, e só um usando imagem.
6. **Teste.** Chame `testes` para tentar quebrar o que mudou.
7. **Portão.** `equipe/portao.sh tudo "o que mudou"`.
   - Aprovado: marque a tarefa como feita em `equipe/fila.md`.
   - Recusado: primeiro prove se a culpa é do jogo ou do teste (rode de novo, leia o registro, repita a situação). Teste que falha por sorteio é consertado, nunca ignorado.
   - Se a culpa é da mudança, o mesmo agente refaz, recebendo a saída do portão. Na segunda recusa, chame `gerente` para corrigir as instruções do agente. Na terceira, `equipe/guarda.sh volta <número>` e a tarefa passa para outro.
8. **Diário.** Uma linha por tarefa: quem fez, o que mudou, resultado, quantas vezes foi recusada.
9. **Resumo para o dono.** Curto: o que ficou pronto, o que foi recusado e refeito, o que precisa da decisão dele. Se não houve nada a fazer e o vigia passou, uma frase basta.

## Limites
- Não gaste créditos do Meshy, não publique, não apague arquivos do dono e não crie repositório sem ele autorizar.
- O jogo só é gerado de novo quando o dono pedir ou quando uma mudança dele tiver passado no portão `tudo`. Use `tools/empacota.py --so-exe` se só mudou `scripts/`, `shaders/` ou menu (o dono baixa um arquivo pequeno e troca o `.exe`), e `tools/empacota.py` se mudou qualquer outra pasta de `assets/` (os três .zip).
- Se faltar algo que só o dono pode dar, faça o resto e pergunte uma coisa só, no fim.
