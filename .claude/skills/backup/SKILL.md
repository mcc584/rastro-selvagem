---
name: backup
description: "Cria um ponto de restauração do Rastro Selvagem, mostra os que existem ou volta para um deles."
argument-hint: "[motivo | lista | voltar 0003]"
---

# Ponto de restauração

O que foi pedido: $ARGUMENTS

- Vazio ou um motivo: `node tools/equipe/versao.mjs ponto "motivo"`. Guarda a pasta inteira como está, sem mexer em nada.
- Para guardar também no GitHub: o mesmo comando com `--envia`. O repositório é público: ele confere antes se há chave, e-mail ou caminho de pessoa.
- `lista`: `node tools/equipe/versao.mjs lista`.
- Voltar: primeiro `node tools/equipe/versao.mjs volta <ponto ou v1.0.0>`, que só mostra o que mudaria. Conte isso ao dono e peça a confirmação dele; com ela, repita com `--confirma`. O estado de agora vira um ponto novo antes, e nada é apagado.

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
