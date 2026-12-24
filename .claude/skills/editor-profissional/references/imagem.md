# Foto, arte e capa

ImageMagick 6 usa `convert`; o 7, `magick`. Comece com `IM=$(command -v magick || command -v convert)`.

## Foto
Ordem: orientação, enquadramento, exposição, branco, contraste, cor, ruído, tamanho, nitidez.
```bash
IM=$(command -v magick || command -v convert)
$IM foto.jpg -auto-orient -colorspace sRGB -crop 1600x1000+160+40 +repage -level 1%,98%,1.05 -sigmoidal-contrast 3,50% -modulate 101,108,100 -unsharp 0x0.8+0.6+0.02 -quality 92 tratada.jpg
$IM foto.jpg tratada.jpg -resize x600 +append comparacao.jpg
```
- `-modulate` é brilho, saturação e matiz; pele fica artificial acima de 112 na saturação.
- Branco puxado: `-channel R -evaluate multiply 1.04 -channel B -evaluate multiply 0.97 +channel`.
- Ruído: `-statistic NonPeak 3x3` ou, melhor, `ffmpeg -i foto.jpg -vf nlmeans=s=2.5 limpa.png`.
- Ampliar mais de duas vezes não cria detalhe: diga isso em vez de prometer.
- Fundo liso sai com `-fuzz 8% -transparent COR`; fundo comum pede recorte por máscara, e cabelo quase nunca fica limpo assim.

## Arte e capa
Uma ideia por peça: um assunto, uma frase, uma ação. Margem de 7%, no máximo duas fontes, contraste forte entre texto e fundo.
```bash
IM=$(command -v magick || command -v convert)
$IM foto.jpg -auto-orient -resize 1080x1350^ -gravity center -extent 1080x1350 \
  \( -size 1080x760 gradient:'rgba(0,0,0,0)-rgba(0,0,0,0.80)' \) -gravity south -composite \
  \( -background none -fill white -font DejaVu-Sans-Bold -size 920x260 -gravity southwest caption:"$(cat titulo.txt)" \) -gravity southwest -geometry +80+120 -composite \
  -colorspace sRGB -strip -quality 92 post.jpg
$IM post.jpg -resize 320x teste_celular.jpg
```
- `caption:` com `-size LxA` ajusta a letra à caixa. Veja as fontes com `$IM -list font | grep Font:`.
- Abra `teste_celular.jpg`: se não der para ler ali, a frase é longa ou a letra é pequena.
- Capa de vídeo: 1280×720, até cinco palavras, rosto ou objeto grande, nada no canto de baixo à direita, onde fica a duração.
- Logo: use o arquivo original, com espaço livre em volta igual à altura de uma letra dele. Não redesenhe nem mude a cor.

## Exportar
- Foto e post: JPEG 88 a 92 em sRGB. Arte com texto fino ou transparência: PNG. Site: WebP 82.
- Capa acima de 2 MB: `-define jpeg:extent=1900KB`.
