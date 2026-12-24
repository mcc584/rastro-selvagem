---
name: status
description: "Estado geral do Rastro Selvagem: versão, testes, fila de tarefas, monitor, integrações e problemas em aberto."
---

Medido agora:

```!
node tools/equipe/estado.mjs status 2>&1 || true
```

Conte ao dono, em poucas linhas: o jogo está passando nos testes ou não e quando foi o último portão, o que está sendo feito, o que está parado e o que depende dele. Use só o que está acima; o que aparece como não medido, diga que não foi medido. $ARGUMENTS

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
