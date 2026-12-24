---
name: corrigir
description: "Identifica a causa raiz de um erro, corrige e comprova a correção."
argument-hint: "[erro ou comportamento]"
---

Se o projeto tiver `.claude/skills/corrigir/SKILL.md` na pasta dele, pare aqui: leia aquele arquivo e siga-o no lugar deste.

Problema: $ARGUMENTS

1. Reproduza o erro e guarde a mensagem completa. Se não reproduzir, diga o que tentou e o que falta saber.
2. Erro simples e evidente: corrija direto. Causa incerta: chame `especialista-em-correcao-de-erros` com a forma de reproduzir.
3. Corrija a causa, com a menor mudança possível, sem esconder o sintoma.
4. Crie um teste que falhava antes e passa agora, quando o projeto tiver testes.
5. Repita o caso original e rode a suíte. Mudança relevante passa por `revisor-de-codigo`.
6. Entregue a causa em uma frase, a correção e a prova.
