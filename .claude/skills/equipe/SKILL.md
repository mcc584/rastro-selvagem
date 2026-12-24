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

Se ele pediu para a equipe trabalhar, use a skill `rodada`. Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
