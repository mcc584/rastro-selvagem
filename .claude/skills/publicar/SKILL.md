---
name: publicar
description: "Prepara uma versão nova do Rastro Selvagem para Windows: confere, numera, gera o .exe, testa, marca a versão estável e entrega ao dono."
argument-hint: "[número da versão]"
---

# Publicar

Versão ou observação do dono: $ARGUMENTS

```!
node tools/equipe/versao.mjs situacao 2>&1 || true
```

Conduza com o agente `publicacao`. Chamar este comando já é a autorização do dono para gerar, marcar a versão em `main` e `estavel` e mandar o arquivo a ele na conversa.

1. Portão `tudo` aprovado para os arquivos de agora: `node tools/equipe/resultados.mjs valido`. Se não, rode `equipe/portao.sh tudo "versão nova"`.
2. Número: conserto muda o último, novidade muda o do meio. Atualize `project.godot`, `export_presets.cfg` e `build/LEIA-ME.txt`, com o que mudou escrito para quem joga.
3. Gere: `python3 tools/empacota.py --so-exe` se só mudou `scripts/`, `shaders/` ou menu; senão `python3 tools/empacota.py`, depois de `tools/prepara_maquina.sh --completo`.
4. `tools/testes/windows.sh` abre o `.exe` nos três mapas, confere o progresso salvo e joga uma sala: um programa abre, outro igual entra e um terceiro jogador confere o que chega.
5. Commit e `node tools/equipe/versao.mjs confere X.Y.Z`. Se não faltar nada, `versao.mjs publica X.Y.Z`.
6. Mande o arquivo na conversa e diga em duas linhas como instalar.
7. Entrega em quatro partes: arquivos alterados; comando e código de saída do build; testes e resultados; o que foi visto no jogo de verdade e o que não foi.

Responda ao dono em português do Brasil, curto, começando pelo resultado, com as preferências dele.
