# 3D e animação

O Blender trabalha sem janela, por script: `blender -b --factory-startup -P cena.py -- opções`. Sem placa de vídeo use o Cycles na CPU; o EEVEE precisa de tela.

## Título ou logo pronto
`scripts/titulo3d.py` faz texto ou SVG em 3D com luz de estúdio, entrada animada e fundo transparente. Primeiro um quadro de prova, olhe, e só então a sequência.
```bash
blender -b --factory-startup -P scripts/titulo3d.py -- --texto "MARCA" --saida prova --quadro 960x540 --amostras 24 --so 60 2>&1 | grep -E "CERTO|ERRADO|Error"
blender -b --factory-startup -P scripts/titulo3d.py -- --texto "MARCA" --saida quadros --quadro 640x360 --dur 1 --amostras 16 2>&1 | grep -E "CERTO|ERRADO|Error"
ffmpeg -v error -y -i entrada.mp4 -framerate 30 -i quadros/q_%04d.png -filter_complex "[1:v]scale=1280:-2[t];[0:v][t]overlay=(W-w)/2:(H-h)/2:eof_action=pass[v]" -map "[v]" -map 0:a? -c:v libx264 -crf 14 -preset fast -c:a copy com_titulo.mp4
```
Na entrega, desenhe no quadro e no ritmo do vídeo, com 48 a 128 amostras. Meça o tempo do quadro de prova e multiplique antes de começar: sequência longa em 1080p na CPU leva horas, e a pessoa precisa saber disso antes.

## Cena própria
- Parta de `scripts/titulo3d.py`: câmera, três luzes, material, chaves de animação e saída já estão lá. Unidade é o metro; o eixo Z é para cima.
- Produto: base de cor, metal e rugosidade medidas pela foto; chão claro com sombra suave; câmera de 50 a 85 mm.
- Movimento: aceleração e freio suaves (`CUBIC`), nada parado de repente, desfoque de movimento ligado.
- Saída em PNG numerado, nunca direto em vídeo: se parar no meio, os quadros prontos ficam.
- Grão: suba as amostras. A limpeza de ruído do Blender não vem em toda instalação, e o script avisa no fim; sem ela, `nlmeans=s=2` no FFmpeg resolve grão leve.
- Confira: número de arquivos igual a duração × ritmo, primeiro, meio e último quadro abertos, e a sequência montada em vídeo com `conferir.py`.

## Animação 2D
Texto e formas simples saem mais rápido no FFmpeg (`drawtext`, `overlay` com `x` e `y` em função de `t`). Use o Blender quando houver luz, volume ou câmera.
