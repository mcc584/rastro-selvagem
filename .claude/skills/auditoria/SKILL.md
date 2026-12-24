---
name: auditoria
description: "Auditoria geral do Rastro Selvagem: equipe, código, testes, segurança, licenças, repositório e automações, com tarefa para cada problema."
argument-hint: "[área para olhar com mais cuidado]"
---

Conferência automática, feita agora:

```!
node tools/equipe/auditoria.mjs 2>&1 || true
```

1. Leia o resultado acima. Cada erro vira uma tarefa: `node tools/equipe/auditoria.mjs --abre-tarefas` já faz isso para o que ele sabe medir.
2. Olhe o que programa não vê, com os agentes certos, em paralelo e só lendo: `codigo` (saúde do código), `seguranca` (o que chega de fora e o que sai para o público), `testes` (o que não tem teste), `otimizacao` (o que ficou mais pesado). Peça a cada um no máximo cinco achados, com arquivo, linha e prova.
3. Confirme cada achado antes de aceitar: repita a situação ou leia o código. Achado sem prova não entra na fila.
4. Conte ao dono: o que está bem, o que está mal em ordem de importância e o número das tarefas abertas. Foco pedido: $ARGUMENTS

Auditoria não conserta nada. Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
