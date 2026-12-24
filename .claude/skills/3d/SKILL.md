---
name: 3d
description: "Pedido de modelo 3D para o Rastro Selvagem pelo Meshy: prepara, mostra o custo, envia com autorização, confere e coloca no jogo."
argument-hint: "o que modelar"
---

# Modelo 3D

Pedido do dono: $ARGUMENTS

Acesso ao Meshy, conferido agora:

```!
node tools/equipe/meshy.mjs estado 2>&1 || true
```

1. Sem pedido, pergunte o que ele quer. Com pedido, chame o agente `meshy` para prepará-lo: isso não gasta nada.
2. **Com acesso** (chave ou servidor MCP): mostre o texto preparado e o custo em créditos, e peça a autorização dele para aquele gasto. Só então `meshy` envia, acompanha, confere e integra. Se as ferramentas do Meshy aparecerem só para você, e não para ele, faça você a geração e entregue o arquivo com `node tools/equipe/meshy.mjs receber M-0001 arquivo.glb`.
3. **Sem acesso**: diga qual das duas portas falta abrir e deixe o pedido preparado na lista. A mais simples é ligar o Meshy como conector em claude.ai/customize/connectors, com o endereço `https://mcp.meshy.ai/mcp`: aceita qualquer plano, até o gratuito. A outra é uma chave da API, que o Meshy só dá do plano Pro para cima; ela é guardada nas configurações do ambiente, nunca no bate-papo.
4. Não finja geração e não coloque outro modelo no lugar.

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
