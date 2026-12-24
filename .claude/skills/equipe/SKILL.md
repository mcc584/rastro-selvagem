---
name: equipe
description: "Mostra a equipe do Rastro Selvagem: agentes cadastrados, quem está trabalhando, em quê, e o que cada um já entregou."
argument-hint: "[pergunta sobre a equipe]"
---

Situação medida agora:

```!
node tools/equipe/estado.mjs equipe 2>&1 || true
```

Mostre ao dono o que está acima em uma tabela curta: área, agente, o que está fazendo agora e quantas tarefas concluiu. Agrupe por área e não mude nenhum número. Se ele perguntou algo específico, responda só isso: $ARGUMENTS

**Pedido de rodada.** Se o pedido é para a equipe trabalhar, ou se você abriu este arquivo por causa da mensagem da tarefa agendada, mostrar a equipe não basta: siga `.claude/skills/rodada/SKILL.md` do começo ao fim, como uma rodada normal.

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
