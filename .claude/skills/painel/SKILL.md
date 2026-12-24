---
name: painel
description: "Abre o painel web da equipe do Rastro Selvagem, só nesta máquina, ou manda uma foto dele em um arquivo."
---

- No computador do dono: `node tools/equipe/painel.mjs` e abrir `http://127.0.0.1:4180`. Ele só atende a própria máquina e lê os arquivos da equipe a cada poucos segundos.
- Na nuvem, o dono não alcança esse endereço: gere `node tools/equipe/painel.mjs --exporta painel.html` na pasta temporária e mande o arquivo a ele. Diga que é o retrato daquele momento.

$ARGUMENTS

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
