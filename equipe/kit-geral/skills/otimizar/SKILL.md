---
name: otimizar
description: "Mede e melhora o desempenho e o consumo de recursos do projeto, com números de antes e depois."
argument-hint: "[o que está lento, opcional]"
---

Se o projeto tiver `.claude/skills/otimizar/SKILL.md` na pasta dele, pare aqui: leia aquele arquivo e siga-o no lugar deste.

Alvo: $ARGUMENTS

1. Defina o que medir: carregamento, tamanho do pacote, consulta, memória, latência ou custo. Sem alvo indicado, meça o fluxo principal.
2. Chame `especialista-em-desempenho` com o alvo e o comando de medição. Ele registra o antes, corrige o maior gargalo e mede de novo nas mesmas condições.
3. Mudança sem ganho mensurável é desfeita.
4. Rode os testes e passe a mudança por `revisor-de-codigo`.
5. Entregue uma tabela com métrica, antes, depois e como foi medido.
