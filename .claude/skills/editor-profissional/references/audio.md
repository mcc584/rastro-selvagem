# Áudio

Ordem: ruído, equalização, compressão, música, volume. O volume é sempre o último passo.

## Ler
```bash
ffmpeg -hide_banner -nostats -i voz.wav -af "ebur128=peak=true:framelog=quiet,silencedetect=n=-45dB:d=0.8" -f null - 2>&1 | grep -E "I:|LRA:|Peak:|silence_"
```
Você não ouve o arquivo: diga o que mediu e peça à pessoa para ouvir o que depende de ouvido (timbre, respiração, sotaque de voz limpa demais).

## Limpar a voz
```bash
ffmpeg -v error -y -i voz.wav -af "highpass=f=80,afftdn=nr=12:nf=-40,equalizer=f=300:t=q:w=1:g=-2,equalizer=f=4000:t=q:w=1:g=2,deesser=i=0.3,acompressor=threshold=0.1:ratio=3:attack=8:release=120:makeup=1.6" voz_limpa.wav
```
`nr` acima de 20 deixa a voz metálica. Zumbido de tomada no Brasil é 60 Hz: `bandreject=f=60:w=4,bandreject=f=120:w=4`.

## Tirar silêncios
```bash
ffmpeg -v error -y -i voz.wav -af "silenceremove=start_periods=1:start_threshold=-45dB:stop_periods=-1:stop_duration=0.6:stop_threshold=-45dB" voz_justa.wav
```
Só em áudio sem imagem. Com vídeo, corte som e imagem juntos nos tempos que o `silencedetect` mostrou.

## Música que abaixa quando a voz entra
```bash
ffmpeg -v error -y -i voz_limpa.wav -stream_loop -1 -i musica.wav -filter_complex "[0:a]aresample=48000,asplit[v][k];[1:a]aresample=48000,volume=0.35[m];[m][k]sidechaincompress=threshold=0.03:ratio=8:attack=20:release=400[b];[v][b]amix=inputs=2:duration=first:normalize=0,afade=t=in:d=0.3[a]" -map "[a]" mixado.wav
```
A voz fica de 12 a 18 dB acima da música. Fim da trilha: `afade=t=out:st=INICIO:d=1.5`.

## Volume e troca do áudio de um vídeo
```bash
scripts/volume.sh mixado.wav trilha.wav -14
ffmpeg -v error -y -i entrada.mp4 -i trilha.wav -map 0:v -map 1:a -c:v copy -c:a aac -b:a 256k -shortest -movflags +faststart com_trilha.mp4
```
Fala fora da boca: atrase o som com `-itsoffset 0.12` antes do `-i` dele, ou adiante com valor negativo.
