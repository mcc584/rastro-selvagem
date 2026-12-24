---
name: relatorio
description: "Gera o relatório do Rastro Selvagem com dados reais: tarefas, testes, desempenho, mudanças e integrações."
argument-hint: "[período ou assunto]"
---

```!
node tools/equipe/estado.mjs relatorio --grava 2>&1 || true
```

O relatório acima foi gravado em `equipe/relatorios/`. Resuma para o dono em até dez linhas: o que foi feito no período, o que os testes dizem, o que piorou e o que precisa da decisão dele. Não acrescente número que não esteja nele. Se ele pediu um período ou assunto, foque nisso: $ARGUMENTS

Se ele quiser ver em tela, `node tools/equipe/painel.mjs --exporta painel.html` gera o painel em um arquivo só, e você manda o arquivo. Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
