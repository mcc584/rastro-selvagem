# Vídeo

Nos exemplos: `entrada.mp4` é o material, `v.mp4` o passo atual e `montagem.mp4` o resultado antes da exportação. Entre um passo e outro use `-crf 14 -preset fast`; a perda se acumula, então junte o que der em um comando só.

Ordem que evita retrabalho: corte, estabilização, ruído, cor, efeitos, texto e legenda, som, exportação.

## Ler
```bash
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,pix_fmt,color_transfer,sample_rate,channels:format=duration,size -of compact entrada.mp4
ffmpeg -v error -y -i entrada.mp4 -vf "fps=12/6,scale=320:-2,tile=4x3" -frames:v 1 folha.jpg
```
O 6 é a duração em segundos: a folha mostra 12 momentos. `color_transfer` igual a `smpte2084` ou `arib-std-b67` é HDR: converta antes da cor.

## Cortar e juntar
Sem recompressão o corte cai no quadro-chave mais próximo; para corte exato, recomprima.
```bash
ffmpeg -v error -y -ss 1 -to 4 -i entrada.mp4 -c copy rapido.mp4
ffmpeg -v error -y -ss 1 -to 4 -i entrada.mp4 -c:v libx264 -crf 14 -preset fast -c:a aac -b:a 256k a.mp4
ffmpeg -v error -y -ss 3 -to 6 -i entrada.mp4 -c:v libx264 -crf 14 -preset fast -c:a aac -b:a 256k b.mp4
```
Junção com transição: `offset` é a duração do primeiro menos a da transição. Os dois precisam do mesmo quadro e ritmo.
```bash
ffmpeg -v error -y -i a.mp4 -i b.mp4 -filter_complex "[0:v]fps=30,settb=AVTB[x];[1:v]fps=30,settb=AVTB[y];[x][y]xfade=transition=fade:duration=0.5:offset=2.5[v];[0:a][1:a]acrossfade=d=0.5[a]" -map "[v]" -map "[a]" -c:v libx264 -crf 14 -preset fast -c:a aac -b:a 256k junto.mp4
```
Corte seco é o padrão. Transição só quando muda o lugar, o tempo ou o assunto.

## Horizontal para vertical
O primeiro corta e segue o assunto (troque `(iw-ow)/2` pela posição dele); o segundo mostra tudo sobre o próprio fundo desfocado.
```bash
ffmpeg -v error -y -i entrada.mp4 -vf "crop=ih*9/16:ih:(iw-ow)/2:0,scale=1080:1920:flags=lanczos,setsar=1" -c:v libx264 -crf 14 -preset fast -c:a copy v.mp4
ffmpeg -v error -y -i entrada.mp4 -filter_complex "[0:v]split[f][p];[f]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,gblur=sigma=30,eq=brightness=-0.08[g];[p]scale=1080:-2:flags=lanczos[q];[g][q]overlay=(W-w)/2:(H-h)/2,setsar=1[v]" -map "[v]" -map 0:a? -c:v libx264 -crf 14 -preset fast -c:a copy v_fundo.mp4
```

## Estabilizar e limpar
```bash
ffmpeg -v error -y -i entrada.mp4 -vf vidstabdetect=shakiness=6:result=tremor.trf -f null -
ffmpeg -v error -y -i entrada.mp4 -vf "vidstabtransform=input=tremor.trf:smoothing=20:optzoom=1,unsharp=5:5:0.4" -c:v libx264 -crf 14 -preset fast -c:a copy firme.mp4
ffmpeg -v error -y -i entrada.mp4 -vf "hqdn3d=2:1.5:4:3" -c:v libx264 -crf 14 -preset fast -c:a copy limpo.mp4
```
Ruído forte: `nlmeans=s=3` no lugar de `hqdn3d`, bem mais lento. Rosto que parece plástico é ruído tirado demais.

## Cor
Primeiro corrige (exposição, branco, contraste), depois dá o clima. Mexa pouco e compare lado a lado.
```bash
ffmpeg -v error -y -i entrada.mp4 -vf "eq=brightness=0.02:contrast=1.06:saturation=1.08:gamma=1.03,colorbalance=rm=0.02:bm=-0.02,curves=m='0/0 0.25/0.22 0.75/0.79 1/1'" -c:v libx264 -crf 14 -preset fast -c:a copy cor.mp4
ffmpeg -v error -y -i cor.mp4 -filter_complex "[0:v]format=gbrp,split[a][b];[b]lut3d=look.cube[c];[a][c]blend=all_mode=normal:all_opacity=0.4,format=yuv420p[v]" -map "[v]" -map 0:a? -c:v libx264 -crf 14 -preset fast -c:a copy clima.mp4
ffmpeg -v error -y -i entrada.mp4 -i cor.mp4 -filter_complex "[0:v]crop=iw/2:ih:0:0[e];[1:v]crop=iw/2:ih:iw/2:0[d];[e][d]hstack" -frames:v 1 comparacao.jpg
```
Em `blend`, 0.4 é quanto fica do original: 60% de LUT. HDR para tela comum:
```bash
ffmpeg -v error -y -i hdr.mp4 -vf "zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p" -c:v libx264 -crf 14 -preset fast -c:a copy sdr.mp4
```

## Efeitos
```bash
ffmpeg -v error -y -i entrada.mp4 -vf "setpts=2*PTS,minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc" -af atempo=0.5 -c:v libx264 -crf 14 -preset fast lento.mp4
ffmpeg -v error -y -i entrada.mp4 -vf "vignette=PI/5,noise=alls=6:allf=t,drawbox=y=0:h=ih*0.12:color=black:t=fill,drawbox=y=ih*0.88:h=ih*0.12:color=black:t=fill" -c:v libx264 -crf 14 -preset fast -c:a copy cinema.mp4
ffmpeg -v error -y -loop 1 -i foto.jpg -vf "scale=3840:-2,zoompan=z='min(1+0.0008*on,1.2)':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=1:s=1920x1080:fps=30" -t 4 -c:v libx264 -crf 14 -preset fast -pix_fmt yuv420p foto_viva.mp4
ffmpeg -v error -y -i entrada.mp4 -i verde.mp4 -filter_complex "[1:v]chromakey=0x00FF00:0.16:0.06,despill=type=green[p];[0:v][p]overlay=shortest=1[v]" -map "[v]" -map 0:a? -c:v libx264 -crf 14 -preset fast recorte.mp4
```
`minterpolate` é lento (mais de dois minutos para 6 segundos em 1080p em quatro núcleos) e erra em movimento rápido: teste em um trecho, olhe a folha e, se deformar, fique em 70% da velocidade. No chroma, pegue o verde real do material com um conta-gotas em vez de `0x00FF00`.

## Texto e legenda
```bash
ffmpeg -v error -y -i entrada.mp4 -vf "drawtext=textfile=titulo.txt:font='DejaVu Sans':fontsize=h*0.05:fontcolor=white:borderw=3:x=(w-text_w)/2:y=h*0.18:alpha='min(1,t/0.4)'" -c:v libx264 -crf 14 -preset fast -c:a copy texto.mp4
ffmpeg -v error -y -i entrada.mp4 -vf "subtitles=legenda.srt:force_style='FontName=DejaVu Sans,FontSize=16,Bold=1,Outline=2,Shadow=0,Alignment=2,MarginV=40'" -c:v libx264 -crf 14 -preset fast -c:a copy legendado.mp4
```
`FontSize` e `MarginV` contam em uma tela de 288 linhas: 11 vira 73 pixels em 1920 de altura. No vertical, deixe livres os 15% de cima, os 25% de baixo e a faixa da direita, onde os botões do aplicativo cobrem. Até duas linhas, e tempo para ler: perto de 15 letras por segundo. Transcrição só de fala que você ouviu com ferramenta ou de texto que a pessoa mandou.

## Exportar
```bash
ffmpeg -v error -y -i v.mp4 -vf "scale=1080:1920:flags=lanczos,setsar=1,fps=30,format=yuv420p,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709" -c:v libx264 -profile:v high -preset slow -crf 18 -maxrate 16M -bufsize 32M -g 60 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -c:a aac -b:a 256k -ar 48000 -movflags +faststart montagem.mp4
```
- Volume: `scripts/volume.sh montagem.mp4 exportados/nome.mp4 -14`, sem recomprimir a imagem.
- Ritmo: mantenha o do material (24, 25, 30, 60). Passar de 24 para 30 treme.
- Cópia para arquivar ou editar depois: `-c:v prores_ks -profile:v 3 -pix_fmt yuv422p10le -c:a pcm_s24le mestre.mov`.
- GIF: `-vf "fps=15,scale=480:-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" saida.gif`.
