---
name: entrega-rigorosa
description: "Desenvolve um recurso do pedido à entrega, com planejamento, implementação, revisão independente, testes e aprovação. Use em recursos novos ou mudanças grandes."
argument-hint: "[o que deve ser feito]"
---

Se o projeto tiver `.claude/skills/entrega-rigorosa/SKILL.md` na pasta dele, pare aqui: leia aquele arquivo e siga-o no lugar deste.

Pedido: $ARGUMENTS

Se o pedido estiver vazio, use o que está em discussão na conversa. Pule as etapas que a tarefa não exige e diga quais pulou.

1. **Entender**: escreva o resultado esperado e os critérios de aceite. Pergunte só o que mudaria o resultado.
2. **Analisar**: leia o código envolvido e rode os testes existentes para conhecer o ponto de partida.
3. **Planejar**: `gerente-de-projetos` se houver várias partes; `cto` se a arquitetura mudar; `designer-ui-ux` se houver tela nova.
4. **Desenvolver**: especialista da área. Em paralelo só com arquivos diferentes e contrato já definido.
5. **Revisar e testar**: `revisor-de-codigo` e `engenheiro-de-testes`. Some `especialista-em-seguranca` se houver login, pagamento, dados pessoais, upload ou publicação.
6. **Corrigir** o que bloqueia e executar os testes de novo.
7. **Aprovar**: `diretor-de-qualidade` dá o veredito. Reprovou, volta ao passo 6. Duas reprovações pelo mesmo motivo: leve ao CEO.
8. **Entregar** no formato do CLAUDE.md. Publicar ou fazer deploy continua dependendo de autorização.
