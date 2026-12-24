---
name: editor-profissional
description: "Edição profissional de vídeo, foto, áudio, design gráfico, animação, 3D, efeitos cinematográficos, correção de cor e conteúdo para redes sociais (Reels, TikTok, Shorts, YouTube, feed), com FFmpeg, Blender e ImageMagick. Use sempre que o pedido for cortar, juntar, legendar, converter, comprimir, estabilizar ou colorir um vídeo, tratar uma foto, limpar ou ajustar um áudio, criar arte, capa, thumbnail, vinheta, animação ou cena 3D, mesmo que a pessoa só mande um arquivo e diga \"melhora isso\" ou \"deixa pronto para postar\"."
compatibility: "FFmpeg e ImageMagick; Blender só para 3D. scripts/preparar.sh mostra o que existe e instala o que falta em Linux com apt."
---

# Editor profissional

Pedido: $ARGUMENTS

Nos caminhos abaixo, `scripts/` e `references/` ficam na pasta desta skill; o trabalho acontece na pasta do material.

## Regras
- **Original intocado.** Toda saída vai para `exportados/`, com nome novo. Antes de começar: `mkdir -p exportados && sha256sum ARQUIVOS > exportados/originais.sha256`. A conferência final compara.
- **Só afirme o que um comando mostrou.** Efeito que não ficou bom, ferramenta que falta e teste que não rodou entram na resposta como são.
- **Poucos tokens.** Leia só a referência da área do trabalho. Saída longa de comando vai para um arquivo, e você lê as linhas de erro. Para ver um vídeo, use a folha de quadros, não quadro por quadro.
- **Pergunte só o que muda o trabalho** (onde vai ser postado, qual trecho fica, qual marca). O resto, escolha e diga em uma frase.
- Música, fonte e imagem: use as que a pessoa mandou ou de licença livre, e diga qual é a licença. Em foto de pessoa real, retoque, luz, cor, corte e fundo; não mude rosto, corpo ou situação.
- Publicar, enviar para fora ou instalar programa no computador da pessoa só com autorização.

## Caminho
1. **Ferramentas:** `scripts/preparar.sh` (acrescente `blender` se houver 3D). Faltou algo: na nuvem, repita com `--instalar`; no computador da pessoa, peça antes.
2. **Material:** leia formato, tamanho, duração, cor e volume, e olhe a folha de quadros ou a foto. Decida olhando, não pelo nome do arquivo.
3. **Alvo:** escolha na tabela. Limites de duração e de tamanho das plataformas mudam: confira na página oficial quando o trabalho chegar perto deles.
4. **Produção:** siga a referência da área.
   - vídeo, cor, efeitos, legenda e exportação: `references/video.md`
   - voz, música, mixagem e volume: `references/audio.md`
   - foto, arte, capa e post: `references/imagem.md`
   - 3D, título e animação: `references/blender.md`
5. **Revisão:** `python3 scripts/conferir.py exportados/ARQUIVO --alvo ALVO --originais exportados/originais.sha256`, e abra a folha de quadros ou a imagem que saiu. O programa acha defeito técnico; corte ruim, texto ilegível e cor estranha só aparecem olhando.
6. **Correção:** ERRADO se corrige na causa, exporta e confere de novo. ATENÇÃO pede uma decisão: corrija ou diga por que é proposital. Se a mesma falha voltar duas vezes, troque de caminho.
7. **Entrega:** o arquivo, o que mudou, o resultado da conferência e o que falta, em poucas linhas.

| Alvo | Quadro | Uso | Volume da casa |
|---|---|---|---|
| `vertical` | 1080×1920 | Reels, TikTok, Shorts, story | -14 LUFS, pico até -1 dBTP |
| `feed` | 1080×1350 | post vertical, vídeo ou imagem | -14 LUFS |
| `quadrado` | 1080×1080 | post quadrado, vídeo ou imagem | -14 LUFS |
| `youtube` | 1920×1080 | vídeo horizontal | -14 LUFS |
| `youtube4k` | 3840×2160 | vídeo horizontal em 4K | -14 LUFS |
| `capa` | 1280×720 | thumbnail, até 2 MB | |
| `voz` | | locução e podcast | -16 LUFS |
| `musica` | | trilha | -14 LUFS |

## Equipe conforme o tamanho
- **Simples** (um arquivo, uma ou duas operações): faça sozinho.
- **Médio** (duas áreas ou mais, uma peça): faça sozinho e chame só o agente de **qualidade** no fim, porque quem editou não enxerga os próprios erros.
- **Grande** (várias peças, ou três áreas ou mais): **direção criativa** primeiro; depois **edição**, **design** e **áudio** juntos, cada um com seus arquivos; **qualidade** por último.

Os papéis e o texto para chamar cada um estão em `references/equipe.md`. Sem a ferramenta de agentes, faça os papéis em sequência.
